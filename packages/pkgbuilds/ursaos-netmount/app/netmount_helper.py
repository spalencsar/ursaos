#!/usr/bin/env python3
"""JSON stdin/stdout helper for UrsaOS Netzwerk-Laufwerke (ursaos-netmount).

Reads a single JSON line from stdin so SMB passwords never appear in argv,
process listings, environment variables, or shell logs.
"""
import json
import os
import re
import shutil
import subprocess
import sys

FSTAB = os.environ.get("NETMOUNT_FSTAB", "/etc/fstab")
CRED_DIR = "/etc/netmount/credentials"
NETMOUNT_BIN = "/usr/bin/netmount"


def reply(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def parse_comment_meta(line):
    m = re.match(r"^#\s*netmount\s+(.+)$", line.strip())
    if not m:
        return None
    meta = {}
    for token in m.group(1).split():
        if "=" in token:
            k, v = token.split("=", 1)
            meta[k] = v
    return meta if "type" in meta and "target" in meta else None


def active_mounts():
    """Return dict target -> {fstype, source, options} ignoring autofs stubs."""
    mounts = {}
    try:
        res = subprocess.run(
            ["findmnt", "--real", "--list", "--noheadings", "--output", "TARGET,FSTYPE,SOURCE,OPTIONS"],
            capture_output=True, text=True, timeout=5
        )
        for line in res.stdout.splitlines():
            parts = line.split(None, 3)
            if len(parts) < 3:
                continue
            target, fstype, source = parts[0], parts[1], parts[2]
            opts = parts[3] if len(parts) > 3 else ""
            if fstype == "autofs":
                continue
            mounts[target] = {"fstype": fstype, "source": source, "options": opts}
    except Exception:
        pass
    return mounts


def autofs_targets():
    targets = set()
    try:
        res = subprocess.run(
            ["findmnt", "--types", "autofs", "--list", "--noheadings", "--output", "TARGET"],
            capture_output=True, text=True, timeout=5
        )
        for line in res.stdout.splitlines():
            t = line.strip()
            if t:
                targets.add(t)
    except Exception:
        pass
    return targets


def parse_opt_value(opts, key):
    for part in opts.split(","):
        if part.startswith(key + "="):
            return part.split("=", 1)[1]
    return ""


def op_list():
    entries = []
    if not os.path.isfile(FSTAB):
        reply({"ok": True, "entries": []})
        return

    mounted = active_mounts()
    auto_set = autofs_targets()

    with open(FSTAB, "r", encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()

    i = 0
    while i < len(lines):
        meta = parse_comment_meta(lines[i])
        if meta and i + 1 < len(lines):
            nxt = lines[i + 1].strip()
            parts = nxt.split("\t") if "\t" in nxt else nxt.split()
            if len(parts) >= 4:
                source = parts[0]
                target = parts[1]
                fstype = parts[2]
                opts = parts[3]
                opt_list = opts.split(",")
                ro = "ro" in opt_list
                vers = parse_opt_value(opts, "vers")
                idle = parse_opt_value(opts, "x-systemd.idle-timeout")
                is_mounted = target in mounted
                is_auto = target in auto_set or "x-systemd.automount" in opt_list
                entries.append({
                    "type": meta.get("type", fstype).lower(),
                    "source": meta.get("source", source),
                    "target": meta.get("target", target),
                    "fstype": fstype,
                    "ro": ro,
                    "vers": vers,
                    "idleTimeout": idle if idle and idle != "0" else "",
                    "creds": meta.get("creds", "-"),
                    "mounted": is_mounted,
                    "automount": is_auto,
                    "options": opts,
                })
                i += 2
                continue
        i += 1

    reply({"ok": True, "entries": entries})


def op_env():
    tools = {
        "netmount": shutil.which("netmount") is not None,
        "mountNfs": shutil.which("mount.nfs") is not None or os.path.exists("/usr/sbin/mount.nfs") or os.path.exists("/sbin/mount.nfs"),
        "mountCifs": shutil.which("mount.cifs") is not None or os.path.exists("/usr/sbin/mount.cifs") or os.path.exists("/sbin/mount.cifs"),
        "pkexec": shutil.which("pkexec") is not None,
        "gum": shutil.which("gum") is not None,
    }
    reply({"ok": True, "tools": tools, "home": os.path.expanduser("~"), "uid": os.getuid(), "gid": os.getgid()})


def make_cred_filename(target):
    safe = re.sub(r"[^A-Za-z0-9._-]+", "_", target.strip("/")) or "share"
    return os.path.join(CRED_DIR, safe + ".cred")


def op_privileged(req):
    """Runs as root (invoked via pkexec). Reads JSON payload on stdin."""
    if os.geteuid() != 0:
        reply({"ok": False, "error": "Root-Rechte erforderlich (pkexec fehlgeschlagen)."})
        return

    sub = req.get("sub", "")
    if sub == "add":
        share_type = (req.get("type") or "").strip().lower()
        source = (req.get("source") or "").strip()
        target = (req.get("target") or "").strip()
        ro = bool(req.get("ro", False))
        vers = (req.get("vers") or "").strip()
        idle = (req.get("idleTimeout") or "").strip()
        extra_opts = (req.get("options") or "").strip()
        no_probe = bool(req.get("noProbe", False))
        guest = bool(req.get("guest", False))
        username = (req.get("username") or "").strip()
        domain = (req.get("domain") or "").strip()
        password = req.get("password") or ""
        caller_uid = str(req.get("uid", 1000))
        caller_gid = str(req.get("gid", 1000))

        if share_type not in ("nfs", "smb"):
            reply({"ok": False, "error": "Ungültiger Typ (nur nfs oder smb)."})
            return
        if not source or not target:
            reply({"ok": False, "error": "Quelle und Mountpoint sind Pflicht."})
            return

        cmd = [NETMOUNT_BIN, "add", share_type, source, target]
        if ro:
            cmd.append("--ro")
        if vers:
            cmd.extend(["--vers", vers])
        if idle:
            cmd.extend(["--idle-timeout", idle])
        if extra_opts:
            cmd.extend(["--options", extra_opts])
        if no_probe:
            cmd.append("--no-probe")

        created_cred = None
        if share_type == "smb":
            cmd.extend(["--uid", caller_uid, "--gid", caller_gid])
            if guest:
                cmd.append("--guest")
            else:
                if not username:
                    reply({"ok": False, "error": "SMB-Benutzername fehlt (oder Gast aktivieren)."})
                    return
                if not password:
                    reply({"ok": False, "error": "SMB-Passwort fehlt."})
                    return
                os.makedirs(CRED_DIR, mode=0o700, exist_ok=True)
                os.chmod(CRED_DIR, 0o700)
                cred_path = make_cred_filename(target)
                # Write atomically with mode 0600, root-owned.
                tmp_path = cred_path + ".tmp"
                lines = [f"username={username}", f"password={password}"]
                if domain:
                    lines.append(f"domain={domain}")
                fd = os.open(tmp_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
                with os.fdopen(fd, "w", encoding="utf-8") as cf:
                    cf.write("\n".join(lines) + "\n")
                os.chown(tmp_path, 0, 0)
                os.replace(tmp_path, cred_path)
                created_cred = cred_path
                cmd.extend(["--credentials", cred_path])

        res = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
        if res.returncode != 0:
            if created_cred and os.path.exists(created_cred):
                try:
                    os.unlink(created_cred)
                except OSError:
                    pass
            err = (res.stderr or res.stdout or "netmount add fehlgeschlagen").strip()
            reply({"ok": False, "error": err})
            return

        reply({"ok": True, "message": (res.stdout or res.stderr or "Share eingerichtet.").strip()})
        return

    if sub == "remove":
        target = (req.get("target") or "").strip()
        if not target:
            reply({"ok": False, "error": "Mountpoint fehlt."})
            return
        res = subprocess.run([NETMOUNT_BIN, "remove", target], capture_output=True, text=True, timeout=45)
        if res.returncode != 0:
            err = (res.stderr or res.stdout or "netmount remove fehlgeschlagen").strip()
            reply({"ok": False, "error": err})
            return
        # Clean up GUI-created credential file if netmount left it behind
        cred_path = make_cred_filename(target)
        if os.path.isfile(cred_path):
            try:
                os.unlink(cred_path)
            except OSError:
                pass
        reply({"ok": True, "message": (res.stdout or "Share entfernt.").strip()})
        return

    if sub == "mount":
        target = (req.get("target") or "").strip()
        if not target:
            reply({"ok": False, "error": "Mountpoint fehlt."})
            return
        res = subprocess.run(["mount", target], capture_output=True, text=True, timeout=40)
        if res.returncode != 0:
            # Trigger systemd automount by listing directory gently
            err = (res.stderr or res.stdout or "Einhängen fehlgeschlagen").strip()
            reply({"ok": False, "error": err})
            return
        reply({"ok": True, "message": f"{target} eingehängt."})
        return

    if sub == "unmount":
        target = (req.get("target") or "").strip()
        if not target:
            reply({"ok": False, "error": "Mountpoint fehlt."})
            return
        res = subprocess.run(["umount", target], capture_output=True, text=True, timeout=30)
        if res.returncode != 0:
            err = (res.stderr or res.stdout or "Aushängen fehlgeschlagen").strip()
            reply({"ok": False, "error": err})
            return
        reply({"ok": True, "message": f"{target} ausgehängt."})
        return

    reply({"ok": False, "error": f"Unbekannte Aktion: {sub}"})


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--privileged":
        raw = sys.stdin.readline()
        if not raw:
            reply({"ok": False, "error": "Keine Anfrage erhalten."})
            return
        try:
            req = json.loads(raw)
        except Exception as exc:
            reply({"ok": False, "error": f"Ungültiges JSON: {exc}"})
            return
        op_privileged(req)
        return

    raw = sys.stdin.readline()
    if not raw:
        reply({"ok": False, "error": "Keine Anfrage erhalten."})
        return
    try:
        req = json.loads(raw)
    except Exception as exc:
        reply({"ok": False, "error": f"Ungültiges JSON: {exc}"})
        return

    op = req.get("op", "")
    if op == "list":
        op_list()
    elif op == "env":
        op_env()
    else:
        reply({"ok": False, "error": f"Unbekannter Befehl: {op}"})


if __name__ == "__main__":
    main()
