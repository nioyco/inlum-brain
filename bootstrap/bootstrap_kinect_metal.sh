#!/usr/bin/env bash
# ==============================================================================
# bootstrap_kinect_metal.sh — Prepare & Verify kinect-metal Project Workspace
# Builds on top of PROJETS-INLUMIN/bootstrap_host.sh conventions.
# Compatible with macOS default Bash 3.2+ (no associative arrays, no emojis).
#
# Usage:
#   bash bootstrap_kinect_metal.sh --check-only
#   bash bootstrap_kinect_metal.sh --root "$HOME/work/inlum" --project kinect-metal
#   bash bootstrap_kinect_metal.sh --install-deps --root "$HOME/work/inlum" --project kinect-metal
# ==============================================================================

set -euo pipefail

if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

CHECK_ONLY=0
INSTALL_DEPS=0
FORCE=0
WORKSPACE_ROOT="$HOME/work/inlum"
PROJECT_NAME="kinect-metal"

usage() {
  cat <<'EOF'
Usage: bash bootstrap_kinect_metal.sh [OPTIONS]

Options:
  --check-only        Audit Rust/Metal/USB/Redis/Remote tools and exit
  --install-deps      Install missing camera/Rust/Redis/remote packages via Homebrew
  --root <path>       Workspace root (default: $HOME/work/inlum)
  --project <name>    Project repository name (default: kinect-metal)
  --force             Overwrite existing generated files
  -h, --help          Show help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --check-only)   CHECK_ONLY=1; shift ;;
    --install-deps) INSTALL_DEPS=1; shift ;;
    --root)         WORKSPACE_ROOT="$2"; shift 2 ;;
    --project)      PROJECT_NAME="$2"; shift 2 ;;
    --force)        FORCE=1; shift ;;
    -h|--help)      usage; exit 0 ;;
    *)              echo "[ERROR] Unknown option: $1"; usage; exit 1 ;;
  esac
done

MISSING_FORMULAE=""
MISSING_CASKS=""

add_formula() {
  case " $MISSING_FORMULAE " in *" $1 "*) ;; *) MISSING_FORMULAE="${MISSING_FORMULAE:+$MISSING_FORMULAE }$1" ;; esac
}
add_cask() {
  case " $MISSING_CASKS " in *" $1 "*) ;; *) MISSING_CASKS="${MISSING_CASKS:+$MISSING_CASKS }$1" ;; esac
}

check_bin() {
  local label="$1" cmd="$2" pkg="$3"
  if command -v "$cmd" >/dev/null 2>&1; then
    printf "  [OK]      %-18s -> %s\n" "$label" "$(command -v "$cmd")"
  else
    printf "  [MISSING] %-18s (brew: %s)\n" "$label" "$pkg"
    [ "$pkg" != "manual" ] && add_formula "$pkg"
  fi
}

check_brew_lib() {
  local label="$1" pkg="$2"
  if brew list --formula "$pkg" >/dev/null 2>&1; then
    printf "  [OK]      %-18s -> brew formula %s\n" "$label" "$pkg"
  else
    printf "  [MISSING] %-18s (brew: %s)\n" "$label" "$pkg"
    add_formula "$pkg"
  fi
}

echo "======================================================================"
echo " KINECT-METAL PROJECT AUDIT ($(hostname) — $(uname -m) — macOS $(sw_vers -productVersion 2>/dev/null || echo unknown))"
echo "======================================================================"
echo ""
echo "[1/3] Rust, Metal & Build Toolchain"
check_bin "rustc"       "rustc"       "rust"
check_bin "cargo"       "cargo"       "rust"
check_bin "cmake"       "cmake"       "cmake"
check_bin "pkg-config"  "pkg-config"  "pkg-config"
if xcrun -sdk macosx --find metal >/dev/null 2>&1; then
  printf "  [OK]      %-18s -> %s\n" "metal-compiler" "$(xcrun -sdk macosx --find metal)"
else
  printf "  [MISSING] %-18s (install full Xcode or Metal Toolchain: xcodebuild -downloadComponent MetalToolchain)\n" "metal-compiler"
fi

echo ""
echo "[2/3] Camera Libraries & Redis"
check_brew_lib "libusb"       "libusb"
check_brew_lib "jpeg-turbo"   "jpeg-turbo"
check_bin      "redis-server" "redis-server" "redis"
check_bin      "redis-cli"    "redis-cli"    "redis"

echo ""
echo "[3/3] Multi-Machine Remote Collaboration"
check_bin "tmux" "tmux" "tmux"
check_bin "rg"   "rg"   "ripgrep"
check_bin "fd"   "fd"   "fd"
if command -v tailscale >/dev/null 2>&1 || [ -d "/Applications/Tailscale.app" ]; then
  printf "  [OK]      %-18s -> installed\n" "tailscale"
