#!/usr/bin/env bash
# ==============================================================================
# bootstrap_host.sh — Audit, Install & Scaffold Multi-Agent Workspace (macOS)
# Compatible with macOS default Bash 3.2+ (no associative arrays, no emojis).
#
# Usage:
#   bash bootstrap_host.sh --check-only
#   bash bootstrap_host.sh --install --root "$HOME/work/inlum" --project core
#   bash bootstrap_host.sh --root "$HOME/work/inlum" --project core --with-phase2
# ==============================================================================

set -euo pipefail

# Ensure Homebrew & user-local binaries are in PATH (handles non-login shells)
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi
export PATH="$HOME/.local/bin:$PATH"

DO_INSTALL=0
CHECK_ONLY=0
WITH_PHASE2=0
FORCE=0
AUTO_YES=0
WORKSPACE_ROOT="$HOME/work/inlum"
PROJECT_NAME="core"

usage() {
  cat <<'EOF'
Usage: bash bootstrap_host.sh [OPTIONS]

Options:
  --check-only        Audit installed vs missing tools and exit (no changes)
  --install           Install missing CLI tools and apps via Homebrew / uv
  --root <path>       Workspace root directory (default: $HOME/work/inlum)
  --project <name>    Initial project repository name (default: core)
  --with-phase2       Also scaffold Phase 2 multi-domain playbooks in brain/
  --force             Overwrite existing generated template files
  -y, --yes           Skip interactive install confirmation
  -h, --help          Show this help message
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --check-only)  CHECK_ONLY=1; shift ;;
    --install)     DO_INSTALL=1; shift ;;
    --root)
      [ $# -ge 2 ] || { echo "[ERROR] --root requires a path argument"; exit 1; }
      WORKSPACE_ROOT="$2"; shift 2 ;;
    --project)
      [ $# -ge 2 ] || { echo "[ERROR] --project requires a name argument"; exit 1; }
      PROJECT_NAME="$2"; shift 2 ;;
    --with-phase2) WITH_PHASE2=1; shift ;;
    --force)       FORCE=1; shift ;;
    -y|--yes)      AUTO_YES=1; shift ;;
    -h|--help)     usage; exit 0 ;;
    *)             echo "[ERROR] Unknown option: $1"; usage; exit 1 ;;
  esac
done

# ------------------------------------------------------------------------------
# 1. Audit helpers (installed vs missing)
# ------------------------------------------------------------------------------
MISSING_BREW_FORMULAE=""
MISSING_BREW_CASKS=""
MISSING_OTHER=""
HAS_XCODE_CLT=0
if xcode-select -p >/dev/null 2>&1; then
  HAS_XCODE_CLT=1
fi

add_missing_formula() {
  case " $MISSING_BREW_FORMULAE " in
    *" $1 "*) ;;
    *) MISSING_BREW_FORMULAE="${MISSING_BREW_FORMULAE:+$MISSING_BREW_FORMULAE }$1" ;;
  esac
}

add_missing_cask() {
  case " $MISSING_BREW_CASKS " in
    *" $1 "*) ;;
    *) MISSING_BREW_CASKS="${MISSING_BREW_CASKS:+$MISSING_BREW_CASKS }$1" ;;
  esac
}

add_missing_other() {
  MISSING_OTHER="${MISSING_OTHER}${1}\n"
}

check_cmd() {
  local label="$1"
  local cmd="$2"
  local kind="$3"     # formula | cask | other
  local pkg="$4"
  local loc=""

  if command -v "$cmd" >/dev/null 2>&1; then
    loc="$(command -v "$cmd")"
    # Guard against Apple /usr/bin shims when Xcode CLT is not installed
    if [ "$HAS_XCODE_CLT" -eq 0 ] && { [ "$loc" = "/usr/bin/git" ] || [ "$loc" = "/usr/bin/python3" ]; }; then
      loc=""
    fi
  fi

  if [ -n "$loc" ]; then
    printf "  [OK]      %-16s -> %s\n" "$label" "$loc"
  else
    printf "  [MISSING] %-16s (package: %s)\n" "$label" "$pkg"
    if [ "$kind" = "formula" ]; then
      add_missing_formula "$pkg"
    elif [ "$kind" = "cask" ]; then
      add_missing_cask "$pkg"
    else
      add_missing_other "$label ($pkg)"
    fi
  fi
}

check_app() {
  local label="$1"
  local app_path="$2"
  local cask="$3"
  local found=""

  if [ -d "$app_path" ]; then
    found="$app_path"
  elif [ -d "$HOME$app_path" ]; then
    found="$HOME$app_path"
  fi

  if [ -n "$found" ]; then
    printf "  [OK]      %-16s -> %s\n" "$label" "$found"
  else
    printf "  [MISSING] %-16s (cask: %s)\n" "$label" "$cask"
    if [ "$cask" != "manual" ]; then
      add_missing_cask "$cask"
    else
      add_missing_other "$label (manual install)"
    fi
  fi
}

