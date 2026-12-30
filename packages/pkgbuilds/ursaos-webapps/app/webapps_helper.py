#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Thin Python bridge between UrsaOS Web-Apps (QML) and Deskify CLI.
import glob
import json
import os
import shlex
import shutil
import subprocess
import sys


def detect_browsers() -> list:
    candidates = [
        "chromium",
        "google-chrome-stable",
        "google-chrome",
        "brave",
        "brave-browser",
        "vivaldi-stable",
        "vivaldi",
        "microsoft-edge-stable",
    ]
    return [b for b in candidates if shutil.which(b)]


def data_home() -> str:
    return os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")


def bin_home() -> str:
    return os.environ.get("XDG_BIN_HOME") or os.path.expanduser("~/.local/bin")


def list_apps() -> dict:
    apps_dir = os.path.join(data_home(), "deskify", "apps")
    icon_dir = os.path.join(data_home(), "icons", "hicolor", "128x128", "apps")
    items = []
    if os.path.isdir(apps_dir):
        for p in sorted(glob.glob(os.path.join(apps_dir, "*.json"))):
            try:
                with open(p, "r", encoding="utf-8") as f:
                    d = json.load(f)
                aid = d.get("id") or os.path.splitext(os.path.basename(p))[0]
                icon_p = os.path.join(icon_dir, f"{aid}.png")
                items.append({
                    "id": aid,
                    "name": d.get("name") or aid,
                    "url": d.get("url") or "",
                    "backend": str(d.get("backend") or "chromium").lower(),
                    "profile_scope": str(d.get("profile_scope") or "isolated").lower(),
                    "fullscreen": bool(d.get("fullscreen")),
                    "no_decorations": bool(d.get("no_decorations")),
                    "dark_mode": bool(d.get("dark_mode")),
                    "width": d.get("width"),
                    "height": d.get("height"),
                    "user_agent": d.get("user_agent") or "",
                    "icon": icon_p if os.path.isfile(icon_p) else "",
                })
            except Exception:
                continue
    return {"ok": True, "apps": items}


def build_or_update(req: dict, is_update: bool) -> dict:
    url = (req.get("url") or "").strip()
    name = (req.get("name") or "").strip()
    aid = (req.get("id") or "").strip()
    if not is_update and (not url or not name):
        return {"ok": False, "error": "URL und Name sind erforderlich."}
    if is_update and not aid:
        return {"ok": False, "error": "App-ID fehlt."}

    cmd = ["deskify", "update", aid] if is_update else ["deskify", "build"]
    if url:
        cmd.extend(["--url", url])
    if name:
        cmd.extend(["--name", name])
    icon = (req.get("icon") or "").strip()
    if icon:
        cmd.extend(["--icon", icon])
    backend = (req.get("backend") or "chromium").strip().lower()
    if backend in ("chromium", "tauri"):
        cmd.extend(["--backend", backend])
    scope = (req.get("profile_scope") or "isolated").strip().lower()
    if scope in ("isolated", "shared"):
        cmd.extend(["--profile-scope", scope])
    ua = (req.get("user_agent") or "").strip()
    if ua:
        cmd.extend(["--user-agent", ua])
    w = str(req.get("width") or "").strip()
    h = str(req.get("height") or "").strip()
    if w:
        cmd.extend(["--width", w])
    if h:
        cmd.extend(["--height", h])

    if req.get("fullscreen"):
        cmd.append("--fullscreen")
    elif is_update:
        cmd.append("--no-fullscreen")

    if req.get("no_decorations"):
        cmd.append("--no-decorations")
    elif is_update:
        cmd.append("--decorations")

    if req.get("dark_mode"):
        cmd.append("--dark-mode")
    elif is_update:
        cmd.append("--light-mode")

    try:
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=180)
    except FileNotFoundError:
        return {"ok": False, "error": "deskify CLI nicht gefunden."}
    except Exception as e:
        return {"ok": False, "error": str(e)}

    if r.returncode != 0:
        msg = (r.stderr or r.stdout or "deskify Fehler").strip().splitlines()[-1]
        return {"ok": False, "error": msg[:240]}
    return {"ok": True, "output": (r.stdout or "").strip()[-600:]}


def remove_app(aid: str) -> dict:
    if not aid:
        return {"ok": False, "error": "App-ID fehlt."}
    r = subprocess.run(["deskify", "remove", aid], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=30)
    if r.returncode != 0:
        return {"ok": False, "error": (r.stderr or r.stdout or "Entfernen fehlgeschlagen.").strip()[:220]}
    return {"ok": True}