else
  printf "  [MISSING] %-18s (cask: tailscale-app)\n" "tailscale"
  add_cask "tailscale-app"
fi
if launchctl list 2>/dev/null | grep -q "com.openssh.sshd"; then
  printf "  [OK]      %-18s -> active\n" "ssh-server"
else
  printf "  [WARN]    %-18s -> Remote Login OFF (System Settings > General > Sharing > Remote Login)\n" "ssh-server"
fi

echo ""
echo "----------------------------------------------------------------------"
echo "Missing formulae : ${MISSING_FORMULAE:-none}"
echo "Missing casks    : ${MISSING_CASKS:-none}"
echo "----------------------------------------------------------------------"

if [ "$CHECK_ONLY" -eq 1 ]; then
  echo "[INFO] --check-only mode: no changes were made."
  exit 0
fi

if [ "$INSTALL_DEPS" -eq 1 ]; then
  for pkg in $MISSING_FORMULAE; do
    echo "[INSTALL] brew install $pkg"
    brew install "$pkg" || echo "[WARN] Failed to install $pkg"
  done
  for pkg in $MISSING_CASKS; do
    echo "[INSTALL] brew install --cask $pkg"
    brew install --cask "$pkg" || echo "[WARN] Failed to install cask $pkg"
  done
fi

write_if_needed() {
  local target="$1"
  if [ -f "$target" ] && [ "$FORCE" -eq 0 ]; then
    echo "  [KEEP]    $target"
    cat >/dev/null
    return 0
  fi
  mkdir -p "$(dirname "$target")"
  cat > "$target"
  echo "  [WRITE]   $target"
}

BRAIN_DIR="$WORKSPACE_ROOT/brain"
REPO_DIR="$WORKSPACE_ROOT/repos/$PROJECT_NAME"
REPLAYS_DIR="$WORKSPACE_ROOT/replays"
WT_DIR="$WORKSPACE_ROOT/worktrees"

echo ""
echo "======================================================================"
echo " SCAFFOLDING PROJECT: $REPO_DIR"
echo "======================================================================"

mkdir -p \
  "$BRAIN_DIR/01_Ops/tasks" \
  "$BRAIN_DIR/01_Ops/reports/claude" \
  "$BRAIN_DIR/01_Ops/reports/codex" \
  "$BRAIN_DIR/01_Ops/reports/antigravity" \
  "$BRAIN_DIR/02_Checkpoints" \
  "$BRAIN_DIR/03_Architecture/ADR" \
  "$REPLAYS_DIR/orbbec" \
  "$REPLAYS_DIR/kinectv2" \
  "$REPLAYS_DIR/azure" \
  "$REPO_DIR/crates/cam-core/src" \
  "$REPO_DIR/crates/cam-metal/src" \
  "$REPO_DIR/crates/cam-metal/shaders" \
  "$REPO_DIR/crates/cam-redis/src" \
  "$REPO_DIR/crates/cam-replay/src" \
  "$REPO_DIR/crates/backend-orbbec/src" \
  "$REPO_DIR/crates/backend-kinectv2/src" \
  "$REPO_DIR/crates/backend-azure/src" \
  "$REPO_DIR/apps/daemon/src" \
  "$WT_DIR"

# --- Cargo Workspace ---
write_if_needed "$REPO_DIR/Cargo.toml" <<'EOF'
[workspace]
resolver = "2"
members = [
    "crates/cam-core",
    "crates/cam-metal",
    "crates/cam-redis",
    "crates/cam-replay",
    "crates/backend-orbbec",
    "crates/backend-kinectv2",
    "crates/backend-azure",
    "apps/daemon",
]

[workspace.package]
version = "0.1.0"
edition = "2021"
license = "MIT OR Apache-2.0"

[workspace.dependencies]
thiserror = "2"
serde = { version = "1", features = ["derive"] }
toml = "0.8"
tokio = { version = "1", features = ["full"] }
redis = { version = "0.27", features = ["tokio-comp"] }
EOF

write_if_needed "$REPO_DIR/.gitignore" <<'EOF'
/target
.DS_Store
.env
.env.*
*.env
*.krec
*.raw
*.bin
graphify-out/
EOF

# Stub Cargo.toml & lib.rs for workspace validation
for crate in cam-core cam-metal cam-redis cam-replay backend-orbbec backend-kinectv2 backend-azure; do
  write_if_needed "$REPO_DIR/crates/$crate/Cargo.toml" <<EOF
[package]
name = "$crate"
version.workspace = true
edition.workspace = true

[dependencies]
thiserror.workspace = true
EOF
  write_if_needed "$REPO_DIR/crates/$crate/src/lib.rs" <<EOF
