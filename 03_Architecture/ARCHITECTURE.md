# ARCHITECTURE.md — kinect-metal (macOS Native: Rust, Metal, Redis)

## 1. Mission & Constraints
- Native macOS Apple Silicon daemon written in Rust + Metal that acquires depth frames from heterogeneous ToF cameras and publishes compacted 3D point clouds to Redis.
- Strictly native macOS (no Linux VM required in the main pipeline).
- Supported cameras in phased order:
  1. **Phase 1: Orbbec Femto Mega (PoE)** — onboard Jetson Nano depth engine, official macOS arm64 C API (`OrbbecSDK v2`), hardware D2C, 8-pin GPIO multi-camera sync (< 100 us).
  2. **Phase 2: Kinect v2** — USB 3.0 SuperSpeed isochronous via `libusb1-sys` (pool 4x128, fallback IOKit `IOUSBHostFamily`), ToF decode kernels ported from `libfreenect2` OpenCL to Metal MSL. Oracle: `libfreenect2` CPU processor built on Mac with `-DENABLE_VIDEOTOOLBOX=OFF`.
  3. **Phase 3: Azure Kinect DK** — USB transport via `fcjr/dk-link` + MIT SDK, base ToF decode from `jncronin/no-de` (R0), then optional static RE firewall (specs only on Opus, no binary/disassembly in Git) for R1.

## 2. Core Data Contracts (Frozen Early)
- `DepthFrame`:
  - `camera_id: String`
  - `timestamp_ns: u64` (monotonic host clock `CLOCK_UPTIME_RAW`, transport-latency adjusted)
  - `width: u32`, `height: u32`
  - `depth_mm: Vec<u16>` (0 = invalid pixel)
  - `calibration_id: u64`
- `CameraIntrinsics` (extensible superset):
  - `BrownConrady6KT { fx, fy, cx, cy, k1, k2, k3, k4, k5, k6, p1, p2, codx, cody }` (Orbbec / Azure)
  - `LegacyRadial3 { fx, fy, cx, cy, k1, k2, k3 }` (Kinect v2)
- `RayLut`:
  - Precomputed once on CPU at camera init via Newton-Raphson undistortion.
  - Flat `[f32; 2]` buffer of size `width * height` storing `(rx, ry)` such that `X = rx * Z`, `Y = ry * Z`.
- `Extrinsics`:
  - Per-camera `mat4x4<f32>` (SE(3) rigid transform to shared world frame), loaded from TOML.

## 3. Metal Pipeline (`cam-metal`, crate `objc2-metal`)
- Unified Memory (`MTLResourceStorageModeShared`) with 3-slot ring buffer per camera:
  - Slot N+1: ingestion thread fills raw depth.
  - Slot N: Metal executes `unproject_transform` + `stream_compaction` (drops `depth == 0`).
  - Slot N-1: Tokio worker publishes compacted points to Redis.
- Internal multi-pass ToF buffers (Kinect v2 / Azure) use `MTLResourceStorageModePrivate`.

## 4. Redis Wire Format (`cam-redis`)
- Transport: local Unix Domain Socket (`/tmp/redis.sock`) preferred over TCP `127.0.0.1:6379`.
- Binary point payload (never JSON):
  - Default `i16_mm`: packed `[i16; 3]` little-endian in millimeters (6 bytes/point, range +/-32.76 m).
  - Optional `f32_m`: packed `[f32; 3]` little-endian in meters (12 bytes/point).
- Publishing modes:
  - Realtime: `SET cloud:<cam_id>:latest <blob>` + `PUBLISH cloud:events <cam_id>:<ts_ns>:<count>:<fmt>`
  - Replay stream: `XADD cloud:<cam_id> MAXLEN ~ 30 * ts <ns> count <n> fmt <fmt> data <blob>`

## 5. Verification & Cost Rules
- Always run `cargo check`, `cargo clippy -- -D warnings`, `cargo test` before any CTO review.
- Circuit-breaker: 120k-150k active tokens, 15-20 min, or 2 consecutive test failures -> write `CHK-*.md` and restart fresh.
- Reverse engineering firewall (Phase 3 only): RE lane outputs specs only (never code); no proprietary binary or disassembly in Git.
