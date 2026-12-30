#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Safe archive backend for UrsaOS Archive (bsdtar + optional 7z/unrar fallback).
# Request is read as JSON from stdin so passwords never appear in argv/ps/logs.
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.parse


def normalize_path(p: str) -> str:
    s = (p or "").strip()
    if s.startswith("file://"):
        s = urllib.parse.unquote(urllib.parse.urlparse(s).path)
    return os.path.expanduser(s)


def strip_archive_ext(name: str) -> str:
    low = name.lower()
    for ext in (".tar.zst", ".tar.gz", ".tar.xz", ".tar.bz2", ".tar.lz4",
                ".tgz", ".txz", ".tbz2", ".zip", ".tar", ".7z", ".rar", ".iso"):
        if low.endswith(ext):
            return name[: -len(ext)] or "archiv"
    return os.path.splitext(name)[0] or "archiv"


def is_safe_member(p: str) -> bool:
    if not p or p.startswith("/") or p.startswith("\\"):
        return False
    norm = os.path.normpath(p).replace("\\", "/")
    if norm == ".." or norm.startswith("../") or "/../" in norm:
        return False
    return True


def is_pw_error(stderr: str) -> bool:
    s = (stderr or "").lower()
    return any(tok in s for tok in (
        "passphrase required",
        "incorrect passphrase",
        "wrong passphrase",
        "wrong password",
        "bad password",
        "password required",
        "enter password",
        "cannot open encrypted",
        "decryption failed",
        "need a passphrase",
    ))


