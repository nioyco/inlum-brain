# Launch Guide — `kinect-metal` (Host Mac + Remote Mac + Starter 40 EUR Strategy)

This guide enables your associate (host Mac with cameras attached) and you (remote Mac) to bootstrap, verify, and run the `kinect-metal` project using **Google AI Pro (Neon)** + **Claude Pro (Opus/Sonnet)** + surgical **OpenRouter Fable 5.2** passes via `dispatch.py`.

---

## 1. Quick Start on Host Mac (Associate's MacBook)

Clone this brain repository directly into `~/work/inlum/brain` (avoid `~/Documents` to prevent macOS `sshd` Full Disk Access blocks):

```bash
mkdir -p ~/work/inlum
git clone https://github.com/nioyco/inlum-brain.git ~/work/inlum/brain

# 1. Audit & install base multi-agent toolchain (Homebrew, git, gh, uv, tmux, tailscale, claude, graphify, obsidian)
bash ~/work/inlum/brain/bootstrap/bootstrap_host.sh --check-only
bash ~/work/inlum/brain/bootstrap/bootstrap_host.sh --install --root "$HOME/work/inlum" --project kinect-metal

# 2. Audit & install kinect-metal deps (Rust, cmake, libusb, jpeg-turbo, redis) and scaffold Cargo workspace
bash ~/work/inlum/brain/bootstrap/bootstrap_kinect_metal.sh --check-only
bash ~/work/inlum/brain/bootstrap/bootstrap_kinect_metal.sh --install-deps --root "$HOME/work/inlum" --project kinect-metal

# 3. Ensure Apple Metal Toolchain is installed (required on Xcode 26 / macOS 26+)
xcodebuild -downloadComponent MetalToolchain

# 4. Start local Redis (optional: enable `unixsocket /tmp/redis.sock` in /opt/homebrew/etc/redis.conf)
brew services start redis

# 5. Pre-flight proof (Cargo test + real Metal shader compile + Redis + SSH/Tailscale)
bash ~/work/inlum/brain/bootstrap/verify_setup.sh --root "$HOME/work/inlum" --project kinect-metal
```

Once `verify_setup.sh` reports `0 failed`, create the initial project commit and isolated worktrees:

```bash
git -C ~/work/inlum/repos/kinect-metal add .
git -C ~/work/inlum/repos/kinect-metal commit -m "chore: init kinect-metal workspace"

git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-cto -b agent/cto-init
git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-antigravity -b agent/antigravity-init
git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-codex -b agent/codex-init
git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-human-remote -b dev/remote-init
```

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
