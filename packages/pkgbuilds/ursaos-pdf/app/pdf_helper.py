#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Lightweight Poppler backend for UrsaOS PDF (pdfinfo, pdftoppm, pdftotext).
import hashlib
import json
import os
import subprocess
import sys

CACHE_ROOT = "/tmp/ursaos-pdf-cache"


def doc_cache_dir(path: str) -> str:
    st = os.stat(path)
    key = hashlib.sha256(f"{path}:{st.st_size}:{st.st_mtime_ns}".encode()).hexdigest()[:16]
    d = os.path.join(CACHE_ROOT, key)
    os.makedirs(d, exist_ok=True)
    return d


def pdf_info(path: str) -> dict:
    if not os.path.isfile(path):
        return {"ok": False, "error": "PDF nicht gefunden."}
    r = subprocess.run(["pdfinfo", path], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=15)
    if r.returncode != 0:
        return {"ok": False, "error": (r.stderr or "PDF konnte nicht gelesen werden.").strip()[:200]}
    meta = {"pages": 0, "title": "", "author": "", "pageSize": ""}
    for ln in r.stdout.splitlines():
        if ":" not in ln:
            continue
        k, v = ln.split(":", 1)
        k, v = k.strip().lower(), v.strip()
        if k == "pages":
            try:
                meta["pages"] = int(v)
            except Exception:
                pass
        elif k == "title":
            meta["title"] = v
        elif k == "author":
            meta["author"] = v
        elif k == "page size":
            meta["pageSize"] = v
    return {"ok": True, "path": path, "fileSize": os.path.getsize(path), **meta}


def render_page(path: str, page: int, dpi: int) -> dict:
    if not os.path.isfile(path):
        return {"ok": False, "error": "PDF nicht gefunden."}
    dpi = max(60, min(300, int(dpi or 150)))
    page = max(1, int(page or 1))
    d = doc_cache_dir(path)
    prefix = os.path.join(d, f"p{page}_{dpi}")
    out_png = prefix + ".png"
    if not os.path.isfile(out_png):
        cmd = [
            "pdftoppm", "-png", "-singlefile",
            "-f", str(page), "-l", str(page),
            "-r", str(dpi), path, prefix,
        ]
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=30)
        if r.returncode != 0 or not os.path.isfile(out_png):
            return {"ok": False, "error": (r.stderr or "Seite konnte nicht gerendert werden.").strip()[:200]}
    return {"ok": True, "page": page, "dpi": dpi, "image": out_png}


def search_text(path: str, query: str) -> dict:
    q = (query or "").strip().lower()
    if not q or not os.path.isfile(path):
        return {"ok": True, "matches": []}
    r = subprocess.run(["pdftotext", "-layout", path, "-"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=30)
    if r.returncode != 0:
        return {"ok": False, "error": "Textsuche fehlgeschlagen."}
    pages = r.stdout.split("\x0c")
    matches = []
    for idx, txt in enumerate(pages, start=1):
        low = txt.lower()
        pos = low.find(q)
        if pos != -1:
            start = max(0, pos - 24)
            end = min(len(txt), pos + len(q) + 32)
            snippet = " ".join(txt[start:end].split())
            matches.append({"page": idx, "snippet": snippet})
    return {"ok": True, "query": query, "matches": matches}


def main():
    try:
        req = json.loads(sys.stdin.readline() or "{}")
    except Exception:
        print(json.dumps({"ok": False, "error": "Ungültige Anfrage"}))
        return
    op = req.get("op", "")
    if op == "info":
        res = pdf_info(req.get("path", ""))
    elif op == "render":
        res = render_page(req.get("path", ""), req.get("page", 1), req.get("dpi", 150))
    elif op == "search":
        res = search_text(req.get("path", ""), req.get("query", ""))
    else:
        res = {"ok": False, "error": f"Unbekannte Operation: {op}"}
    print(json.dumps(res))


if __name__ == "__main__":
    main()