//! $crate — part of kinect-metal workspace.

pub fn crate_name() -> &'static str {
    "$crate"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sanity() {
        assert_eq!(crate_name(), "$crate");
    }
}
EOF
done

write_if_needed "$REPO_DIR/apps/daemon/Cargo.toml" <<'EOF'
[package]
name = "kinect-metal-daemon"
version.workspace = true
edition.workspace = true

[dependencies]
cam-core = { path = "../../crates/cam-core" }
cam-metal = { path = "../../crates/cam-metal" }
cam-redis = { path = "../../crates/cam-redis" }
cam-replay = { path = "../../crates/cam-replay" }
EOF

write_if_needed "$REPO_DIR/apps/daemon/src/main.rs" <<'EOF'
fn main() {
    println!(
        "kinect-metal-daemon ready ({}, {}, {}, {})",
        cam_core::crate_name(),
        cam_metal::crate_name(),
        cam_redis::crate_name(),
        cam_replay::crate_name()
    );
}
EOF

# --- ARCHITECTURE.md (Stable Prompt Cache Prefix) ---
write_if_needed "$BRAIN_DIR/03_Architecture/ARCHITECTURE.md" <<'EOF'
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
EOF

# --- MasterRoadmap & Now ---
write_if_needed "$BRAIN_DIR/01_Ops/MasterRoadmap.md" <<'EOF'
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
EOF

write_if_needed "$BRAIN_DIR/01_Ops/Now.md" <<'EOF'
# Now — Current Session State

> Maintained exclusively by the CTO (Claude Code).

- **Active Project:** `kinect-metal`
- **Current Milestone:** Phase 0 — Setup verification and core contracts
- **Active Tasks:** `T-001`, `T-002`, `T-003`, `T-004`
- **Blockers:** Run `verify_setup.sh` on host Mac before dispatching agents.
EOF

# --- Initial Atomic Tickets (Phase 0 & Phase 1 Spike) ---
write_if_needed "$BRAIN_DIR/01_Ops/tasks/T-001.md" <<'EOF'
---
task_id: T-001
assignee: claude
lane: "0"
branch: agent/cto-T-001
worktree: wt-cto
status: todo
timeout_sec: 600
---
# Task T-001 — Implement cam-core Contracts & Calibration Models

## Objective
Implement `DepthFrame`, `PointCloud`, `CameraIntrinsics` (`BrownConrady6KT` and `LegacyRadial3`), `Extrinsics`, and the `DepthSource` trait in `crates/cam-core`.

## Scope & Allowed Files
- `crates/cam-core/Cargo.toml`
- `crates/cam-core/src/**`

## Acceptance Criteria & Verification Commands
- `cargo test -p cam-core` passes.
- `cargo clippy -p cam-core -- -D warnings` passes with zero warnings.
- Unit tests verify TOML round-trip of camera calibration and extrinsics.

## Report Output Path
- `brain/01_Ops/reports/claude/T-001-report.md`
EOF

write_if_needed "$BRAIN_DIR/01_Ops/tasks/T-002.md" <<'EOF'
---
task_id: T-002
assignee: antigravity
lane: "2"
branch: agent/antigravity-T-002
worktree: wt-antigravity
status: todo
timeout_sec: 900
---
# Task T-002 — Implement CPU RayLut Generator (Newton-Raphson Undistortion)

## Objective
Generate a flat `Vec<[f32; 2]>` ray lookup table from `CameraIntrinsics` so Metal shaders are identical across Orbbec Femto Mega, Azure Kinect, and Kinect v2.

## Scope & Allowed Files
- `crates/cam-core/src/lut.rs`
- `crates/cam-core/src/lib.rs`

## Acceptance Criteria & Verification Commands
- Forward projection of generated `(rx, ry)` back through distortion model has max error < 0.01 px across 640x576 and 512x424 grids.
- `cargo test -p cam-core` and `cargo clippy -p cam-core -- -D warnings` pass.

## Report Output Path
- `brain/01_Ops/reports/antigravity/T-002-report.md`
EOF

write_if_needed "$BRAIN_DIR/01_Ops/tasks/T-003.md" <<'EOF'
---
task_id: T-003
assignee: antigravity
lane: "2"
branch: agent/antigravity-T-003
worktree: wt-antigravity
status: todo
timeout_sec: 900
---
# Task T-003 — Implement cam-metal Unproject & Stream Compaction Shaders

## Objective
Build the `objc2-metal` compute pipeline with `MTLResourceStorageModeShared` triple buffering, MSL `unproject_transform` (RayLut + Mat4x4), and GPU stream compaction dropping `depth == 0`.

## Scope & Allowed Files
- `crates/cam-metal/**`

