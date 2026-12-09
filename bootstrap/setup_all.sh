#!/usr/bin/env bash
# ==============================================================================
# setup_all.sh — Unified One-Command Setup for kinect-metal (macOS)
# Runs in order:
#   1. Full audit (base multi-agent tools + Rust/Metal/USB/Redis/Remote)
#   2. Single interactive confirmation [y/N] before installing anything
#   3. Base host setup + kinect-metal Cargo workspace + MetalToolchain + Redis
#   4. Initial git commit & isolated worktrees (wt-cto, wt-antigravity, wt-codex, wt-human-remote)
#   5. Real pre-flight proof (Cargo test + Metal shader compile + Redis + SSH/Tailscale)
#
# Usage:
#   bash setup_all.sh              # Full interactive flow (audit -> confirm -> install -> verify)
#   bash setup_all.sh --check-only # Audit + verify only, zero changes
#   bash setup_all.sh -y           # Non-interactive auto-confirm
# ==============================================================================

set -euo pipefail

if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_ROOT="$HOME/work/inlum"
PROJECT_NAME="kinect-metal"
CHECK_ONLY=0
AUTO_YES=0

while [ $# -gt 0 ]; do
  case "$1" in
    --check-only) CHECK_ONLY=1; shift ;;
    -y|--yes)     AUTO_YES=1; shift ;;
    --root)       WORKSPACE_ROOT="$2"; shift 2 ;;
    --project)    PROJECT_NAME="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: bash setup_all.sh [--check-only] [-y|--yes] [--root <path>] [--project <name>]"
      exit 0 ;;
    *) echo "[ERROR] Unknown option: $1"; exit 1 ;;
  esac
done

echo "======================================================================"
echo " STEP 1/4 — FULL ENVIRONMENT AUDIT"
echo "======================================================================"
bash "$SCRIPT_DIR/bootstrap_host.sh" --check-only
echo ""
bash "$SCRIPT_DIR/bootstrap_kinect_metal.sh" --check-only

if [ "$CHECK_ONLY" -eq 1 ]; then
  echo ""
  echo "======================================================================"
  echo " CHECK-ONLY VERIFICATION"
  echo "======================================================================"
  bash "$SCRIPT_DIR/verify_setup.sh" --root "$WORKSPACE_ROOT" --project "$PROJECT_NAME" || true
  exit 0
fi

echo ""
echo "======================================================================"
echo " STEP 2/4 — CONFIRMATION"
echo "======================================================================"
echo " This will:"
echo "   - Install only the [MISSING] tools listed above (via Homebrew / uv)"
echo "   - Download Apple MetalToolchain if missing, and start local Redis"
echo "   - Prepare $WORKSPACE_ROOT/repos/$PROJECT_NAME + worktrees (without overwriting existing files)"
echo "   - Run the real verification test (Cargo + Metal shader + Redis)"
echo ""
if [ "$AUTO_YES" -eq 0 ]; then
  printf "Proceed with installation and workspace setup? [y/N] "
  read -r reply
  case "$reply" in
    y|Y|yes|YES) ;;
    *) echo "[ABORT] Cancelled by user. No changes were made."; exit 0 ;;
  esac
fi

echo ""
echo "======================================================================"
echo " STEP 3/4 — INSTALLING MISSING TOOLS & PREPARING WORKSPACE"
echo "======================================================================"
# If the code repo already exists on GitHub (CR-005), clone it instead of starting from an empty local repo.
# Override the remote with INLUM_CODE_REMOTE=<owner>/<repo>; scaffolding below never overwrites existing files.
CODE_REMOTE="${INLUM_CODE_REMOTE:-nioyco/$PROJECT_NAME}"
if [ ! -d "$WORKSPACE_ROOT/repos/$PROJECT_NAME/.git" ] && command -v gh >/dev/null 2>&1 \
   && gh repo view "$CODE_REMOTE" >/dev/null 2>&1; then
  echo "[GIT] Cloning existing code repo $CODE_REMOTE..."
  mkdir -p "$WORKSPACE_ROOT/repos"
  gh repo clone "$CODE_REMOTE" "$WORKSPACE_ROOT/repos/$PROJECT_NAME" || echo "[WARN] Clone failed; a local repo will be created instead."