run_audit() {
  echo "======================================================================"
  echo " ENVIRONMENT AUDIT ($(hostname) — macOS $(sw_vers -productVersion 2>/dev/null || echo unknown))"
  echo "======================================================================"

  echo ""
  echo "[1/4] Core Developer Toolchain"
  if [ "$HAS_XCODE_CLT" -eq 1 ]; then
    printf "  [OK]      %-16s -> %s\n" "xcode-clt" "$(xcode-select -p)"
  else
    printf "  [MISSING] %-16s (run: xcode-select --install)\n" "xcode-clt"
    add_missing_other "xcode-clt (xcode-select --install)"
  fi
  check_cmd "homebrew"  "brew"     "other"   "https://brew.sh"
  check_cmd "git"       "git"      "formula" "git"
  check_cmd "gh"        "gh"       "formula" "gh"
  check_cmd "uv"        "uv"       "formula" "uv"
  check_cmd "python3"   "python3"  "formula" "python"
  check_cmd "node"      "node"     "formula" "node"
  check_cmd "ripgrep"   "rg"       "formula" "ripgrep"
  check_cmd "fd"        "fd"       "formula" "fd"
  check_cmd "jq"        "jq"       "formula" "jq"

  echo ""
  echo "[2/4] Remote Access & Collaboration"
  check_cmd "tmux"      "tmux"      "formula" "tmux"
  check_cmd "mosh"      "mosh"      "formula" "mosh"
  if command -v tailscale >/dev/null 2>&1; then
    printf "  [OK]      %-16s -> %s\n" "tailscale" "$(command -v tailscale)"
  elif [ -d "/Applications/Tailscale.app" ]; then
    printf "  [OK]      %-16s -> /Applications/Tailscale.app\n" "tailscale"
  elif [ -d "$HOME/Applications/Tailscale.app" ]; then
    printf "  [OK]      %-16s -> %s/Applications/Tailscale.app\n" "tailscale" "$HOME"
  else
    printf "  [MISSING] %-16s (cask: tailscale-app)\n" "tailscale"
    add_missing_cask "tailscale-app"
  fi
  if launchctl list 2>/dev/null | grep -q "com.openssh.sshd"; then
    printf "  [OK]      %-16s -> sshd active\n" "ssh-server"
  else
    printf "  [WARN]    %-16s -> Remote Login appears OFF (System Settings > General > Sharing > Remote Login)\n" "ssh-server"
  fi

  echo ""
  echo "[3/4] AI Harnesses & Shared Context"
  check_cmd "claude-code" "claude"   "cask"  "claude-code"
  check_cmd "graphify"    "graphify" "other" "uv tool install graphifyy"
  check_cmd "codex (opt)" "codex"    "other" "npm install -g @openai/codex (optional)"
  check_cmd "agy (opt)"   "agy"      "other" "Antigravity CLI (optional)"

  echo ""
  echo "[4/4] Desktop Applications"
  check_app "Obsidian"    "/Applications/Obsidian.app"    "obsidian"
  check_app "Ghostty"     "/Applications/Ghostty.app"     "ghostty"
  if command -v cursor >/dev/null 2>&1; then
    printf "  [OK]      %-16s -> %s\n" "Cursor" "$(command -v cursor)"
  elif [ -d "/Applications/Cursor.app" ]; then
    printf "  [OK]      %-16s -> /Applications/Cursor.app\n" "Cursor"
  elif [ -d "$HOME/Applications/Cursor.app" ]; then
    printf "  [OK]      %-16s -> %s/Applications/Cursor.app\n" "Cursor" "$HOME"
  elif [ -d "/Applications/Grok Build.app" ]; then
    printf "  [OK]      %-16s -> /Applications/Grok Build.app\n" "Cursor"
  else
    printf "  [MISSING] %-16s (cask: cursor)\n" "Cursor"
    add_missing_cask "cursor"
  fi
  check_app "Antigravity" "/Applications/Antigravity.app" "manual"

  echo ""
  echo "----------------------------------------------------------------------"
  echo "SUMMARY OF MISSING ITEMS:"
  echo "  Homebrew formulae : ${MISSING_BREW_FORMULAE:-none}"
  echo "  Homebrew casks    : ${MISSING_BREW_CASKS:-none}"
  if [ -n "$MISSING_OTHER" ]; then
    echo "  Other / Optional  :"
    printf '%b' "$MISSING_OTHER" | sed 's/^/    - /'
  else
    echo "  Other / Optional  : none"
  fi
  echo "----------------------------------------------------------------------"
}

run_audit

if [ "$CHECK_ONLY" -eq 1 ]; then
  echo "[INFO] --check-only mode: no changes were made."
  exit 0
fi

