#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""UrsaOS Taiga agent detector & live usage collector (zero fake quotas).

Polls real OAuth usage endpoints when the corresponding CLI is signed in
locally (Claude Code, Codex CLI) with a 5-minute disk cache so APIs are never
hammered. Tokens are kept strictly in memory and never printed or logged.
"""

from __future__ import annotations

import datetime as dt
import json
import os
import shutil
import subprocess
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

CACHE_TTL_SECONDS = 300

AGENTS = [
    ("agy", "Antigravity CLI", "Google", "~/.gemini/antigravity", "agy"),
    ("gemini", "Gemini CLI", "Google", "~/.gemini", "gemini"),
    ("claude", "Claude Code", "Anthropic", "~/.claude", "claude"),
    ("codex", "Codex CLI", "OpenAI", "~/.codex", "codex"),
    ("opencode", "OpenCode", "Open Source", "~/.config/opencode", "opencode"),
    ("copilot", "Copilot CLI", "GitHub", "~/.config/github-copilot", "copilot"),
    ("freebuff", "Freebuff", "Freebuff", "~/.config/freebuff", "freebuff"),
    ("hermes", "Hermes CLI", "Nous Research", "~/.hermes", "hermes"),
    ("cursor", "Cursor", "Editor", "~/.cursor", "cursor"),
    ("aichat", "aichat", "Arch-Repo", "~/.config/aichat", "aichat"),
    ("ollama", "Ollama", "Lokal", "~/.ollama", "ollama list"),
]


def state_dir() -> Path:
    base = Path(os.environ.get("XDG_STATE_HOME") or (Path.home() / ".local" / "state"))
    d = base / "ursaos" / "agent-usage"
    d.mkdir(parents=True, exist_ok=True)
    return d


def read_json(path: Path) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def format_reset(resets_at: Any) -> str:
    if resets_at is None or resets_at == "":
        return ""
    now = time.time()
    target: float | None = None
    if isinstance(resets_at, (int, float)):
        target = float(resets_at)
        if target > 1e12:  # ms epoch
            target /= 1000.0
    elif isinstance(resets_at, str):
        try:
            iso = resets_at.replace("Z", "+00:00")
            target = dt.datetime.fromisoformat(iso).timestamp()
        except Exception:
            return ""
    if target is None:
        return ""
    delta = int(max(0, target - now))
    if delta == 0:
        return "Jetzt"
    days, rem = divmod(delta, 86400)
    hours, rem = divmod(rem, 3600)
    mins = rem // 60
    if days > 0:
        return f"{days} Tg. {hours} Std."
    if hours > 0:
        return f"{hours} Std. {mins} Min."
    return f"{max(1, mins)} Min."


def http_get_json(url: str, headers: dict[str, str], timeout: int = 5) -> dict[str, Any] | None:
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            if resp.status == 200:
                data = json.loads(resp.read().decode("utf-8"))
                return data if isinstance(data, dict) else None
    except (urllib.error.URLError, TimeoutError, ValueError, OSError):
        return None
    return None


def fetch_claude_limits() -> tuple[str, list[dict[str, Any]]] | None:
    creds = read_json(Path.home() / ".claude" / ".credentials.json")
    oauth = creds.get("claudeAiOauth")
    if not isinstance(oauth, dict):
        return None
    token = oauth.get("accessToken")
    if not isinstance(token, str) or not token:
        return None
    plan = str(oauth.get("subscriptionType") or "")
    payload = http_get_json(
        "https://api.anthropic.com/api/oauth/usage",
        {
            "Authorization": f"Bearer {token}",
            "anthropic-beta": "oauth-2025-04-20",
            "Accept": "application/json",
        },
    )
    if not payload:
        return None
    limits: list[dict[str, Any]] = []
    for key, label in (("five_hour", "Sitzung"), ("seven_day", "Wöchentlich")):
        bucket = payload.get(key)
        if not isinstance(bucket, dict):
            continue
        util = bucket.get("utilization")
        if util is None:
            continue
        try:
            pct = max(0.0, min(100.0, float(util)))
        except Exception:
            continue
        limits.append({
            "label": label,
            "percent": round(pct, 1),
            "reset": format_reset(bucket.get("resets_at")),
        })
    return plan, limits


def fetch_codex_limits() -> tuple[str, list[dict[str, Any]]] | None:
    auth = read_json(Path.home() / ".codex" / "auth.json")
    tokens = auth.get("tokens")
    if not isinstance(tokens, dict):
        return None
    token = tokens.get("access_token")
    if not isinstance(token, str) or not token:
        return None
    payload = http_get_json(
        "https://chatgpt.com/backend-api/wham/usage",
        {
            "Authorization": f"Bearer {token}",
            "Accept": "application/json",
            "User-Agent": "UrsaOS-Taiga/0.1",
        },
    )
    if not payload:
        return None
    plan = str(payload.get("plan_type") or "")
    rl = payload.get("rate_limit")
    if not isinstance(rl, dict):
        return plan, []
    limits: list[dict[str, Any]] = []
    for key, label in (("primary_window", "Sitzung"), ("secondary_window", "Wöchentlich")):
        win = rl.get(key)
        if not isinstance(win, dict):
            continue
        used = win.get("used_percent")
        if used is None:
            continue
        try:
            pct = max(0.0, min(100.0, float(used)))
        except Exception:
            continue
        limits.append({
            "label": label,
            "percent": round(pct, 1),
            "reset": format_reset(win.get("reset_at")),
        })
    return plan, limits


def get_limits_cached(agent_id: str) -> tuple[str, list[dict[str, Any]]]:
    cache_file = state_dir() / f"{agent_id}.json"
    cached = read_json(cache_file)
    fetched_at = float(cached.get("fetchedAt") or 0)
    age = time.time() - fetched_at

    def parse_limits(raw: Any) -> list[dict[str, Any]]:
        out: list[dict[str, Any]] = []
        if not isinstance(raw, list):
            return out
        for lim in raw:
            if not isinstance(lim, dict):
                continue
            label = str(lim.get("label") or lim.get("window") or "Sitzung")
            pct = lim.get("percent") if lim.get("percent") is not None else lim.get("usedPercent")
            try:
                pct_val = max(0.0, min(100.0, float(pct)))
            except Exception:
                continue
            reset = str(lim.get("resetText") or lim.get("reset") or "")
            out.append({"label": label, "percent": round(pct_val, 1), "reset": reset})
        return out

    # Return fresh cache if younger than TTL
    if cached and age < CACHE_TTL_SECONDS:
        return str(cached.get("plan") or ""), parse_limits(cached.get("limits"))

    live: tuple[str, list[dict[str, Any]]] | None = None
    if agent_id == "claude":
        live = fetch_claude_limits()
    elif agent_id == "codex":
        live = fetch_codex_limits()

    if live is not None:
        plan, limits = live
        try:
            tmp = cache_file.with_suffix(".json.tmp")
            tmp.write_text(
                json.dumps({"fetchedAt": time.time(), "plan": plan, "limits": limits}),
                encoding="utf-8",
            )
            os.replace(tmp, cache_file)
        except OSError:
            pass
        return plan, limits

    # Fall back to stale cache if present
    if cached:
        return str(cached.get("plan") or ""), parse_limits(cached.get("limits"))
    return "", []


def is_running(proc_name: str) -> bool:
    try:
        r = subprocess.run(
            ["pgrep", "-x", proc_name],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=1,
        )
        return r.returncode == 0
    except Exception:
        return False


def count_recent_files(root: Path, suffixes: tuple[str, ...], max_files: int = 300) -> tuple[int, int]:
    if not root.is_dir():
        return 0, 0
    now = time.time()
    day_cut = now - 86400
    week_cut = now - 7 * 86400
    d1 = 0
    d7 = 0
    seen = 0
    try:
        for dirpath, _dirnames, filenames in os.walk(root):
            for fn in filenames:
                if not fn.endswith(suffixes):
                    continue
                seen += 1
                if seen > max_files:
                    return d1, d7
                try:
                    mtime = os.path.getmtime(os.path.join(dirpath, fn))
                except OSError:
                    continue
                if mtime >= week_cut:
                    d7 += 1
                    if mtime >= day_cut:
                        d1 += 1
    except Exception:
        pass
    return d1, d7


def local_activity(agent_id: str) -> tuple[int, int]:
    home = Path.home()
    if agent_id == "claude":
        return count_recent_files(home / ".claude" / "projects", (".jsonl",))
    if agent_id == "codex":
        return count_recent_files(home / ".codex" / "sessions", (".jsonl",))
    if agent_id == "agy":
        return count_recent_files(home / ".gemini" / "antigravity" / "conversations", (".db", ".pb", ".jsonl"))
    if agent_id == "gemini":
        return count_recent_files(home / ".gemini", (".json", ".jsonl"))
    if agent_id == "opencode":
        return count_recent_files(home / ".local" / "share" / "opencode", (".json", ".db"))
    return 0, 0


def ollama_models() -> list[dict[str, str]]:
    if not shutil.which("ollama"):
        return []
    out: list[dict[str, str]] = []
    try:
        r = subprocess.run(
            ["ollama", "list"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=3,
        )
        for ln in (r.stdout or "").splitlines()[1:]:
            parts = ln.split()
            if parts:
                size = f"{parts[2]} {parts[3]}" if len(parts) >= 4 else ""
                out.append({"name": parts[0], "size": size})
    except Exception:
        pass
    return out


def main() -> None:
    installed: list[dict[str, Any]] = []
    running = 0
    for bid, name, tag, cfg, cmd in AGENTS:
        bins = [bid]
        if bid == "agy":
            bins = ["agy", "antigravity", "antigravity-ide"]
        elif bid == "hermes":
            bins = ["hermes", "hermes-agent"]
        found_bin = next((b for b in bins if shutil.which(b)), None)
        has_cfg = os.path.exists(os.path.expanduser(cfg))
        if not found_bin and not (bid == "agy" and has_cfg):
            continue
        run = any(is_running(b) for b in bins)
        if run:
            running += 1
        plan, limits = get_limits_cached(bid)
        s24, s7 = local_activity(bid)
        installed.append({
            "id": bid,
            "name": "Antigravity" if (bid == "agy" and found_bin in ("antigravity", "antigravity-ide")) else name,
            "tag": tag,
            "plan": plan,
            "cmd": found_bin or cmd,
            "running": run,
            "configured": has_cfg,
            "limits": limits,
            "sessions24h": s24,
            "sessions7d": s7,
        })
    print(json.dumps({
        "installed": installed,
        "running": running,
        "models": ollama_models(),
    }))


if __name__ == "__main__":
    main()