def list_archive(path: str, password: str) -> dict:
    path = normalize_path(path)
    if not os.path.isfile(path):
        return {"ok": False, "error": "Archiv nicht gefunden."}
    low = path.lower()
    size = os.path.getsize(path)
    entries = []

    if low.endswith(".rar") and shutil.which("unrar") and password:
        cmd = ["unrar", "lb", f"-p{password}", path]
        try:
            r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=600)
        except subprocess.TimeoutExpired:
            return {"ok": False, "error": "Zeitüberschreitung beim Lesen des Archivs (>10 Min.)."}
        if r.returncode != 0:
            if is_pw_error(r.stderr + r.stdout):
                return {"ok": False, "needPassword": True, "error": "Passwort erforderlich oder falsch."}
            return {"ok": False, "error": (r.stderr or r.stdout).strip()[:200]}
        for ln in r.stdout.splitlines():
            p = ln.strip().replace("\\", "/").lstrip("./")
            if p and is_safe_member(p):
                entries.append({"path": p, "size": 0, "isDir": p.endswith("/")})
        return {"ok": True, "path": path, "archiveSize": size, "entries": entries, "backend": "unrar"}

    if low.endswith(".7z") and shutil.which("7z"):
        cmd = ["7z", "l", "-slt", f"-p{password}" if password else "-p", "-y", path]
        try:
            r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=600)
        except subprocess.TimeoutExpired:
            return {"ok": False, "error": "Zeitüberschreitung beim Lesen des Archivs (>10 Min.)."}
        if r.returncode != 0:
            if is_pw_error(r.stderr + r.stdout):
                return {"ok": False, "needPassword": True, "error": "Passwort erforderlich oder falsch."}
            return {"ok": False, "error": (r.stderr or r.stdout).strip()[:200]}
        cur = {}
        in_list = False
        for raw in r.stdout.splitlines():
            if raw.startswith("----------"):
                in_list = True
                continue
            if not in_list:
                continue
            if not raw.strip():
                if cur.get("Path") and is_safe_member(cur["Path"]):
                    entries.append({
                        "path": cur["Path"].replace("\\", "/").lstrip("./"),
                        "size": int(cur.get("Size") or 0),
                        "isDir": cur.get("Folder") == "+",
                    })
                cur = {}
                continue
            if " = " in raw:
                k, v = raw.split(" = ", 1)
                cur[k.strip()] = v.strip()
        if cur.get("Path") and is_safe_member(cur["Path"]):
            entries.append({
                "path": cur["Path"].replace("\\", "/").lstrip("./"),
                "size": int(cur.get("Size") or 0),
                "isDir": cur.get("Folder") == "+",
            })
        return {"ok": True, "path": path, "archiveSize": size, "entries": entries, "backend": "7z"}

    # Default: bsdtar (supports zip, tar, tar.zst, tar.gz, tar.xz, tar.bz2, rar, 7z, iso)
    cmd = ["bsdtar", "-tvf", path]
    if password:
        cmd.insert(2, "--passphrase")
        cmd.insert(3, password)
    try:
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=600, env={**os.environ, "LC_ALL": "C.UTF-8", "LANG": "C.UTF-8"})
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "Zeitüberschreitung beim Lesen des Archivs (>10 Min.)."}
    if r.returncode != 0:
        if is_pw_error(r.stderr):
            return {"ok": False, "needPassword": True, "error": "Passwort erforderlich oder falsch."}
        return {"ok": False, "error": (r.stderr or "").strip()[:220] or "Archiv konnte nicht gelesen werden."}

    # Parse `bsdtar -tvf` output: perms links owner group size month day time/year name
    line_re = re.compile(r"^([d\-lbcps])[rwxstST\-]{9}[+@.]?\s+\d+\s+\S+\s+\S+\s+(\d+)\s+\S+\s+\S+\s+\S+\s+(.*)$")
    for raw in r.stdout.splitlines():
        m = line_re.match(raw)
        if not m:
            continue
        ftype, sz_s, name = m.group(1), m.group(2), m.group(3).strip()
        if " -> " in name and ftype == "l":
            name = name.split(" -> ", 1)[0]
        name = name.lstrip("./").replace("\\", "/")
        if not name or not is_safe_member(name):
            continue
        is_dir = (ftype == "d") or name.endswith("/")
        clean = name.rstrip("/")
        if not clean:
            continue
        entries.append({"path": clean + ("/" if is_dir else ""), "size": int(sz_s), "isDir": is_dir})

    # Fallback: if verbose output was non-empty but regex didn't match, use plain listing
    if not entries and r.stdout.strip():
        cmd2 = ["bsdtar", "-tf", path]
        if password:
            cmd2.insert(2, "--passphrase")
            cmd2.insert(3, password)
        r2 = subprocess.run(cmd2, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=25, env={**os.environ, "LC_ALL": "C.UTF-8", "LANG": "C.UTF-8"})
        if r2.returncode == 0:
            for ln in r2.stdout.splitlines():
                p = ln.strip().lstrip("./").replace("\\", "/")
                if not p or not is_safe_member(p):
                    continue
                is_dir = p.endswith("/")
                clean = p.rstrip("/")
                if clean:
                    entries.append({"path": clean + ("/" if is_dir else ""), "size": 0, "isDir": is_dir})

    return {"ok": True, "path": path, "archiveSize": size, "entries": entries, "backend": "bsdtar"}