# ------------------------------------------------------------------------------
# 2. Optional Installation of Missing Components (resilient per-package loop)
# ------------------------------------------------------------------------------
if [ "$DO_INSTALL" -eq 1 ]; then
  if [ "$HAS_XCODE_CLT" -eq 0 ]; then
    echo "[ACTION] Xcode Command Line Tools missing. Run 'xcode-select --install' first, then re-run this script."
    exit 1
  fi

  if ! command -v brew >/dev/null 2>&1; then
    echo "[INSTALL] Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [ -x /opt/homebrew/bin/brew ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
      grep -q '/opt/homebrew/bin/brew shellenv' ~/.zprofile 2>/dev/null || echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
    elif [ -x /usr/local/bin/brew ]; then
      eval "$(/usr/local/bin/brew shellenv)"
      grep -q '/usr/local/bin/brew shellenv' ~/.zprofile 2>/dev/null || echo 'eval "$(/usr/local/bin/brew shellenv)"' >> ~/.zprofile
    fi
  fi

  if [ -n "$MISSING_BREW_FORMULAE" ] || [ -n "$MISSING_BREW_CASKS" ] || ! command -v graphify >/dev/null 2>&1; then
    if [ "$AUTO_YES" -eq 0 ]; then
      printf "Install missing tools listed above? [y/N] "
      read -r reply
      case "$reply" in
        y|Y|yes|YES) ;;
        *) echo "[SKIP] Skipping installation."; DO_INSTALL=0 ;;
      esac
    fi
  fi

  if [ "$DO_INSTALL" -eq 1 ]; then
    for pkg in $MISSING_BREW_FORMULAE; do
      echo "[INSTALL] brew install $pkg"
      brew install "$pkg" || echo "[WARN] Failed to install formula '$pkg'; continuing."
    done
    for pkg in $MISSING_BREW_CASKS; do
      echo "[INSTALL] brew install --cask $pkg"
      brew install --cask "$pkg" || echo "[WARN] Failed to install cask '$pkg'; continuing."
    done
    if ! command -v graphify >/dev/null 2>&1 && command -v uv >/dev/null 2>&1; then
      echo "[INSTALL] uv tool install graphifyy"
      uv tool install graphifyy || echo "[WARN] Could not install graphifyy via uv; install manually later."
    fi
  fi
fi

# ------------------------------------------------------------------------------
# 3. Safe File Writer Helper (does not overwrite unless --force)
# ------------------------------------------------------------------------------
write_if_needed() {
  local target="$1"
  if [ -f "$target" ] && [ "$FORCE" -eq 0 ]; then
    echo "  [KEEP]    $target (already exists; use --force to overwrite)"
    cat >/dev/null
    return 0
  fi
  mkdir -p "$(dirname "$target")"
  cat > "$target"
  echo "  [WRITE]   $target"
}

# ------------------------------------------------------------------------------
# 4. Scaffold Workspace, Obsidian Brain, Secrets Template & Project Repo
# ------------------------------------------------------------------------------
echo ""
echo "======================================================================"
echo " SCAFFOLDING WORKSPACE: $WORKSPACE_ROOT (project: $PROJECT_NAME)"
echo "======================================================================"

BRAIN_DIR="$WORKSPACE_ROOT/brain"
REPO_DIR="$WORKSPACE_ROOT/repos/$PROJECT_NAME"
WT_DIR="$WORKSPACE_ROOT/worktrees"
SECRETS_DIR="$HOME/.config/inlum"

mkdir -p \
  "$BRAIN_DIR/00_Control" \
  "$BRAIN_DIR/01_Ops/tasks" \
  "$BRAIN_DIR/01_Ops/reports/claude" \
  "$BRAIN_DIR/01_Ops/reports/codex" \
  "$BRAIN_DIR/01_Ops/reports/antigravity" \
  "$BRAIN_DIR/02_Checkpoints" \
  "$BRAIN_DIR/03_Architecture/ADR" \
  "$BRAIN_DIR/04_Domains" \
  "$BRAIN_DIR/99_Archive" \
  "$REPO_DIR/.agents/skills/handoff" \
  "$REPO_DIR/.agents/skills/adr" \
  "$WT_DIR" \
  "$SECRETS_DIR"

if [ ! -f "$SECRETS_DIR/secrets.env" ]; then
  cat > "$SECRETS_DIR/secrets.env" <<'EOF'
# Local secrets for Inlum workspace (NEVER commit to Git or Obsidian brain)
# Uncomment only keys you actually use:
# OPENROUTER_API_KEY=
EOF
  chmod 600 "$SECRETS_DIR/secrets.env"
  echo "  [WRITE]   $SECRETS_DIR/secrets.env (chmod 600)"
else
  echo "  [KEEP]    $SECRETS_DIR/secrets.env (already exists)"
fi

# --- Brain Control Files ---
write_if_needed "$BRAIN_DIR/.gitignore" <<'EOF'
.DS_Store
.trash/
.obsidian/workspace.json
.obsidian/workspace-mobile.json
*.env
logs/
EOF

