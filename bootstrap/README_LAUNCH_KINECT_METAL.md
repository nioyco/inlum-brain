# Launch Guide — `kinect-metal` (Host Mac + Remote Mac + Starter 40 EUR Strategy)

This guide enables your associate (host Mac with cameras attached) and you (remote Mac) to bootstrap, verify, and run the `kinect-metal` project using **Google AI Pro (Neon)** + **Claude Pro (Opus/Sonnet)** + surgical **OpenRouter Fable 5.2** passes via `dispatch.py`.

---

## 1. Quick Start on Host Mac (Associate's MacBook)

Clone this brain repository into `~/work/inlum/brain` (avoid `~/Documents` to prevent macOS `sshd` Full Disk Access blocks) and run **one unified command**:

```bash
mkdir -p ~/work/inlum
git clone https://github.com/nioyco/inlum-brain.git ~/work/inlum/brain
bash ~/work/inlum/brain/bootstrap/setup_all.sh
```

`setup_all.sh` automatically:
1. Audits all installed vs missing tools (base toolchain + Rust/Metal/USB/Redis/Remote).
2. Asks **one confirmation `[y/N]`** before installing only what is missing.
3. Downloads `MetalToolchain` if needed, starts Redis, scaffolds `~/work/inlum/repos/kinect-metal` and the 4 isolated worktrees (`wt-cto`, `wt-antigravity`, `wt-codex`, `wt-human-remote`).
4. Runs `verify_setup.sh` (real `cargo test` + real Metal shader compile + Redis ping + SSH/Tailscale check) and reports `[READY]`.

*(To inspect without making any changes first: `bash ~/work/inlum/brain/bootstrap/setup_all.sh --check-only`.)*

Add your OpenRouter key for surgical Fable 5.2 passes in `~/.config/inlum/secrets.env` (`chmod 600`):
```bash
echo 'OPENROUTER_API_KEY=sk-or-v1-...' >> ~/.config/inlum/secrets.env
chmod 600 ~/.config/inlum/secrets.env
```

---

## 2. Launching Without Continuous Fable CTO (Starter 40 EUR Strategy)

- **Antigravity (Google AI Pro — Gemini 4 Neon / Hydrogen / Flash):** primary build engine for `T-002` (RayLut), `T-003` (`cam-metal`), `T-101` (OrbbecSDK v2 C headers), and large-context cross-reviews ($0 marginal cost).
- **Claude Code (Claude Pro — Opus / Sonnet / Haiku):** lightweight CTO (`Now.md`, `MasterRoadmap.md`), `T-001` (`cam-core`), `T-004` (`cam-redis` + `cam-replay`), and `unsafe`/FFI review ($0 marginal cost).
- **OpenRouter Fable 5.2 (`dispatch.py`):** surgical one-shot calls ONLY (hard-capped at `$9.50/mo` in `00_Control/dispatch.py`):
  - End of Phase 0 audit on `cam-metal` sync/unsafe diff.
  - Unblocking any ticket after 2 consecutive failures on Neon/Opus (send only the short `CHK-*.md` checkpoint).
  - Phase 2 USB 3 isochronous spike (`T-201`) and Phase 3 Azure Go/No-Go.
  ```bash
  uv run ~/work/inlum/brain/00_Control/dispatch.py ~/work/inlum/brain/02_Checkpoints/<note>.md 0
  ```

### Option A — Single-Harness Fast Start (Antigravity / Neon)
Open `~/work/inlum/worktrees/wt-antigravity` in Antigravity and run `T-001` -> `T-002` -> `T-003` -> `T-004` sequentially, enforcing `cargo clippy -- -D warnings && cargo test` after each ticket.

### Option B — Dual-Harness Start (Claude Pro + Google AI Pro)
- Claude Code in `wt-cto`: run `T-001`, then `T-004`.
- Antigravity (Neon) in `wt-antigravity`: run `T-002`, then `T-003`, then `T-101`.

---

## 3. Remote Access From Your Mac

1. **Host Mac:** enable *System Settings -> General -> Sharing -> Remote Login (SSH)*, connect **Tailscale**, prevent sleep (*Amphetamine* or `sudo pmset -c sleep 0 disablesleep 1`).
2. **Your Mac (`~/.ssh/config`):**
   ```sshconfig
   Host inlum-host
       HostName <host-tailscale-name>
       User <host-macos-user>
       ServerAliveInterval 30
       ServerAliveCountMax 3
       ForwardAgent yes
   ```
   Copy SSH key: `ssh-copy-id inlum-host`.
3. **Set your Git author identity** in your dedicated remote worktree:
   ```bash
   ssh inlum-host "git -C ~/work/inlum/worktrees/wt-human-remote config user.name 'Your Name' && \
                   git -C ~/work/inlum/worktrees/wt-human-remote config user.email 'your@email'"
   ```
4. **Daily workflow:**
   - **IDE (Remote-SSH):** connect to `inlum-host`, open `~/work/inlum/worktrees/wt-human-remote`.
   - **Shared terminal (`tmux` grouped session, independent window sizes):**
     - Host: `tmux new -s inlum`
     - Remote: `ssh inlum-host -t "tmux new-session -t inlum"`
   - **Local Redis tunnel:** `ssh -N -L 6379:127.0.0.1:6379 inlum-host`
   - **Offline Metal dev on your Mac (sync raw replays):**
     `rsync -avz --progress inlum-host:~/work/inlum/replays/ ~/work/inlum/replays/`
   - **Obsidian Git rule:** enable auto-push on **ONE machine only** (the host Mac) to avoid merge conflicts on `Now.md` and `Kanban.md`.