def launch_app(aid: str) -> dict:
    # 1. Preferred: ~/.local/share/applications/<id>.desktop (Chromium apps have no ~/.local/bin wrapper)
    desktop = os.path.join(data_home(), "applications", f"{aid}.desktop")
    if os.path.isfile(desktop):
        exec_line = ""
        try:
            with open(desktop, "r", encoding="utf-8") as f:
                for raw in f:
                    if raw.startswith("Exec="):
                        exec_line = raw[5:].strip()
                        break
        except Exception as e:
            return {"ok": False, "error": f"Desktop-Eintrag nicht lesbar: {e}"}
        if exec_line:
            try:
                args = [a for a in shlex.split(exec_line) if not a.startswith("%")]
                subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
                return {"ok": True}
            except Exception as e:
                return {"ok": False, "error": f"Start fehlgeschlagen: {e}"}

    # 2. Fallback: ~/.local/bin/<id> (Tauri backend)
    exe = os.path.join(bin_home(), aid)
    if os.path.isfile(exe) and os.access(exe, os.X_OK):
        subprocess.Popen([exe], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True}
    return {"ok": False, "error": f"Starter nicht gefunden: {aid}"}


def doctor() -> dict:
    try:
        r = subprocess.run(["deskify", "doctor"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=20)
        raw = (r.stdout + ("\n" + r.stderr if r.stderr else "")).strip()
    except Exception as e:
        return {"ok": False, "error": str(e)}

    checks = []
    cur = None
    for ln in raw.splitlines():
        s = ln.strip()
        if s.startswith("[ok] ") or s.startswith("[warn] ") or s.startswith("[error] ") or s.startswith("[err] ") or s.startswith("[info] "):
            if cur:
                checks.append(cur)
            tag = s[1:s.index("]")]
            level = "error" if tag in ("err", "error") else tag
            body = s[s.index("]") + 2:]
            name, detail = (body.split(":", 1) + [""])[:2]
            cur = {"level": level, "name": name.strip(), "detail": detail.strip(), "hint": "", "fixCmd": "", "fixLabel": ""}
        elif s.startswith("Next:") and cur:
            cur["hint"] = s[5:].strip()
    if cur:
        checks.append(cur)

    # Attach Arch / UrsaOS one-click fix hints in German
    for c in checks:
        low = c["name"].lower()
        if c["level"] == "ok" or c["level"] == "info":
            continue
        if low in ("cargo", "rustc"):
            c["hint"] = "Nur für das optionale Tauri-Backend nötig (Rust-Toolchain)."
            c["fixCmd"] = "sudo pacman -S --needed rust"
            c["fixLabel"] = "Rust installieren"
        elif "tauri cli" in low:
            c["hint"] = "Nur für das optionale Tauri-Backend nötig (benötigt Rust/cargo)."
            c["fixCmd"] = "cargo install tauri-cli --version '^2.0.0'"
            c["fixLabel"] = "Tauri CLI installieren"
        elif "webkitgtk" in low:
            c["hint"] = "Nur für das optionale Tauri-Backend nötig (WebKitGTK 4.1)."
            c["fixCmd"] = "sudo pacman -S --needed webkit2gtk-4.1"
            c["fixLabel"] = "WebKitGTK installieren"
        elif "chromium" in low:
            c["hint"] = "Für das Standard-Chromium-Backend wird Chromium, Chrome oder Brave benötigt."
            c["fixCmd"] = "sudo pacman -S --needed chromium"
            c["fixLabel"] = "Chromium installieren"

    chromium_ok = any("chromium" in c["name"].lower() and c["level"] == "ok" for c in checks)
    return {"ok": True, "text": raw, "checks": checks, "chromiumOk": chromium_ok}


def main():
    try:
        req = json.loads(sys.stdin.readline() or "{}")
    except Exception:
        print(json.dumps({"ok": False, "error": "Ungültige Anfrage"}))
        return
    op = req.get("op", "list")
    if op == "list":
        res = list_apps()
    elif op == "env":
        bs = detect_browsers()
        res = {"ok": True, "browsers": bs, "hasChromium": len(bs) > 0}
    elif op == "build":
        res = build_or_update(req, False)
    elif op == "update":
        res = build_or_update(req, True)
    elif op == "remove":
        res = remove_app(req.get("id", ""))
    elif op == "launch":
        res = launch_app(req.get("id", ""))
    elif op == "doctor":
        res = doctor()
    else:
        res = {"ok": False, "error": f"Unbekannte Operation: {op}"}
    print(json.dumps(res))


if __name__ == "__main__":
    main()