fi
bash "$SCRIPT_DIR/bootstrap_host.sh" --install -y --root "$WORKSPACE_ROOT" --project "$PROJECT_NAME"
bash "$SCRIPT_DIR/bootstrap_kinect_metal.sh" --install-deps --root "$WORKSPACE_ROOT" --project "$PROJECT_NAME"

# Ensure Apple Metal Toolchain compiles cleanly (needed on Xcode 26 / macOS 26+)
TMP_M="$(mktemp -d)"
echo '#include <metal_stdlib>' > "$TMP_M/t.metal"
if ! xcrun -sdk macosx metal -c "$TMP_M/t.metal" -o "$TMP_M/t.air" >/dev/null 2>&1; then
  echo "[INSTALL] Downloading Apple MetalToolchain..."
  xcodebuild -downloadComponent MetalToolchain || echo "[WARN] Could not auto-download MetalToolchain; run 'xcodebuild -downloadComponent MetalToolchain' manually."
fi
rm -rf "$TMP_M"

# Start Redis if installed and not running
if command -v redis-cli >/dev/null 2>&1 && ! redis-cli PING >/dev/null 2>&1; then
  echo "[START] Starting local Redis service..."
  brew services start redis || echo "[WARN] Could not start redis via brew services."
fi

# Initial commit + worktrees for project repo (only if no commits yet)
REPO_DIR="$WORKSPACE_ROOT/repos/$PROJECT_NAME"
WT_DIR="$WORKSPACE_ROOT/worktrees"
if ! git -C "$REPO_DIR" rev-parse --verify HEAD >/dev/null 2>&1; then
  echo "[GIT] Creating initial commit in $REPO_DIR..."
  git -C "$REPO_DIR" add .
  git -C "$REPO_DIR" commit -m "chore: init $PROJECT_NAME workspace" >/dev/null || echo "[WARN] Set git user.name/user.email then commit manually."
fi

if git -C "$REPO_DIR" rev-parse --verify HEAD >/dev/null 2>&1; then
  for pair in "wt-cto:agent/cto-init" "wt-antigravity:agent/antigravity-init" "wt-codex:agent/codex-init" "wt-human-remote:dev/remote-init"; do
    wt="${pair%%:*}"
    br="${pair#*:}"
    if [ ! -d "$WT_DIR/$wt" ]; then
      git -C "$REPO_DIR" worktree add "$WT_DIR/$wt" -b "$br" >/dev/null 2>&1 || true
      echo "  [WORKTREE] Created $WT_DIR/$wt ($br)"
    fi
  done
fi

echo ""
echo "======================================================================"
echo " STEP 4/4 — PRE-FLIGHT VERIFICATION (PROOF BEFORE LAUNCH)"
echo "======================================================================"
if bash "$SCRIPT_DIR/verify_setup.sh" --root "$WORKSPACE_ROOT" --project "$PROJECT_NAME"; then
  echo ""
  echo "[READY] Environment is verified! Remaining manual checks (if needed):"
  echo "  1. Enable Remote Login (SSH): System Settings > General > Sharing > Remote Login"
  echo "  2. Sign in to Tailscale and GitHub ('gh auth login')"
  echo "  3. Add OPENROUTER_API_KEY in ~/.config/inlum/secrets.env (for surgical Fable passes)"
  echo "  4. Open $WORKSPACE_ROOT/worktrees/wt-antigravity (Neon) or wt-cto (Claude Code) and start T-001!"
else
  echo ""
  echo "[ACTION NEEDED] Fix the [FAIL] item(s) above, then re-run: bash $SCRIPT_DIR/verify_setup.sh"
  exit 1
fi
