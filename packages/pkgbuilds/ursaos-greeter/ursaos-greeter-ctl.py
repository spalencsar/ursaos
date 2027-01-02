#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Minimal greetd IPC + session/user discovery helper for ursaos-greeter."""
import configparser
import json
import os
import pwd
import shlex
import socket
import struct
import subprocess
import sys
from pathlib import Path

STATE_FILE = Path("/var/lib/greetd/ursaos-last.json")


def greetd_call(req: dict) -> dict:
    sock_path = os.environ.get("GREETD_SOCK", "")
    if not sock_path:
        return {"type": "error", "error_type": "no_socket", "description": "GREETD_SOCK ist nicht gesetzt (Testmodus)."}
    data = json.dumps(req).encode("utf-8")
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(15.0)
        s.connect(sock_path)
        s.sendall(struct.pack("=I", len(data)) + data)
        hdr = b""
        while len(hdr) < 4:
            chunk = s.recv(4 - len(hdr))
            if not chunk:
                return {"type": "error", "error_type": "eof", "description": "Verbindung zu greetd geschlossen."}
            hdr += chunk
        (length,) = struct.unpack("=I", hdr)
        body = b""
        while len(body) < length:
            chunk = s.recv(length - len(body))
            if not chunk:
                break
            body += chunk
    return json.loads(body.decode("utf-8"))


def list_users() -> list[dict]:
    users = []
    for p in pwd.getpwall():
        if 1000 <= p.pw_uid <= 60513 and p.pw_shell not in ("/usr/bin/nologin", "/bin/false", "/sbin/nologin"):
            real = (p.pw_gecos or "").split(",")[0].strip()
            users.append({"username": p.pw_name, "display": real or p.pw_name})
    users.sort(key=lambda u: u["username"])
    return users


def list_sessions() -> list[dict]:
    sessions = []
    sess_dir = Path("/usr/share/wayland-sessions")
    if sess_dir.is_dir():
        for fp in sorted(sess_dir.glob("*.desktop")):
            cp = configparser.ConfigParser(interpolation=None)
            try:
                cp.read(fp, encoding="utf-8")
                de = cp["Desktop Entry"]
                exec_cmd = de.get("Exec", "").strip()
                name = de.get("Name", fp.stem).strip()
                if not exec_cmd:
                    continue
                sessions.append({"id": fp.stem, "name": name, "exec": exec_cmd})
            except Exception:
                continue
    # Prefer only UrsaOS Taiga sessions; keep others only if no UrsaOS session is installed.
    ursaos_sessions = [s for s in sessions if "ursaos" in s["id"]]
    if ursaos_sessions:
        sessions = ursaos_sessions
    sessions.sort(key=lambda s: s["name"].lower())
    return sessions


def load_last() -> dict:
    try:
        if STATE_FILE.is_file():
            return json.loads(STATE_FILE.read_text(encoding="utf-8"))
    except Exception:
        pass
    return {}


def save_last(username: str, session_id: str) -> None:
    try:
        STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
        STATE_FILE.write_text(json.dumps({"user": username, "session": session_id}), encoding="utf-8")
    except OSError:
        pass


def cmd_info() -> int:
    print(json.dumps({
        "users": list_users(),
        "sessions": list_sessions(),
        "last": load_last(),
        "hostname": socket.gethostname().split(".")[0],
        "has_socket": bool(os.environ.get("GREETD_SOCK")),
    }, ensure_ascii=False))
    return 0


def cmd_login() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        print(json.dumps({"ok": False, "error": "Ungültige Anfrage."}))
        return 1

    username = str(payload.get("user") or "").strip()
    password = str(payload.get("password") or "")
    exec_cmd = str(payload.get("exec") or "").strip()
    session_id = str(payload.get("session_id") or "").strip()

    if not username or not password:
        print(json.dumps({"ok": False, "error": "Benutzername oder Passwort fehlt."}))
        return 1
    if not exec_cmd:
        print(json.dumps({"ok": False, "error": "Keine Session ausgewählt."}))
        return 1

    res = greetd_call({"type": "create_session", "username": username})
    while res.get("type") == "auth_message":
        mtype = res.get("auth_message_type")
        if mtype in ("secret", "visible"):
            res = greetd_call({"type": "post_auth_message_response", "response": password})
        else:
            res = greetd_call({"type": "post_auth_message_response"})

    if res.get("type") != "success":
        try:
            greetd_call({"type": "cancel_session"})
        except Exception:
            pass
        desc = res.get("description") or "Anmeldung fehlgeschlagen."
        if res.get("error_type") == "auth_error":
            desc = "Falsches Passwort oder Konto vorübergehend gesperrt."
        print(json.dumps({"ok": False, "error": desc}, ensure_ascii=False))
        return 1

    sess_env = [
        "XDG_SESSION_TYPE=wayland",
        "XDG_CURRENT_DESKTOP=Hyprland",
        "XDG_SESSION_DESKTOP=Hyprland",
    ]
    start_res = greetd_call({
        "type": "start_session",
        "cmd": shlex.split(exec_cmd),
        "env": sess_env,
    })
    if start_res.get("type") != "success":
        print(json.dumps({"ok": False, "error": start_res.get("description") or "Session konnte nicht gestartet werden."}, ensure_ascii=False))
        return 1

    save_last(username, session_id)
    print(json.dumps({"ok": True}))
    return 0


def main() -> int:
    action = sys.argv[1] if len(sys.argv) > 1 else "info"
    if action == "info":
        return cmd_info()
    if action == "login":
        return cmd_login()
    if action == "poweroff":
        return subprocess.run(["systemctl", "poweroff"]).returncode
    if action == "reboot":
        return subprocess.run(["systemctl", "reboot"]).returncode
    print(json.dumps({"ok": False, "error": f"Unbekannte Aktion: {action}"}))
    return 2


if __name__ == "__main__":
    sys.exit(main())