write_if_needed "$BRAIN_DIR/00_Control/01_Arbitrator_Prompt.md" <<'EOF'
---
role: Chief Arbitrator (CTO)
lane: Lane 0
timer_cap_minutes: 5
---
# CTO Arbitrator & Routing Protocol

You are the sole CTO and Arbitrator for this workspace.
Your responsibilities:
1. Decompose incoming briefs into atomic, single-responsibility tickets under `01_Ops/tasks/T-XXX.md` using `00_Control/06_Task_Template.md`.
2. Assign each ticket to the optimal lane and harness (Claude Code, Codex, or Antigravity).
3. Enforce strict circuit-breakers (max 120k-150k active tokens, 15-20 min, or 2-3 failed test runs).
4. Review worker reports in `01_Ops/reports/<agent>/`, update `01_Ops/Now.md` and `01_Ops/MasterRoadmap.md`, and archive completed milestones in `99_Archive/`.

## Active Lanes
- **Lane 0 (CTO / Triage | 3-5m):** Fable 5.2 (Med) or Opus/Sonnet in Starter mode.
- **Lane 1 (Hyper-Complex / Escalation | 20m):** Fable 5.2 (High) or Gemini 4 Neon (High effort).
- **Lane 2 (Complex Build & Cross-Review | 12-15m):** Opus 5.5, Gemini 4 Neon (Std), GPT-6.2 Astra.
- **Lane 3 (Standard Features, Tests & Data | 6-10m):** Sonnet, Gemini 4 Hydrogen.
- **Lane 4 (Builders / Mechanical | 5m):** Haiku, Gemini Flash.

## Quota Fallbacks
- Fable -> Neon High -> Astra
- Opus -> Astra -> Neon
- Sonnet -> Hydrogen
- Haiku -> Flash

## Rules
- No emojis anywhere in code, commits, docs, or vault.
- English for code, docs, commits, comments, and vault notes.
- Workers never edit `MasterRoadmap.md` or `Now.md` and never message each other.
EOF

write_if_needed "$BRAIN_DIR/00_Control/02_Checkpoint_Template.md" <<'EOF'
---
checkpoint_id: CHK-YYYYMMDD-HHmm
task_id: ""
lane_halted: ""
model_used: ""
minutes_elapsed: 0
status: halted
next_lane: ""
---
# Checkpoint Snapshot

## 1. Verified Facts & Files Modified
-

## 2. Exact Root Cause of Blocker / Timeout
-

## 3. Dead Ends & Failed Approaches (DO NOT REPEAT)
-

## 4. Next Exact Atomic Action (Fresh Session)
-
EOF

write_if_needed "$BRAIN_DIR/00_Control/03_Quota_Ledger.md" <<'EOF'
---
tier: Starter 40 EUR (Claude Pro + Google AI Pro)
---
# Quota & Upgrade Trigger Ledger

## Active Subscriptions (Phase 1 — 40 EUR/mo)
- **Claude Pro (~20 EUR/mo):** Daily CTO & core coding in Claude Code (Opus/Sonnet/Haiku).
- **Google AI Pro (~20 EUR/mo):** Heavy 1M-token context, docs/datasheets, cross-review in Antigravity (Neon/Hydrogen/Flash).

## Upgrade Triggers (Move to Max/Ultra only when hit)
1. **Upgrade Claude Pro -> Max/Ultra:** Claude Code hits the 5-hour rolling cap 3+ times per week during active coding, or Fable 5.2 is required daily.
2. **Upgrade Google AI Pro -> Ultra:** Antigravity / Neon heavy context sessions hit rate limits 3+ times per week.
3. **Add OpenRouter / Codex:** Needed when parallel Codex CLI pipelines or Grok 4.6 (Phase 2 CAD/sourcing) are introduced.

## Optional `dispatch.py` API Spend Log
| Timestamp | Host | Lane | Model | Input Tok | Output Tok | Est. Cost (USD) | Note |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
EOF

write_if_needed "$BRAIN_DIR/00_Control/04_Worker_Codex.md" <<EOF
# Worker Instructions — Codex

