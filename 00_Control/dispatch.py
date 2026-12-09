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
