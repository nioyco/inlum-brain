#!/usr/bin/env bash
# ==============================================================================
# verify_setup.sh — Smoke Test & Go/No-Go Proof Before Launching Agents
# Tests: Cargo build/test, Metal shader compile, Redis socket/TCP, USB3 & Remote
# ==============================================================================

set -euo pipefail

if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

WORKSPACE_ROOT="$HOME/work/inlum"
PROJECT_NAME="kinect-metal"

while [ $# -gt 0 ]; do
  case "$1" in
    --root)    WORKSPACE_ROOT="$2"; shift 2 ;;
    --project) PROJECT_NAME="$2"; shift 2 ;;
    *)         shift ;;
  esac
done

REPO_DIR="$WORKSPACE_ROOT/repos/$PROJECT_NAME"
PASS=0
FAIL=0

ok()   { printf "  [PASS] %s\n" "$1"; PASS=$((PASS + 1)); }
fail() { printf "  [FAIL] %s\n" "$1"; FAIL=$((FAIL + 1)); }
warn() { printf "  [WARN] %s\n" "$1"; }

echo "======================================================================"
echo " PRE-FLIGHT VERIFICATION — $PROJECT_NAME"
echo "======================================================================"

echo ""
echo "[1/5] Cargo Workspace Build & Unit Tests"
if [ -f "$REPO_DIR/Cargo.toml" ]; then
  if cargo test --manifest-path "$REPO_DIR/Cargo.toml" --quiet; then
    ok "cargo test workspace succeeded"
  else
    fail "cargo test workspace failed"
  fi
else
  fail "Missing $REPO_DIR/Cargo.toml (run bootstrap_kinect_metal.sh first)"
fi

echo ""
echo "[2/5] Apple Metal Compute Shader Compilation"
TMP_METAL="$(mktemp -d)"
cat > "$TMP_METAL/smoke.metal" <<'EOF'
#include <metal_stdlib>
using namespace metal;
kernel void unproject_smoke(device const ushort* depth [[buffer(0)]],
                            device const float2* lut   [[buffer(1)]],
                            device float3* out_xyz     [[buffer(2)]],
                            uint id [[thread_position_in_grid]]) {
    float z = float(depth[id]) * 0.001f;
    float2 r = lut[id];
    out_xyz[id] = float3(r.x * z, r.y * z, z);
}
EOF
if xcrun -sdk macosx metal -c "$TMP_METAL/smoke.metal" -o "$TMP_METAL/smoke.air" >/dev/null 2>&1; then
  ok "xcrun metal compiled MSL kernel cleanly"
else
  fail "xcrun metal failed (install Metal Toolchain via Xcode)"
fi
rm -rf "$TMP_METAL"

echo ""
echo "[3/5] Redis Connectivity (TCP / Unix Socket)"
if command -v redis-cli >/dev/null 2>&1; then
  if redis-cli -s /tmp/redis.sock PING 2>/dev/null | grep -q PONG; then
    ok "Redis reachable via Unix socket (/tmp/redis.sock)"
  elif redis-cli PING 2>/dev/null | grep -q PONG; then
    ok "Redis reachable via TCP 127.0.0.1:6379 (configure unixsocket /tmp/redis.sock for lower latency)"
  else
    warn "Redis installed but not running (start with: brew services start redis)"
  fi
else
  fail "redis-cli not installed"
fi

echo ""
echo "[4/5] USB / Camera Hardware Detection (Informational)"
USB_INFO="$(system_profiler SPUSBDataType 2>/dev/null || true)"
if echo "$USB_INFO" | grep -qi "Xbox NUI Sensor"; then
  ok "Kinect v2 detected on USB"
else
  warn "No Kinect v2 currently plugged in (ok for Phase 0/1)"
fi
if echo "$USB_INFO" | grep -qi "Azure Kinect"; then
  ok "Azure Kinect detected on USB"
else
  warn "No Azure Kinect currently plugged in (ok for Phase 0/1)"
fi

echo ""
echo "[5/5] Remote Collaboration Readiness (Tailscale, SSH, tmux)"
if launchctl list 2>/dev/null | grep -q "com.openssh.sshd"; then
  ok "sshd (Remote Login) is active"
else
  warn "sshd is OFF (enable in System Settings > General > Sharing > Remote Login)"
fi
if command -v tmux >/dev/null 2>&1; then
  ok "tmux installed"
else
  warn "tmux missing (brew install tmux)"
fi
if command -v tailscale >/dev/null 2>&1 || [ -d "/Applications/Tailscale.app" ]; then
  ok "Tailscale installed"
else
  warn "Tailscale missing (brew install --cask tailscale-app)"
fi

echo ""
echo "======================================================================"
echo " RESULT: $PASS passed, $FAIL failed"
echo "======================================================================"
[ "$FAIL" -eq 0 ]
