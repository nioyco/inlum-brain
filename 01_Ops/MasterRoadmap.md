# Master Roadmap — kinect-metal

> Maintained exclusively by the CTO (Claude Code).

## Phase 0 — Core Contracts, Metal Pipeline & Redis Bench
- [ ] T-001: Freeze `ARCHITECTURE.md` contracts and `cam-core` types
- [ ] T-002: Implement `RayLut` (BrownConrady6KT + LegacyRadial3) and TOML extrinsics
- [ ] T-003: Implement `cam-metal` (`objc2-metal` unproject + compaction + triple buffering)
- [ ] T-004: Implement `cam-redis` (Unix socket, `i16_mm`, `SET+PUB` / `XADD MAXLEN`) + `cam-replay`

## Phase 1 — Orbbec Femto Mega (PoE) End-to-End
- [ ] T-101: Spike `backend-orbbec` C FFI (`OrbbecSDK v2`), PoE discovery, depth capture
- [ ] T-102: 1 GbE bandwidth profiles (depth-only / MJPG + HW D2C) + `.krec` capture
- [ ] T-103: Multi-camera 8-pin GPIO sync + ChArUco/ICP world registration

## Phase 2 — Kinect v2 (USB 3.0 Isochronous + Metal ToF)
- [ ] T-201: Spike USB 3 isochronous (`libusb1-sys` 4x128 vs IOKit) + build `libfreenect2` oracle
- [ ] T-202: Capture Kinect v2 raw `.krec` dataset + oracle reference outputs
- [ ] T-203: Port `libfreenect2` ToF CPU pipeline to Rust (`D-CPU`)
- [ ] T-204: Port `libfreenect2` OpenCL kernels to Metal MSL (`D-GPU`)

## Phase 3 — Azure Kinect DK (Native macOS, Capped Budget)
- [ ] T-301: Mini-spike transport (`fcjr/dk-link` / k4a MIT) + raw frames + 492 KB NVRAM dump
- [ ] T-302: Port `jncronin/no-de` to Rust CPU + Metal (R0) and measure physical RMS
- [ ] T-303: Go/No-Go decision for RE firewall lane (specs only on Opus) + R1 precision