def extract_archive(path: str, dest: str, members: list, password: str) -> dict:
    if not os.path.isfile(path):
        return {"ok": False, "error": "Archiv nicht gefunden."}
    safe_members = [m for m in members if is_safe_member(m)]
    os.makedirs(dest, exist_ok=True)
    low = path.lower()

    if low.endswith(".rar") and shutil.which("unrar"):
        cmd = ["unrar", "x", "-o+", f"-p{password}" if password else "-p-", path]
        cmd.extend(safe_members)
        cmd.append(dest.rstrip("/") + "/")
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=None)
        if r.returncode != 0:
            if is_pw_error(r.stderr + r.stdout):
                return {"ok": False, "needPassword": True, "error": "Passwort erforderlich oder falsch."}
            return {"ok": False, "error": (r.stderr or r.stdout).strip()[:220]}
        return {"ok": True, "dest": dest}

    if low.endswith(".7z") and shutil.which("7z"):
        cmd = ["7z", "x", "-y", f"-o{dest}", f"-p{password}" if password else "-p", path]
        cmd.extend(safe_members)
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=None)
        if r.returncode != 0:
            if is_pw_error(r.stderr + r.stdout):
                return {"ok": False, "needPassword": True, "error": "Passwort erforderlich oder falsch."}
            return {"ok": False, "error": (r.stderr or r.stdout).strip()[:220]}
        return {"ok": True, "dest": dest}

    # Check member paths for traversal before extracting
    lst = list_archive(path, password)
    if not lst.get("ok"):
        return lst

    cmd = ["bsdtar", "-xf", path, "-C", dest]
    if password:
        cmd.extend(["--passphrase", password])
    if safe_members:
        cmd.extend(safe_members)
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=None, env={**os.environ, "LC_ALL": "C.UTF-8", "LANG": "C.UTF-8"})
    if r.returncode != 0:
        if is_pw_error(r.stderr):
            return {"ok": False, "needPassword": True, "error": "Passwort erforderlich oder falsch."}
        return {"ok": False, "error": (r.stderr or "").strip()[:220] or "Entpacken fehlgeschlagen."}
    return {"ok": True, "dest": dest}


def preview_member(path: str, member: str, password: str) -> dict:
    if not is_safe_member(member):
        return {"ok": False, "error": "Unsicherer Archivpfad blockiert."}
    td = tempfile.mkdtemp(prefix="ursaos-archive-")
    res = extract_archive(path, td, [member], password)
    if not res.get("ok"):
        return res
    out_file = os.path.join(td, member.rstrip("/"))
    if not os.path.isfile(out_file):
        return {"ok": False, "error": "Datei konnte nicht entpackt werden."}
    return {"ok": True, "file": out_file}


def create_archive(src: str, dest: str, fmt: str) -> dict:
    src = src.rstrip("/")
    if not os.path.exists(src):
        return {"ok": False, "error": "Quelle existiert nicht."}
    parent = os.path.dirname(src) or "."
    base = os.path.basename(src)
    os.makedirs(os.path.dirname(dest) or ".", exist_ok=True)
    if fmt == "zip":
        if not dest.lower().endswith(".zip"):
            dest += ".zip"
        cmd = ["bsdtar", "--format=zip", "-cf", dest, "-C", parent, base]
    else:
        if not dest.lower().endswith(".tar.zst"):
            dest += ".tar.zst"
        cmd = ["bsdtar", "--zstd", "-cf", dest, "-C", parent, base]
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=None, env={**os.environ, "LC_ALL": "C.UTF-8", "LANG": "C.UTF-8"})
    if r.returncode != 0:
        return {"ok": False, "error": (r.stderr or r.stdout).strip()[:220] or "Erstellen fehlgeschlagen."}
    return {"ok": True, "path": dest}


def main():
    try:
        req = json.loads(sys.stdin.readline() or "{}")
    except Exception:
        print(json.dumps({"ok": False, "error": "Ungültige Anfrage"}))
        return
    op = req.get("op", "")
    if op == "list":
        res = list_archive(req.get("path", ""), req.get("password", ""))
    elif op == "extract":
        src = req.get("path", "")
        dest = req.get("dest", "") or os.path.join(
            os.path.dirname(src), strip_archive_ext(os.path.basename(src))
        )
        res = extract_archive(src, dest, req.get("members", []), req.get("password", ""))
    elif op == "preview":
        res = preview_member(req.get("path", ""), req.get("member", ""), req.get("password", ""))
    elif op == "create":
        res = create_archive(req.get("src", ""), req.get("dest", ""), req.get("format", "tar.zst"))
    else:
        res = {"ok": False, "error": f"Unbekannte Operation: {op}"}
    print(json.dumps(res), flush=True)


if __name__ == "__main__":
    main()
