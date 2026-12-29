#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Read-only OPNsense API helper for the optional UrsaOS Taiga OPNsense plugin.

Inspired by CyberZenSec/omarchy-opnsense (MIT).
Uses fixed GET endpoints aligned with OPNsense 26.x.
- HTTPS connections enforce explicit TLS certificate SHA-256 fingerprint pinning.
- Explicit http:// URLs are allowed when configured by the user (LAN-only, unencrypted).
Config: ~/.config/ursaos/plugins/opnsense/config.json (mode 0600).
Runtime rates: ~/.local/state/ursaos/plugins/opnsense/rates.json (mode 0600).
"""
from __future__ import annotations

import base64
import hashlib
import http.client
import json
import os
import re
import socket
import ssl
import sys
import time
import urllib.parse
from pathlib import Path

CONFIG_PATH = Path.home() / ".config" / "ursaos" / "plugins" / "opnsense" / "config.json"
RATES_PATH = Path.home() / ".local" / "state" / "ursaos" / "plugins" / "opnsense" / "rates.json"


def emit(obj: dict) -> None:
    print(json.dumps(obj, ensure_ascii=False), flush=True)


def normalize_fp(fp: str) -> str:
    return re.sub(r"[^0-9a-fA-F]", "", fp or "").upper()


def format_fp(fp_hex: str) -> str:
    h = normalize_fp(fp_hex)
    return ":".join(h[i : i + 2] for i in range(0, len(h), 2))


def parse_host(raw: str) -> tuple[str, str, int]:
    s = (raw or "").strip()
    if not s:
        raise ValueError("Host fehlt.")
    if "://" not in s:
        s = "https://" + s
    p = urllib.parse.urlparse(s)
    scheme = (p.scheme or "https").lower()
    if scheme not in ("http", "https"):
        raise ValueError(f"Nicht unterstütztes Protokoll: {scheme}")
    host = p.hostname or ""
    if not host:
        raise ValueError("Ungültiger Host.")
    default_port = 443 if scheme == "https" else 80
    port = int(p.port or default_port)
    return scheme, host, port


def format_url(scheme: str, host: str, port: int) -> str:
    default_port = 443 if scheme == "https" else 80
    return f"{scheme}://{host}" + (f":{port}" if port != default_port else "")


def load_config() -> dict | None:
    if not CONFIG_PATH.is_file():
        return None
    try:
        data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
        if isinstance(data, dict) and data.get("host") and data.get("key") and data.get("secret"):
            return data
    except Exception:
        return None
    return None


def write_secure_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    fd = os.open(str(tmp), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    os.replace(tmp, path)
    os.chmod(path, 0o600)


def probe_fingerprint(raw_host: str, timeout: int = 6) -> tuple[str, str, int, str]:
    scheme, host, port = parse_host(raw_host)
    if scheme == "http":
        return scheme, host, port, ""
    ctx = ssl.create_default_context()
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE
    with socket.create_connection((host, port), timeout=timeout) as sock:
        with ctx.wrap_socket(sock, server_hostname=host) as tls:
            der = tls.getpeercert(binary_form=True)
            if not der:
                raise RuntimeError("Kein TLS-Zertifikat erhalten.")
            fp = hashlib.sha256(der).hexdigest().upper()
            return scheme, host, port, format_fp(fp)


def api_get(cfg: dict, api_path: str, timeout: int = 4) -> object | None:
    scheme, host, port = parse_host(cfg["host"])
    if scheme == "https":
        expected_fp = normalize_fp(str(cfg.get("fingerprint") or ""))
        if not expected_fp:
            raise RuntimeError("TLS-Fingerprint ist nicht gepinnt.")
        ctx = ssl.create_default_context()
        ctx.check_hostname = False
        ctx.verify_mode = ssl.CERT_NONE
        conn: http.client.HTTPConnection = http.client.HTTPSConnection(host, port, timeout=timeout, context=ctx)
    else:
        conn = http.client.HTTPConnection(host, port, timeout=timeout)

    try:
        conn.connect()
        if scheme == "https":
            expected_fp = normalize_fp(str(cfg.get("fingerprint") or ""))
            der = conn.sock.getpeercert(binary_form=True) if conn.sock else None
            if not der:
                raise RuntimeError("Kein TLS-Zertifikat erhalten.")
            actual_fp = hashlib.sha256(der).hexdigest().upper()
            if actual_fp != expected_fp:
                raise RuntimeError("TLS-Fingerprint stimmt nicht überein.")

        auth = base64.b64encode(f"{cfg['key']}:{cfg['secret']}".encode("utf-8")).decode("ascii")
        conn.request(
            "GET",
            api_path,
            headers={
                "Authorization": f"Basic {auth}",
                "Accept": "application/json",
                "User-Agent": "UrsaOS-OPNsense/0.1",
            },
        )
        resp = conn.getresponse()
        body = resp.read().decode("utf-8", errors="replace")
        if resp.status in (401, 403):
            raise PermissionError(f"API HTTP {resp.status}")
        if resp.status >= 400:
            return None
        return json.loads(body)
    finally:
        try:
            conn.close()
        except Exception:
            pass


def as_list(obj: object, keys: tuple[str, ...]) -> list:
    if isinstance(obj, list):
        return obj
    if isinstance(obj, dict):
        for k in keys:
            v = obj.get(k)
            if isinstance(v, list):
                return v
    return []


def compute_wan_rates(rx_bytes: int, tx_bytes: int) -> tuple[float, float]:
    now = time.time()
    prev_rx = prev_tx = None
    prev_ts = 0.0
    if RATES_PATH.is_file():
        try:
            p = json.loads(RATES_PATH.read_text(encoding="utf-8"))
            prev_rx = float(p.get("rx", -1))
            prev_tx = float(p.get("tx", -1))
            prev_ts = float(p.get("ts", 0))
        except Exception:
            pass
    try:
        write_secure_json(RATES_PATH, {"rx": rx_bytes, "tx": tx_bytes, "ts": now})
    except Exception:
        pass
    if prev_rx is not None and prev_tx is not None and now > prev_ts > 0:
        dt = now - prev_ts
        if 0.2 <= dt <= 120:
            return max(0.0, (rx_bytes - prev_rx) / dt), max(0.0, (tx_bytes - prev_tx) / dt)
    return 0.0, 0.0


def fmt_rate(bps: float) -> str:
    if bps < 1024:
        return f"{int(round(bps))} B/s"
    if bps < 1048576:
        return f"{bps / 1024:.1f}".replace(".", ",") + " KB/s"
    return f"{bps / 1048576:.1f}".replace(".", ",") + " MB/s"


def clean_text(val: object, limit: int = 80) -> str:
    s = re.sub(r"[\x00-\x1f\x7f]+", " ", str(val or "")).strip()
    return s[:limit]


def parse_cpu_from_activity(obj: object) -> tuple[int | None, str | None]:
    if not isinstance(obj, dict):
        return None, None
    uptime = None
    cpu_pct = None
    headers = obj.get("headers")
    if isinstance(headers, list):
        for line in headers:
            s = str(line or "")
            if uptime is None:
                m = re.search(r"\bup\s+([0-9+:\s]+)", s, re.I)
                if m:
                    up_raw = m.group(1).strip().split()[0]
                    if up_raw:
                        uptime = clean_text(up_raw, 20)
            if cpu_pct is None:
                m = re.search(r"([0-9.]+)%\s*idle", s, re.I)
                if m:
                    try:
                        cpu_pct = max(0, min(100, int(round(100.0 - float(m.group(1))))))
                    except Exception:
                        pass
    return cpu_pct, uptime


def cmd_status() -> dict:
    cfg = load_config()
    if cfg is None:
        return {"ok": True, "configured": False, "reachable": False, "state": "unconfigured", "error": ""}

    scheme, host, port = parse_host(cfg["host"])
    out: dict = {
        "ok": True,
        "configured": True,
        "reachable": False,
        "state": "unreachable",
        "insecureHttp": scheme == "http",
        "host": format_url(scheme, host, port),
        "fingerprint": format_fp(str(cfg.get("fingerprint") or "")) if scheme == "https" else "",
        "hostname": "",
        "uptime": "—",
        "cpu": "—",
        "mem": "—",
        "firmware": "",
        "firmwareLatest": "",
        "updateAvailable": False,
        "wanIp": "—",
        "rxRate": "0 B/s",
        "txRate": "0 B/s",
        "ifacesUp": -1,
        "ifacesTotal": -1,
        "devices": "—",
        "rules": "—",
        "states": "—",
        "statesLimit": "",
        "gateways": [],
        "error": "",
    }

    last_err = ""

    def fetch(path: str) -> object | None:
        nonlocal last_err
        try:
            data = api_get(cfg, path)
            if data is not None:
                out["reachable"] = True
            return data
        except (PermissionError, RuntimeError):
            raise
        except Exception as exc:
            if not last_err:
                last_err = clean_text(str(exc), 120)
            return None

    try:
        # Gateways
        gw_data = fetch("/api/routes/gateway/status")
        for g in as_list(gw_data, ("items", "rows", "gateways")):
            if not isinstance(g, dict):
                continue
            status_tr = str(g.get("status_translated") or g.get("status") or "").strip().lower()
            healthy = status_tr in ("online", "none", "ok", "up", "")
            out["gateways"].append(
                {
                    "name": clean_text(g.get("name") or g.get("gateway") or "gw", 32),
                    "status": "up" if healthy else clean_text(g.get("status_translated") or g.get("status") or "down", 20),
                    "healthy": healthy,
                    "delay": clean_text(g.get("delay") or "—", 16),
                    "loss": clean_text(g.get("loss") or "—", 16),
                }
            )

        # Activity (CPU & uptime)
        act = fetch("/api/diagnostics/activity/getActivity")
        cpu_pct, up_str = parse_cpu_from_activity(act)
        if cpu_pct is not None:
            out["cpu"] = f"{cpu_pct}%"
        if up_str:
            out["uptime"] = up_str

        # System information (hostname)
        sys_info = fetch("/api/diagnostics/system/system_information")
        if isinstance(sys_info, dict) and sys_info.get("name"):
            out["hostname"] = clean_text(sys_info["name"], 48)

        # System resources (CPU fallback + memory)
        res = fetch("/api/diagnostics/system/system_resources")
        if isinstance(res, dict):
            mem = res.get("memory") or {}
            if isinstance(mem, dict) and mem.get("used") is not None and mem.get("total"):
                try:
                    out["mem"] = f"{int(round(float(mem['used']) * 100.0 / float(mem['total'])))}%"
                except Exception:
                    pass
            if out["cpu"] == "—" and isinstance(res.get("cpu"), dict):
                cobj = res["cpu"]
                if cobj.get("percent") is not None:
                    try:
                        out["cpu"] = f"{int(round(float(cobj['percent'])))}%"
                    except Exception:
                        pass
            if out["uptime"] == "—" and res.get("uptime"):
                out["uptime"] = clean_text(res["uptime"], 24)

        # Interfaces overview (up/total + WAN IP)
        if_info = fetch("/api/interfaces/overview/interfacesInfo")
        if_rows = as_list(if_info, ("rows", "items", "interfaces"))
        if if_rows:
            up = 0
            total = 0
            for it in if_rows:
                if not isinstance(it, dict):
                    continue
                ident = str(it.get("identifier") or it.get("device") or "")
                if ident.startswith(("lo", "enc", "pflog", "pfsync")):
                    continue
                total += 1
                if str(it.get("status") or "").lower() in ("up", "associated", "active"):
                    up += 1
                if ident.lower() == "wan" or str(it.get("description") or "").lower() == "wan":
                    addr4 = it.get("addr4") or ""
                    if isinstance(addr4, list) and addr4:
                        out["wanIp"] = clean_text(str(addr4[0]).split("/")[0], 40)
                    elif isinstance(addr4, str) and addr4:
                        out["wanIp"] = clean_text(addr4.split("/")[0], 40)
            out["ifacesUp"] = up
            out["ifacesTotal"] = total

        # WAN traffic counters
        if_stats = fetch("/api/diagnostics/interface/getInterfaceStatistics")
        if isinstance(if_stats, dict) and isinstance(if_stats.get("statistics"), dict):
            wan_rx = wan_tx = 0
            for key, st in if_stats["statistics"].items():
                if not isinstance(st, dict):
                    continue
                name = str(st.get("name") or key).lower()
                if "wan" in name or "vtnet0" in name:
                    wan_rx = max(wan_rx, int(st.get("received-bytes") or 0))
                    wan_tx = max(wan_tx, int(st.get("sent-bytes") or 0))
            if wan_rx > 0 or wan_tx > 0:
                rx_bps, tx_bps = compute_wan_rates(wan_rx, wan_tx)
                out["rxRate"] = fmt_rate(rx_bps)
                out["txRate"] = fmt_rate(tx_bps)

        # ARP devices
        arp = fetch("/api/diagnostics/interface/getArp")
        if isinstance(arp, list):
            out["devices"] = str(len(arp))

        # Firewall rules count
        rules = fetch("/api/firewall/filter/searchRule")
        if isinstance(rules, dict):
            if rules.get("total") is not None:
                out["rules"] = str(rules["total"])
            else:
                rrows = as_list(rules, ("rows", "items", "rules"))
                if rrows:
                    out["rules"] = str(len(rrows))

        # Firewall pf states & limit
        pf = fetch("/api/diagnostics/firewall/pf_states")
        if isinstance(pf, dict):
            cur = pf.get("current")
            lim = pf.get("limit")
            if cur is not None:
                out["states"] = str(cur)
            if lim is not None:
                out["statesLimit"] = str(lim)

        # Firmware
        fw = fetch("/api/core/firmware/status")
        if isinstance(fw, dict):
            prod = fw.get("product") or {}
            if isinstance(prod, dict):
                cur = str(prod.get("product_version") or "").strip()
                lat = str(prod.get("product_latest") or "").strip()
                out["firmware"] = clean_text(cur, 32)
                out["firmwareLatest"] = clean_text(lat, 32)
                out["updateAvailable"] = bool(cur and lat and cur != lat)

        if out["reachable"]:
            any_down = any(not g.get("healthy", True) for g in out["gateways"])
            out["state"] = "warning" if any_down else "ok"
        else:
            out["state"] = "unreachable"
            out["error"] = last_err or "Keine Antwort von OPNsense."
    except PermissionError as exc:
        out["state"] = "auth_error"
        out["error"] = f"Zugriff verweigert ({exc}). API-Rechte prüfen."
    except RuntimeError as exc:
        out["state"] = "error"
        out["error"] = str(exc)
    except Exception as exc:
        out["state"] = "unreachable"
        out["error"] = clean_text(str(exc), 120)

    return out


def cmd_log() -> dict:
    cfg = load_config()
    if cfg is None:
        return {"ok": True, "blocked": 0, "passed": 0, "entries": [], "error": ""}
    try:
        data = api_get(cfg, "/api/diagnostics/firewall/log?limit=50")
        rows = as_list(data, ("rows", "items", "log"))
        entries: list[dict] = []
        blocked = 0
        passed = 0
        for row in rows[:50]:
            if not isinstance(row, dict):
                continue
            act = str(row.get("action") or "").lower()
            is_block = act in ("block", "reject", "drop")
            if is_block:
                blocked += 1
            elif act in ("pass", "rdr", "nat"):
                passed += 1
            entries.append(
                {
                    "action": act[:5].lower() if act else "pass",
                    "blocked": is_block,
                    "src": clean_text(row.get("src") or "", 40),
                    "dst": clean_text(row.get("dst") or "", 40),
                    "dstport": clean_text(row.get("dstport") or "", 10),
                    "label": clean_text(row.get("label") or "", 42),
                }
            )
        return {"ok": True, "blocked": blocked, "passed": passed, "entries": entries[:10], "error": ""}
    except Exception as exc:
        return {"ok": False, "blocked": 0, "passed": 0, "entries": [], "error": clean_text(str(exc), 120)}


def cmd_probe(raw_host: str) -> dict:
    try:
        scheme, host, port, fp = probe_fingerprint(raw_host)
        return {"ok": True, "scheme": scheme, "host": host, "port": port, "fingerprint": fp, "error": ""}
    except Exception as exc:
        return {"ok": False, "error": clean_text(str(exc), 120)}


def cmd_configure(raw_host: str, fp: str, key: str, secret: str) -> dict:
    try:
        scheme, host, port = parse_host(raw_host)
        norm_fp = normalize_fp(fp)
        if scheme == "https" and not norm_fp:
            return {"ok": False, "error": "SHA-256 Fingerprint für HTTPS erforderlich."}
        if not key.strip() or not secret.strip():
            return {"ok": False, "error": "API-Key und Secret erforderlich."}
        payload: dict = {
            "host": format_url(scheme, host, port),
            "key": key.strip(),
            "secret": secret.strip(),
        }
        if scheme == "https":
            payload["fingerprint"] = format_fp(norm_fp)
        write_secure_json(CONFIG_PATH, payload)
        return {"ok": True, "error": ""}
    except Exception as exc:
        return {"ok": False, "error": clean_text(str(exc), 120)}


def cmd_clear() -> dict:
    try:
        for p in (CONFIG_PATH, RATES_PATH):
            if p.exists():
                p.unlink()
        return {"ok": True, "error": ""}
    except Exception as exc:
        return {"ok": False, "error": clean_text(str(exc), 120)}


def main() -> int:
    argv = sys.argv[1:]
    action = argv[0] if argv else "status"
    if action == "status":
        emit(cmd_status())
    elif action == "log":
        emit(cmd_log())
    elif action == "probe":
        if len(argv) < 2:
            emit({"ok": False, "error": "host required"})
            return 1
        emit(cmd_probe(argv[1]))
    elif action == "configure":
        if len(argv) < 5:
            emit({"ok": False, "error": "host, fingerprint, key, secret required"})
            return 1
        emit(cmd_configure(argv[1], argv[2], argv[3], argv[4]))
    elif action == "clear":
        emit(cmd_clear())
    else:
        emit({"ok": False, "error": f"unknown action {action}"})
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
