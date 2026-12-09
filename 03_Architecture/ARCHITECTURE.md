# ARCHITECTURE.md — kinect-metal (macOS Native: Rust, Metal, Redis)

## 1. Mission & Constraints
- Native macOS Apple Silicon daemon written in Rust + Metal that acquires depth frames from heterogeneous ToF cameras and publishes compacted 3D point clouds to Redis.
- Strictly native macOS (no Linux VM required in the main pipeline).
- Supported cameras, in the order hardware is available (see `CR-003`):
  1. **Kinect v2 (available now)** — first working chain uses `libfreenect2` built natively on Apple Silicon (`-DENABLE_VIDEOTOOLBOX=OFF`) behind a thin C FFI, so real depth reaches Redis early. The Rust transport (`libusb1-sys` pool 4x128, fallback IOKit `IOUSBHostFamily`) and the Metal port of the OpenCL ToF kernels then replace it piece by piece, with `libfreenect2` kept as the oracle.
  2. **Azure Kinect DK (available now)** — no depth engine exists on macOS. Phase 1 scope is a spike only: raw frame capture and calibration dump via `fcjr/dk-link` + MIT SDK. Native depth (R0 from `jncronin/no-de`, then optional RE firewall for R1) stays a capped research lane.
  3. **Orbbec Femto Mega (PoE, when delivered)** — onboard depth, official macOS arm64 C API (`OrbbecSDK v2`, MIT), hardware D2C, 8-pin GPIO sync. Plugs into the same `DepthSource` trait.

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

## 5. Legacy Consumer Contract (kinbim, Redis format v1)
- The production openFrameworks apps (kinbim) already read per-camera frames from Redis: `latest:<serial>`, `second:<sec>`, `validPts:<ts>-<serial>` (header + validity bitmask), `validContent:<ts>-<serial>` (5 bytes per valid pixel: RGB + packed depth/IR).
- `cam-redis` MUST be able to publish this v1 format (crate `cam-legacy`, ticket `T-005`) so existing shows run unchanged on the Mac. The v2 format of section 4 is published alongside it.
- v1 carries depth in the camera frame with pinhole intrinsics; world transform stays on the consumer side. Byte-level spec and golden files live in the private code repo (`docs/REDIS_V1.md`), not in this vault.

## 6. Verification & Cost Rules
- Always run `cargo check`, `cargo clippy -- -D warnings`, `cargo test` before any CTO review.
- Circuit-breaker: 120k-150k active tokens, 15-20 min, or 2 consecutive test failures -> write `CHK-*.md` and restart fresh.
- Reverse engineering firewall (Phase 3 only): RE lane outputs specs only (never code); no proprietary binary or disassembly in Git.