## Acceptance Criteria & Verification Commands
- MSL compiles cleanly with `xcrun -sdk macosx metal`.
- Output XYZ matches CPU reference within 0.05 mm on synthetic 640x576 depth frame.
- GPU execution time < 1.0 ms/frame on Apple Silicon.
- `cargo test -p cam-metal` passes.

## Report Output Path
- `brain/01_Ops/reports/antigravity/T-003-report.md`
EOF

write_if_needed "$BRAIN_DIR/01_Ops/tasks/T-004.md" <<'EOF'
---
task_id: T-004
assignee: claude
lane: "3"
branch: agent/claude-T-004
worktree: wt-cto
status: todo
timeout_sec: 600
---
# Task T-004 — Implement cam-redis Sink & cam-replay Harness

## Objective
Implement async Tokio Redis publisher (`SET+PUBLISH` and `XADD MAXLEN ~ 30`) over Unix Domain Socket with `i16_mm` / `f32_m` binary encoding, plus deterministic `.krec` recorder/replayer.

## Scope & Allowed Files
- `crates/cam-redis/**`
- `crates/cam-replay/**`

## Acceptance Criteria & Verification Commands
- Benchmark sustains 3 synthetic 640x576 streams @ 30 FPS (240k points/frame each) into local Redis with zero dropped frames.
- `cargo test -p cam-redis -p cam-replay` passes.

## Report Output Path
- `brain/01_Ops/reports/claude/T-004-report.md`
EOF

write_if_needed "$BRAIN_DIR/01_Ops/tasks/T-101.md" <<'EOF'
---
task_id: T-101
assignee: antigravity
lane: "2"
branch: agent/antigravity-T-101
worktree: wt-antigravity
status: todo
timeout_sec: 900
---
# Task T-101 — Phase 1 Spike: Orbbec Femto Mega PoE Capture via OrbbecSDK v2 C API

## Objective
Bind `libobsensor/ObSensor.h` in `crates/backend-orbbec`, discover Femto Mega PoE on local subnet, read factory Brown-Conrady calibration, and stream 30 FPS depth `u16` frames into `DepthSource`.

## Scope & Allowed Files
- `crates/backend-orbbec/**`

## Acceptance Criteria & Verification Commands
- Live or replayed Femto Mega depth frames convert to `DepthFrame` at 30 FPS.
- Valid `@rpath` handling for `libOrbbecSDK.dylib` on macOS arm64.
- `cargo test -p backend-orbbec` passes.

## Report Output Path
- `brain/01_Ops/reports/antigravity/T-101-report.md`
EOF

write_if_needed "$BRAIN_DIR/01_Ops/tasks/T-201.md" <<'EOF'
---
task_id: T-201
assignee: claude
lane: "1"
branch: agent/cto-T-201
worktree: wt-cto
status: todo
timeout_sec: 1200
---
# Task T-201 — Phase 2 Spike: Kinect v2 USB 3.0 Isochronous & libfreenect2 Oracle

## Objective
Verify USB 3.0 5 Gb/s enumeration, compile `libfreenect2` CPU oracle on Apple Silicon (`-DENABLE_VIDEOTOOLBOX=OFF`), and test `libusb1-sys` 4x128 isochronous throughput (document IOKit fallback if packet drops occur). Ensure clean `SIGINT` release of USB interfaces.

## Scope & Allowed Files
- `crates/backend-kinectv2/**`
- `brain/03_Architecture/ADR/ADR-002-kinectv2-usb-transport.md`

## Acceptance Criteria & Verification Commands
- Raw packets captured in Rust match `libfreenect2` packet structure at 30 FPS.
- Clean exit and immediate restart succeeds 5 times in a row without unplugging camera.

## Report Output Path
- `brain/01_Ops/reports/claude/T-201-report.md`
EOF

# --- Initialize Git repo if needed ---
if [ ! -d "$REPO_DIR/.git" ]; then
  git -C "$REPO_DIR" init -b main >/dev/null 2>&1 || git -C "$REPO_DIR" init >/dev/null
  echo "  [GIT]     Initialized $REPO_DIR"
fi

echo ""
echo "======================================================================"
echo " DONE! Next steps to prove setup before launching agents:"
echo "  1. Run verification: bash $(dirname "$0")/verify_setup.sh --root '$WORKSPACE_ROOT' --project '$PROJECT_NAME'"
echo "  2. Initial commit & worktrees:"
echo "     git -C '$REPO_DIR' add . && git -C '$REPO_DIR' commit -m 'chore: init kinect-metal workspace'"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-cto' -b agent/cto-init"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-antigravity' -b agent/antigravity-init"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-codex' -b agent/codex-init"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-human-remote' -b dev/remote-init"
echo "======================================================================"