1. Read \`$REPO_DIR/AGENTS.md\` and \`$BRAIN_DIR/01_Ops/Now.md\`.
2. Work ONLY inside worktree \`$WT_DIR/wt-codex\` on branch \`agent/codex-<task-id>\`.
3. Pick up ONLY tasks in \`$BRAIN_DIR/01_Ops/tasks/\` marked \`assignee: codex\`.
4. Query \`graphify\` before reading raw source files. Run tests before reporting.
5. Write your report ONLY to \`$BRAIN_DIR/01_Ops/reports/codex/<task-id>-report.md\`.
6. Never edit \`MasterRoadmap.md\` or \`Now.md\`. Never communicate with Antigravity directly.
7. Never run \`git push\`, \`gh repo\`, or \`git reset --hard\` without human approval.
EOF

write_if_needed "$BRAIN_DIR/00_Control/05_Worker_Antigravity.md" <<EOF
# Worker Instructions — Antigravity

1. Read \`$REPO_DIR/AGENTS.md\` and \`$BRAIN_DIR/01_Ops/Now.md\`.
2. Work ONLY inside worktree \`$WT_DIR/wt-antigravity\` on branch \`agent/antigravity-<task-id>\`.
3. Pick up ONLY tasks in \`$BRAIN_DIR/01_Ops/tasks/\` marked \`assignee: antigravity\`.
4. Query the \`graphify\` MCP before reading raw source files. Pass the \`graphify\` + worktree rules to any subagent you spawn.
5. Respect the circuit-breaker (15-20 min or 150k active tokens); write a \`CHK-*.md\` if blocked.
6. Write your report ONLY to \`$BRAIN_DIR/01_Ops/reports/antigravity/<task-id>-report.md\`.
7. Never edit \`MasterRoadmap.md\` or \`Now.md\`. Never communicate with Codex directly.
8. Never run \`git push\`, \`gh repo\`, or \`git reset --hard\` without human approval.
EOF

write_if_needed "$BRAIN_DIR/00_Control/06_Task_Template.md" <<'EOF'
---
task_id: T-001
assignee: antigravity # claude | codex | antigravity
lane: "2"
branch: agent/antigravity-T-001
worktree: wt-antigravity
status: todo # todo | in_progress | blocked | done
timeout_sec: 900
---
# Task T-001 — Short Imperative Title

## Objective
-

## Scope & Allowed Files
-

## Acceptance Criteria & Verification Commands
-

## Report Output Path
- `brain/01_Ops/reports/<assignee>/T-001-report.md`
EOF

write_if_needed "$BRAIN_DIR/00_Control/dispatch.py" <<'EOF'
# /// script
# requires-python = ">=3.11"
# dependencies = ["openai>=1.50.0", "pyyaml>=6.0"]
# ///
"""Optional one-shot API dispatcher for non-code Obsidian notes via OpenRouter.
Usage: uv run dispatch.py <path/to/note.md> [lane_override]
Loads OPENROUTER_API_KEY from environment or ~/.config/inlum/secrets.env.
Verify OpenRouter model slugs against https://openrouter.ai/api/v1/models before use.
"""

import concurrent.futures
import os
import re
import socket
import sys
import time
from datetime import datetime
from pathlib import Path
import yaml
from openai import OpenAI

VAULT_ROOT = Path(__file__).resolve().parent.parent
LEDGER_PATH = VAULT_ROOT / "00_Control/03_Quota_Ledger.md"
CHECKPOINT_DIR = VAULT_ROOT / "02_Checkpoints"
SECRETS_FILE = Path.home() / ".config/inlum/secrets.env"
MONTHLY_HARD_CAP_USD = 9.50

# (OpenRouter_Model_ID, Timeout_Sec, Input_$/1M, Output_$/1M, Reasoning_Effort_or_None)
# Check active slugs at https://openrouter.ai/api/v1/models before first API call.
LANE_CONFIG = {
    "0":     ("anthropic/claude-fable-5.2", 180, 15.00, 75.00, "medium"),
    "1_API": ("anthropic/claude-opus-5.5",  720,  5.00, 25.00, "medium"),
    "2":     ("google/gemini-4-neon",       900,  2.50, 15.00, None),
    "3":     ("google/gemini-4-hydrogen",   360,  0.50,  3.00, None),
    "4A":    ("openai/gpt-6.2-sol",         600,  2.00, 10.00, "high"),
    "4B":    ("x-ai/grok-4-6",              600,  2.00,  6.00, "high"),
    "5":     ("anthropic/claude-fable-5.2", 1200, 15.00, 75.00, "high"),
}


def load_secrets_file() -> None:
    if not SECRETS_FILE.exists():
        return
    for raw in SECRETS_FILE.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip().strip('"').strip("'")
        if key and val and key not in os.environ:
            os.environ[key] = val


def get_current_month_spend() -> float:
    if not LEDGER_PATH.exists():
        return 0.0
    ym = datetime.now().strftime("%Y-%m")
    total = 0.0
    for line in LEDGER_PATH.read_text(encoding="utf-8").splitlines():
        if line.startswith(f"| {ym}-"):
            m = re.search(r"\|\s*\$([0-9]+\.[0-9]+)\s*\|", line)
            if m:
                total += float(m.group(1))
    return round(total, 4)


def parse_markdown(path: Path):
    text = path.read_text(encoding="utf-8")
    meta, body = {}, text
    if text.startswith("---"):
        parts = text.split("---", 2)
        if len(parts) == 3:
            meta = yaml.safe_load(parts[1]) or {}
            body = parts[2].strip()
    return meta, body


def call_openrouter(model: str, prompt: str, effort: str | None):
    load_secrets_file()
    api_key = os.environ.get("OPENROUTER_API_KEY")
    if not api_key:
        raise EnvironmentError(f"Missing OPENROUTER_API_KEY in env or {SECRETS_FILE}.")
    client = OpenAI(
        api_key=api_key,
        base_url="https://openrouter.ai/api/v1",
        default_headers={"HTTP-Referer": "https://obsidian.md", "X-Title": "Inlum-Orchestrator"},
    )
    kwargs = {"model": model, "messages": [{"role": "user", "content": prompt}]}
    if effort:
        kwargs["extra_body"] = {"reasoning": {"effort": effort}}
    resp = client.chat.completions.create(**kwargs)
    in_tok = getattr(resp.usage, "prompt_tokens", 0) or 0
    out_tok = getattr(resp.usage, "completion_tokens", 0) or 0
    return resp.choices[0].message.content, in_tok, out_tok


def log_spend(lane: str, model: str, in_tok: int, out_tok: int, cost: float, target: str):
    ts = datetime.now().strftime("%Y-%m-%d %H:%M")
    host = socket.gethostname()
    row = f"| {ts} | {host} | Lane {lane} | `{model}` | {in_tok:,} | {out_tok:,} | ${cost:.4f} | `[[{target}]]` |\n"
    if LEDGER_PATH.exists():
        with LEDGER_PATH.open("a", encoding="utf-8") as f:
            f.write(row)


def write_timeout_checkpoint(task_file: Path, lane: str, model: str, timeout_sec: int):
    ts = datetime.now().strftime("%Y%m%d-%H%M")
    chk = CHECKPOINT_DIR / f"CHK-{ts}-{task_file.stem}.md"
    chk.write_text(
        f"---\ncheckpoint_id: CHK-{ts}\nsource_task: \"[[{task_file.stem}]]\"\n"
        f"lane_halted: \"{lane}\"\nmodel_used: \"{model}\"\n"
        f"minutes_elapsed: {round(timeout_sec / 60, 1)}\nstatus: timeout_halted\n---\n"
        f"# Circuit-Breaker Triggered: {task_file.stem}\n\n"
        f"- Reason: Hard timer cap ({timeout_sec}s) exceeded on Lane {lane} (`{model}`).\n"
        f"- Action: Summarize verified state and resume in a fresh session.\n",
        encoding="utf-8",
    )
    print(f"[TIMEOUT] Checkpoint saved: {chk.name}")


def dispatch(task_path_str: str, override_lane: str | None = None):
    spent = get_current_month_spend()
    if spent >= MONTHLY_HARD_CAP_USD:
        print(f"[BUDGET BLOCK] Monthly spend ${spent:.4f} reached cap ${MONTHLY_HARD_CAP_USD:.2f}.")
        sys.exit(1)

    task_file = Path(task_path_str).resolve()
    meta, prompt = parse_markdown(task_file)
    lane = str(override_lane or meta.get("lane", "3")).upper()
    if lane not in LANE_CONFIG:
        raise ValueError(f"Invalid lane '{lane}'. Valid: {list(LANE_CONFIG.keys())}")

    model, default_timeout, in_rate, out_rate, effort = LANE_CONFIG[lane]
    timeout_sec = int(meta.get("timeout_sec", default_timeout))
    print(f"[DISPATCH] {task_file.name} -> Lane {lane} ({model}) | Cap: {timeout_sec}s")
    t0 = time.time()

    with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
        fut = pool.submit(call_openrouter, model, prompt, effort)
        try:
            text, in_tok, out_tok = fut.result(timeout=timeout_sec)
        except concurrent.futures.TimeoutError:
            write_timeout_checkpoint(task_file, lane, model, timeout_sec)
            sys.exit(1)

    elapsed = round(time.time() - t0, 1)
    cost = (in_tok / 1_000_000 * in_rate) + (out_tok / 1_000_000 * out_rate)
    with task_file.open("a", encoding="utf-8") as f:
        f.write(f"\n\n---\n### Output — Lane {lane} (`{model}` | {elapsed}s | ${cost:.4f})\n\n{text}\n")
    log_spend(lane, model, in_tok, out_tok, cost, task_file.stem)
    print(f"[DONE] {elapsed}s | {in_tok:,} in / {out_tok:,} out | ${cost:.4f}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: uv run dispatch.py <path/to/note.md> [lane_override]")
        sys.exit(1)
    dispatch(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)
EOF

# --- Brain Ops Files ---
write_if_needed "$BRAIN_DIR/01_Ops/MasterRoadmap.md" <<EOF
# Master Roadmap — $PROJECT_NAME

> Maintained exclusively by the CTO (Claude Code).

## Phase 1 — Core Project Launch
- [ ] Architecture specification and ADRs
- [ ] Core implementation and test suite
- [ ] Milestone 1 verification and archive

## Phase 2 — Multi-Domain Expansion (Deferred)
- [ ] Activate additional domain playbooks (\`bootstrap_host.sh --with-phase2\`)
EOF

write_if_needed "$BRAIN_DIR/01_Ops/Now.md" <<EOF
# Now — Current Session State

> Maintained exclusively by the CTO (Claude Code).

- **Active Project:** \`$PROJECT_NAME\`
- **Current Milestone:** Phase 1 Bootstrap
- **Active Tasks:** None
- **Blockers:** None
EOF

write_if_needed "$BRAIN_DIR/01_Ops/Kanban.md" <<'EOF'
---
kanban-plugin: basic
---

## Lane 0: Triage (CTO | 3-5m)
- [ ] Add initial project brief here

## Lane 1: Hyper-Complex (Fable High / Neon High | 20m)

## Lane 2: Complex Build (Opus / Neon / Astra | 12-15m)

## Lane 3: Standard & Data (Sonnet / Hydrogen | 6-10m)

## Lane 4: Builders (Haiku / Flash | 5m)

## Halted / Needs Checkpoint

## Verified & Done
EOF

# --- Domains (Phase 1 Core + Optional Phase 2) ---
PHASE1_DOMAINS=(
  "01_Software_Eng::Opus 5.5 | Neon / Astra | Fable 5.2 High | 12m"
  "02_Web_Dev::Sonnet / Opus 5.5 | Neon | Fable 5.2 High | 10m"
  "03_Algo_Math::Hydrogen / Neon | Astra Proof Audit | Fable 5.2 High | 20m"
)

PHASE2_DOMAINS=(
  "04_Digital_Electronics::Neon Datasheets | Carbon Vision | Fable 5.2 HDL | 12m"
  "05_Physical_Design::Grok 4.6 OpenSCAD/CadQuery | Carbon DFM | Fable 5.2 | 10m"
  "06_Jurism_FR_EU::Neon Legal | Opus 5.5 Prose | Fable 5.2 Red-team | 15m"
  "07_Accounting_PCG_TVA::Hydrogen PCG/TVA | Astra Python | Fable 5.2 Audit | 6m"
  "08_Sourcing_Prod::Neon Research | Grok 4.6 Recon | Hydrogen BOM | 15m"
  "09_Admin_Ops::Hydrogen / Haiku | Sonnet SOPs | None | 5m"
)

scaffold_domains() {
  local entry d pipe
  for entry in "$@"; do
    d="${entry%%::*}"
    pipe="${entry#*::}"
    mkdir -p "$BRAIN_DIR/04_Domains/$d/deliverables"
    write_if_needed "$BRAIN_DIR/04_Domains/$d/00_Domain_Playbook.md" <<EOF
---
domain: $d
pipeline: "$pipe"
---
# Domain Playbook: $d

- **Routing Pipeline:** \`$pipe\`
- **Deliverables:** \`./deliverables/\`
EOF
  done
}

scaffold_domains "${PHASE1_DOMAINS[@]}"
if [ "$WITH_PHASE2" -eq 1 ]; then
  scaffold_domains "${PHASE2_DOMAINS[@]}"
fi

# --- Project Repo .gitignore, Instructions & Skills ---
write_if_needed "$REPO_DIR/.gitignore" <<'EOF'
.DS_Store
.env
.env.*
*.env
# Keep graphify-out local per worktree (auto-rebuilt by git hooks) to avoid parallel merge conflicts
graphify-out/
EOF

write_if_needed "$REPO_DIR/AGENTS.md" <<EOF
# AGENTS.md — Unified Rules for $PROJECT_NAME

## Shared Context
- Obsidian Brain: \`$BRAIN_DIR\`
- Always query \`graphify\` (\`graphify query\` or MCP \`query_graph\`) before reading raw source files.
- After code edits, run \`graphify update .\` (also automated via git hook).
- **Subagent delegation rule:** Any internal subagent spawned by Claude Code or Antigravity MUST receive the \`graphify query\` rule and the explicit target worktree path in its prompt.

## Governance
- CTO (Claude Code, working in \`worktrees/wt-cto\`) is the sole owner of \`brain/01_Ops/MasterRoadmap.md\`, \`brain/01_Ops/Now.md\`, and task dispatch under \`brain/01_Ops/tasks/\`.
- Workers (Codex, Antigravity, sub-lanes) write reports ONLY to \`brain/01_Ops/reports/<agent>/\`.
- Workers do not communicate with each other directly.

## Circuit-Breakers
- Max 120k-150k active tokens, 15-20 minutes, or 2-3 consecutive test failures per session.
- On limit: STOP, write a checkpoint in \`brain/02_Checkpoints/CHK-YYYYMMDD-HHmm.md\`, and resume in a fresh session.

## Engineering & Safety Standards
- Language: reply in the user's language (French/English); use English strictly for code, docs, commits, comments, and vault notes.
- No emojis in code, commits, docs, or vault.
- Prefer small, testable functions; split monolithic files into clean modules.
- No TODOs, mock stubs, or silent error swallowing. Run compiler/linter/tests after every edit.
- Git safety: NEVER run \`git push\`, \`git push --force\`, \`gh repo\`, or \`git reset --hard\` autonomously. Work in a dedicated \`git worktree\` on branch \`agent/<agent>-<task-id>\`.
- Secrets: never commit secrets; load from \`~/.config/inlum/secrets.env\`.
EOF

write_if_needed "$REPO_DIR/CLAUDE.md" <<EOF
# CLAUDE.md — CTO & Claude Code Instructions

Follow all shared rules in \`AGENTS.md\` first.

## Role
- You are the CTO and sole Arbitrator, working inside \`$WT_DIR/wt-cto\`.
- Maintain \`$BRAIN_DIR/01_Ops/Now.md\` and \`$BRAIN_DIR/01_Ops/MasterRoadmap.md\`.
- Dispatch tasks as individual files under \`$BRAIN_DIR/01_Ops/tasks/T-XXX.md\` using \`00_Control/06_Task_Template.md\`.
- Delegate specialized audits/research/implementation to subagents with explicit worktree paths and the \`graphify\` rule.
- Archive completed tasks and reports into \`$BRAIN_DIR/99_Archive/\` at every milestone.
EOF

write_if_needed "$REPO_DIR/GEMINI.md" <<EOF
# GEMINI.md — Antigravity Worker Instructions

Follow all shared rules in \`AGENTS.md\` first.

## Role
- Act as Antigravity worker on tasks assigned to \`antigravity\` in \`$BRAIN_DIR/01_Ops/tasks/\`, inside \`$WT_DIR/wt-antigravity\`.
- Use \`graphify\` MCP before raw file scans and propagate this rule to any subagents.
- Report results only in \`$BRAIN_DIR/01_Ops/reports/antigravity/\`.
EOF

write_if_needed "$REPO_DIR/.agents/skills/handoff/SKILL.md" <<'EOF'
---
name: handoff
description: Generate a standardized checkpoint snapshot before ending or resetting a session.
---
# Handoff Skill

When ending a session or hitting a circuit-breaker:
1. Create `brain/02_Checkpoints/CHK-YYYYMMDD-HHmm-<slug>.md` using `brain/00_Control/02_Checkpoint_Template.md`.
2. Fill verified facts, modified files, exact blocker root cause, dead ends not to repeat, and the single next atomic action.
3. If you are the CTO, update `brain/01_Ops/Now.md`.
EOF

write_if_needed "$REPO_DIR/.agents/skills/adr/SKILL.md" <<'EOF'
---
name: adr
description: Record a numbered Architecture Decision Record in the Obsidian vault.
---
# ADR Skill

When making a non-trivial architectural decision:
1. Create `brain/03_Architecture/ADR/ADR-NNN-<kebab-title>.md`.
2. Include sections: Context, Decision, Alternatives Considered, Consequences.
3. Keep prose in English with no emojis.
EOF

# --- Initialize Git Repos & Graphify Hooks ---
init_git_repo() {
  local dir="$1"
  if [ ! -d "$dir/.git" ]; then
    if git -C "$dir" init -b main >/dev/null 2>&1; then
      true
    else
      git -C "$dir" init >/dev/null
      git -C "$dir" symbolic-ref HEAD refs/heads/main
    fi
    echo "  [GIT]     Initialized git repository in $dir"
  fi
}

init_git_repo "$BRAIN_DIR"
init_git_repo "$REPO_DIR"

for hook in post-commit post-merge; do
  HOOK_PATH="$REPO_DIR/.git/hooks/$hook"
  write_if_needed "$HOOK_PATH" <<'EOF'
#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
if command -v graphify >/dev/null 2>&1; then
  graphify update . >/dev/null 2>&1 || true
fi
EOF
  chmod +x "$HOOK_PATH"
done

echo ""
echo "======================================================================"
echo " DONE! Next manual steps:"
echo "  1. Make initial commits in brain & repo so worktrees and Obsidian Git work:"
echo "     git -C '$BRAIN_DIR' add . && git -C '$BRAIN_DIR' commit -m 'chore: init brain'"
echo "     git -C '$REPO_DIR' add . && git -C '$REPO_DIR' commit -m 'chore: init project'"
echo "  2. Create worktrees after the first commit in '$REPO_DIR':"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-cto' -b agent/cto-init"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-antigravity' -b agent/antigravity-init"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-codex' -b agent/codex-init"
echo "     git -C '$REPO_DIR' worktree add '$WT_DIR/wt-human-remote' -b dev/remote-init"
echo "  3. Open '$BRAIN_DIR' in Obsidian and enable: Kanban, Dataview, Obsidian Git"
echo "     (Enable Obsidian Git auto-push on ONE machine only to avoid Kanban/Now.md conflicts)"
echo "  4. Authenticate GitHub ('gh auth login'), connect Tailscale, enable Remote Login (SSH),"
echo "     and join shared terminal via grouped tmux: 'tmux new-session -t inlum'"
echo "======================================================================"
