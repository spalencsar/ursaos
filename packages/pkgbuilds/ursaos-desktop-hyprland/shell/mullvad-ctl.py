#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Thin Mullvad CLI adapter for the Taiga MullvadPopup. Prints one JSON object."""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

STATE_FILE = Path.home() / ".local" / "state" / "ursaos" / "plugins" / "mullvad" / "state.json"


def load_prefs() -> dict:
    try:
        if STATE_FILE.is_file():
            data = json.loads(STATE_FILE.read_text(encoding="utf-8"))
            if isinstance(data, dict):
                return {
                    "favorites": data.get("favorites") if isinstance(data.get("favorites"), list) else [],
                    "recents": data.get("recents") if isinstance(data.get("recents"), list) else [],
                }
    except (OSError, json.JSONDecodeError, ValueError):
        pass
    return {"favorites": [], "recents": []}


def save_prefs(prefs: dict) -> None:
    try:
        STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
        STATE_FILE.write_text(json.dumps(prefs, ensure_ascii=False, indent=2), encoding="utf-8")
    except OSError:
        pass


def emit(obj: dict) -> None:
    print(json.dumps(obj, ensure_ascii=False), flush=True)


def run(args: list[str], timeout: int = 12) -> tuple[int, str, str]:
    try:
        proc = subprocess.run(
            ["mullvad", *args],
            capture_output=True,
            text=True,
            timeout=timeout,
        )
        return proc.returncode, proc.stdout or "", proc.stderr or ""
    except FileNotFoundError:
        return 127, "", "mullvad not found"
    except subprocess.TimeoutExpired:
        return 124, "", "timeout"
    except OSError as exc:
        return 1, "", str(exc)


def parse_state_from_text(text: str) -> str:
    first = (text.splitlines() or [""])[0].strip().lower()
    for key in (
        "disconnected",
        "disconnecting",
        "connecting",
        "connected",
        "error",
        "blocked",
    ):
        if first.startswith(key) or key in first:
            if key == "connected" and first.startswith("disconnected"):
                continue
            if key == "connected" and "disconnected" in first:
                continue
            return key
    blob = text.lower()
    for key in (
        "disconnected",
        "disconnecting",
        "connecting",
        "connected",
        "blocked",
        "error",
    ):
        if key in blob:
            if key == "connected" and "disconnected" in blob:
                continue
            return key
    return "unknown"


def parse_json_state(data: object) -> dict:
    info = {
        "state": "unknown",
        "location": "",
        "relay": "",
        "ipv4": "",
        "ipv6": "",
        "endpoint": "",
        "features": "",
    }
    if isinstance(data, dict):
        raw_state = data.get("state") or data.get("State")
        if isinstance(raw_state, str):
            info["state"] = raw_state.lower()
        else:
            for key in (
                "Disconnected",
                "Disconnecting",
                "Connecting",
                "Connected",
                "Error",
                "Blocked",
            ):
                if key in data:
                    info["state"] = key.lower()
                    payload = data.get(key)
                    if isinstance(payload, dict):
                        data = {**data, **payload}
                    break
        details = data.get("details") if isinstance(data.get("details"), dict) else data
        loc = details.get("location") if isinstance(details, dict) else None
        if isinstance(loc, str):
            info["location"] = loc
        elif isinstance(loc, dict):
            city = str(loc.get("city") or loc.get("City") or "").strip()
            country = str(loc.get("country") or loc.get("Country") or "").strip()
            info["location"] = ", ".join([p for p in (country, city) if p])
            info["ipv4"] = str(loc.get("ipv4") or loc.get("ip_v4") or "").strip()
            info["ipv6"] = str(loc.get("ipv6") or loc.get("ip_v6") or "").strip()
        if isinstance(details, dict):
            info["relay"] = str(details.get("relay") or details.get("hostname") or "").strip()
            endpoint = details.get("endpoint")
            if isinstance(endpoint, dict):
                if not info["relay"]:
                    info["relay"] = str(endpoint.get("hostname") or endpoint.get("relay") or "").strip()
                addr = str(endpoint.get("address") or endpoint.get("ip") or "").strip()
                proto = str(endpoint.get("protocol") or "").strip().upper()
                if addr:
                    info["endpoint"] = f"{addr} ({proto})" if proto else addr
            elif isinstance(endpoint, str):
                info["endpoint"] = endpoint.strip()
            feats = details.get("features") or details.get("feature_indicators")
            if isinstance(feats, list):
                info["features"] = ", ".join(str(x) for x in feats if x)
            elif isinstance(feats, str):
                info["features"] = feats.strip()
    return info


def parse_text_details(text: str) -> dict:
    info = {
        "location": "",
        "relay": "",
        "ipv4": "",
        "ipv6": "",
        "endpoint": "",
        "features": "",
    }
    for line in text.splitlines():
        s = line.strip()
        low = s.lower()
        if low.startswith("relay:"):
            rest = s.split(":", 1)[1].strip()
            info["relay"] = rest.split()[0] if rest else ""
            if " in " in rest:
                info["location"] = rest.split(" in ", 1)[1].strip()
        elif low.startswith("visible location:"):
            raw_loc = s.split(":", 1)[1].strip()
            m4 = re.search(r"\bIPv4:\s*([0-9.]+)", raw_loc, re.I)
            if m4:
                info["ipv4"] = m4.group(1).strip()
            m6 = re.search(r"\bIPv6:\s*([0-9a-fA-F:]+)", raw_loc, re.I)
            if m6:
                info["ipv6"] = m6.group(1).strip()
            clean_loc = re.sub(r"\.?\s*IPv[46]:.*$", "", raw_loc, flags=re.I).strip(" .,")
            info["location"] = clean_loc
        elif low.startswith("tunnel endpoint:") or low.startswith("endpoint:"):
            info["endpoint"] = s.split(":", 1)[1].strip()
        elif low.startswith("features:"):
            info["features"] = s.split(":", 1)[1].strip()
        elif "connected to " in low:
            m = re.search(r"connected to\s+(\S+)\s+in\s+(.+)$", s, re.I)
            if m:
                info["relay"] = m.group(1)
                info["location"] = m.group(2).strip()
        if not info["ipv4"]:
            m4 = re.search(r"\bIPv4:\s*([0-9.]+)", s, re.I)
            if m4:
                info["ipv4"] = m4.group(1).strip()
        if not info["ipv6"]:
            m6 = re.search(r"\bIPv6:\s*([0-9a-fA-F:]+)", s, re.I)
            if m6:
                info["ipv6"] = m6.group(1).strip()
    return info


def parse_account(text: str) -> tuple[bool, str, str]:
    blob = text.strip()
    low = blob.lower()
    if not blob or "not logged in" in low or "no account" in low:
        return False, "", ""
    expires = ""
    device_name = ""
    for line in blob.splitlines():
        if re.search(r"expir", line, re.I):
            expires = line.split(":", 1)[-1].strip()
        elif re.search(r"device name", line, re.I):
            device_name = line.split(":", 1)[-1].strip()
    logged_in = bool(re.search(r"account", blob, re.I)) and "not logged" not in low
    return logged_in, expires, device_name


def parse_dns_flags(text: str) -> dict:
    flags: dict = {
        "customDns": False,
        "customDnsServers": "",
        "blockAds": False,
        "blockTrackers": False,
        "blockMalware": False,
        "blockAdult": False,
        "blockGambling": False,
        "blockSocial": False,
    }
    servers: list[str] = []
    in_custom = False
    for line in text.splitlines():
        s = line.strip()
        low = s.lower()
        if low.startswith("custom dns:"):
            val = low.split(":", 1)[1].strip()
            flags["customDns"] = val.startswith("yes") or val.startswith("true")
            in_custom = flags["customDns"]
            if flags["customDns"] and "yes" in val:
                rest = s.split(":", 1)[1].strip()
                m = re.findall(r"[0-9a-fA-F.:]+", rest)
                servers.extend(x for x in m if "." in x or ":" in x)
        elif low.startswith("block ads:"):
            in_custom = False
            flags["blockAds"] = low.split(":", 1)[1].strip() in ("true", "on", "yes")
        elif low.startswith("block trackers:"):
            in_custom = False
            flags["blockTrackers"] = low.split(":", 1)[1].strip() in ("true", "on", "yes")
        elif low.startswith("block malware:"):
            in_custom = False
            flags["blockMalware"] = low.split(":", 1)[1].strip() in ("true", "on", "yes")
        elif low.startswith("block adult content:"):
            in_custom = False
            flags["blockAdult"] = low.split(":", 1)[1].strip() in ("true", "on", "yes")
        elif low.startswith("block gambling:"):
            in_custom = False
            flags["blockGambling"] = low.split(":", 1)[1].strip() in ("true", "on", "yes")
        elif low.startswith("block social media:"):
            in_custom = False
            flags["blockSocial"] = low.split(":", 1)[1].strip() in ("true", "on", "yes")
        elif in_custom and s:
            if "." in s or ":" in s:
                servers.append(s.split()[0])
    flags["customDnsServers"] = ", ".join(servers)
    return flags


def get_settings() -> dict:
    settings: dict = {
        "lanSharing": "unknown",
        "autoConnect": False,
        "lockdownMode": False,
        "quantumResistant": False,
        "daita": False,
        "tunnelIpv6": False,
        "publicKeyShort": "",
        "keyCreated": "",
        "multihop": False,
        "multihopEntry": "",
        "customDns": False,
        "customDnsServers": "",
        "blockAds": False,
        "blockTrackers": False,
        "blockMalware": False,
        "blockAdult": False,
        "blockGambling": False,
        "blockSocial": False,
        "splitCount": 0,
    }
    code, out, err = run(["lan", "get"])
    if code == 0:
        low = (out or err).strip().lower()
        if "allow" in low:
            settings["lanSharing"] = "allow"
        elif "block" in low:
            settings["lanSharing"] = "block"
    code, out, err = run(["auto-connect", "get"])
    if code == 0:
        low = (out or err).strip().lower()
        settings["autoConnect"] = low.endswith("on") or "autoconnect: on" in low
    code, out, err = run(["lockdown-mode", "get"])
    if code == 0:
        low = (out or err).strip().lower()
        settings["lockdownMode"] = low.endswith("on") or ": on" in low
    code, out, err = run(["tunnel", "get"])
    if code == 0:
        for line in (out or err).splitlines():
            s = line.strip()
            low = s.lower()
            if low.startswith("quantum resistance:"):
                settings["quantumResistant"] = low.split(":", 1)[1].strip() in ("on", "true", "yes")
            elif low.startswith("daita:"):
                settings["daita"] = low.split(":", 1)[1].strip() in ("on", "true", "yes")
            elif low.startswith("ipv6:"):
                settings["tunnelIpv6"] = low.split(":", 1)[1].strip() in ("on", "true", "yes")
            elif low.startswith("public key:"):
                pk = s.split(":", 1)[1].strip()
                settings["publicKeyShort"] = (pk[:12] + "…") if len(pk) > 14 else pk
            elif low.startswith("created "):
                settings["keyCreated"] = s[8:].strip()
    code, out, err = run(["relay", "get"])
    if code == 0:
        for line in (out or err).splitlines():
            s = line.strip()
            low = s.lower()
            if low.startswith("multihop state:"):
                settings["multihop"] = low.split(":", 1)[1].strip() in ("enabled", "on", "true")
            elif low.startswith("multihop entry:"):
                settings["multihopEntry"] = s.split(":", 1)[1].strip()
    code, out, err = run(["dns", "get"])
    if code == 0:
        settings.update(parse_dns_flags(out or err))
    code, out, err = run(["split-tunnel", "list"])
    if code == 0:
        pids = [ln.strip() for ln in (out or "").splitlines() if re.match(r"^\d+$", ln.strip())]
        settings["splitCount"] = len(pids)
    return settings


def cmd_status() -> dict:
    if not shutil.which("mullvad"):
        return {
            "available": False,
            "ok": True,
            "state": "missing",
            "location": "",
            "relay": "",
            "ipv4": "",
            "ipv6": "",
            "endpoint": "",
            "features": "",
            "loggedIn": False,
            "expires": "",
            "deviceName": "",
            "version": "",
            "cliJson": False,
            "lanSharing": "unknown",
            "autoConnect": False,
            "lockdownMode": False,
            "quantumResistant": False,
            "daita": False,
            "tunnelIpv6": False,
            "publicKeyShort": "",
            "keyCreated": "",
            "multihop": False,
            "multihopEntry": "",
            "customDns": False,
            "customDnsServers": "",
            "blockAds": False,
            "blockTrackers": False,
            "blockMalware": False,
            "blockAdult": False,
            "blockGambling": False,
            "blockSocial": False,
            "splitCount": 0,
            "error": "",
        }
    version = ""
    code, out, err = run(["version"])
    version = (out or err).strip().splitlines()[0] if (out or err).strip() else ""
    if not version:
        code, out, err = run(["--version"])
        version = (out or err).strip().splitlines()[0] if (out or err).strip() else ""
    if ":" in version:
        version = version.split(":", 1)[1].strip()

    cli_json = True
    info = {
        "state": "unknown",
        "location": "",
        "relay": "",
        "ipv4": "",
        "ipv6": "",
        "endpoint": "",
        "features": "",
    }
    code, out, err = run(["status", "-j"])
    if code == 0 and out.strip().startswith("{"):
        try:
            info = parse_json_state(json.loads(out))
        except (json.JSONDecodeError, TypeError, ValueError):
            cli_json = False
    else:
        cli_json = False

    if info["state"] in ("unknown", "") or not info["location"] or not info["ipv4"]:
        code, out, err = run(["status", "-v"])
        if code != 0:
            code, out, err = run(["status"])
        text = out or err
        if info["state"] in ("unknown", ""):
            info["state"] = parse_state_from_text(text)
        tinfo = parse_text_details(text)
        for key in ("location", "relay", "ipv4", "ipv6", "endpoint", "features"):
            if not info[key] and tinfo[key]:
                info[key] = tinfo[key]

    code, out, err = run(["account", "get"])
    logged_in, expires, device_name = parse_account(out or err)
    settings = get_settings()

    return {
        "available": True,
        "ok": True,
        "state": info["state"],
        "location": info["location"],
        "relay": info["relay"],
        "ipv4": info["ipv4"],
        "ipv6": info["ipv6"],
        "endpoint": info["endpoint"],
        "features": info["features"],
        "loggedIn": logged_in,
        "expires": expires,
        "deviceName": device_name,
        "version": version,
        "cliJson": cli_json,
        **settings,
        "error": "",
    }


def cmd_relays() -> dict:
    if not shutil.which("mullvad"):
        return {"ok": False, "cities": [], "error": "mullvad not found"}
    code, out, err = run(["relay", "list"], timeout=20)
    if code != 0:
        return {"ok": False, "cities": [], "error": (err or out or "relay list failed").strip()}
    cities: list[dict] = []
    country = ""
    country_code = ""
    current_city: dict | None = None
    country_re = re.compile(r"^(\S.+?)\s+\(([a-z]{2})\)")
    city_re = re.compile(
        r"^[\t ]+(\S.+?)\s+\(([a-z]{3})\)(?:\s*@\s*(-?[0-9.]+)°([NS]),\s*(-?[0-9.]+)°([EW]))?"
    )
    relay_re = re.compile(r"^\s*([a-z]{2}-[a-z]{3}-[a-z]+-\d+)\b")
    seen: dict[tuple[str, str], dict] = {}
    for line in out.splitlines():
        if not line.strip():
            continue
        if line.startswith("\t\t") or line.startswith("        "):
            rm = relay_re.match(line)
            if rm and current_city is not None:
                host = rm.group(1)
                if host not in current_city["relays"]:
                    current_city["relays"].append(host)
            continue
        cm = country_re.match(line)
        if cm and not line.startswith("\t") and not line.startswith(" "):
            country = cm.group(1).strip()
            country_code = cm.group(2)
            current_city = None
            continue
        sm = city_re.match(line)
        if sm and country_code:
            city = sm.group(1).strip()
            city_code = sm.group(2)
            key = (country_code, city_code)
            if key in seen:
                current_city = seen[key]
                continue
            lat = None
            lon = None
            if sm.group(3) and sm.group(4) and sm.group(5) and sm.group(6):
                lat = float(sm.group(3)) * (-1.0 if sm.group(4) == "S" else 1.0)
                lon = float(sm.group(5)) * (-1.0 if sm.group(6) == "W" else 1.0)
            entry: dict = {
                "country": country,
                "countryCode": country_code,
                "city": city,
                "cityCode": city_code,
                "label": f"{city}, {country}",
                "relays": [],
            }
            if lat is not None and lon is not None:
                entry["lat"] = lat
                entry["lon"] = lon
            seen[key] = entry
            current_city = entry
            cities.append(entry)
    return {"ok": True, "cities": cities, "error": ""}


def cmd_connect() -> dict:
    code, out, err = run(["connect"], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def cmd_disconnect() -> dict:
    code, out, err = run(["disconnect"], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def cmd_set_location(country: str, city: str, hostname: str = "") -> dict:
    args = ["relay", "set", "location", country]
    if city:
        args.append(city)
    if hostname:
        args.append(hostname)
    code, out, err = run(args, timeout=12)
    if code != 0:
        return {"ok": False, "error": (err or out).strip()}
    # Record recent city
    prefs = load_prefs()
    rec_key = f"{country}:{city}" if city else country
    recents = [r for r in prefs["recents"] if r != rec_key]
    recents.insert(0, rec_key)
    prefs["recents"] = recents[:6]
    save_prefs(prefs)
    ccode, cout, cerr = run(["connect"], timeout=20)
    return {"ok": ccode == 0, "error": (cerr or cout).strip() if ccode else ""}


def cmd_toggle_favorite(country: str, city: str) -> dict:
    prefs = load_prefs()
    key = f"{country}:{city}"
    favs = list(prefs["favorites"])
    if key in favs:
        favs.remove(key)
    else:
        favs.insert(0, key)
    prefs["favorites"] = favs
    save_prefs(prefs)
    return {"ok": True, **prefs, "error": ""}


def cmd_prefs() -> dict:
    return {"ok": True, **load_prefs(), "error": ""}


def cmd_login(account: str) -> dict:
    code, out, err = run(["account", "login", account], timeout=20)
    if code != 0:
        code, out, err = run(["account", "set", account], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def cmd_logout() -> dict:
    code, out, err = run(["account", "logout"], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def cmd_set_setting(key: str, val: str) -> dict:
    if not shutil.which("mullvad"):
        return {"ok": False, "error": "mullvad not found"}
    k = key.strip().lower()
    v = val.strip().lower()
    if k == "lan":
        if v not in ("allow", "block"):
            return {"ok": False, "error": "invalid lan value"}
        code, out, err = run(["lan", "set", v])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "auto-connect":
        if v not in ("on", "off"):
            return {"ok": False, "error": "invalid auto-connect value"}
        code, out, err = run(["auto-connect", "set", v])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "lockdown":
        if v not in ("on", "off"):
            return {"ok": False, "error": "invalid lockdown value"}
        code, out, err = run(["lockdown-mode", "set", v])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "quantum":
        if v not in ("on", "off"):
            return {"ok": False, "error": "invalid quantum value"}
        code, out, err = run(["tunnel", "set", "quantum-resistant", v])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "daita":
        if v not in ("on", "off"):
            return {"ok": False, "error": "invalid daita value"}
        code, out, err = run(["tunnel", "set", "daita", v])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "tunnel-ipv6":
        if v not in ("on", "off"):
            return {"ok": False, "error": "invalid ipv6 value"}
        code, out, err = run(["tunnel", "set", "ipv6", v])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "multihop":
        if v not in ("on", "off"):
            return {"ok": False, "error": "invalid multihop value"}
        code, out, err = run(["relay", "set", "multihop", v])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "rotate-key":
        code, out, err = run(["tunnel", "set", "rotate-key"], timeout=20)
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "split-clear":
        code, out, err = run(["split-tunnel", "clear"])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    if k == "custom-dns":
        raw = val.strip()
        if not raw or raw.lower() in ("off", "default", "none"):
            code, out, err = run(["dns", "set", "default"])
            return {"ok": code == 0, "error": (err or out).strip() if code else ""}
        servers = [x.strip() for x in re.split(r"[,\s]+", raw) if x.strip()]
        if not servers:
            return {"ok": False, "error": "no dns servers provided"}
        code, out, err = run(["dns", "set", "custom", *servers])
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    dns_map = {
        "dns-ads": "blockAds",
        "dns-trackers": "blockTrackers",
        "dns-malware": "blockMalware",
        "dns-adult": "blockAdult",
        "dns-gambling": "blockGambling",
        "dns-social": "blockSocial",
    }
    if k in dns_map:
        if v not in ("on", "off"):
            return {"ok": False, "error": "invalid dns value"}
        code, out, err = run(["dns", "get"])
        flags = parse_dns_flags(out or err) if code == 0 else {
            "blockAds": False,
            "blockTrackers": False,
            "blockMalware": False,
            "blockAdult": False,
            "blockGambling": False,
            "blockSocial": False,
        }
        flags[dns_map[k]] = (v == "on")
        args = ["dns", "set", "default"]
        if flags["blockAds"]:
            args.append("--block-ads")
        if flags["blockTrackers"]:
            args.append("--block-trackers")
        if flags["blockMalware"]:
            args.append("--block-malware")
        if flags["blockAdult"]:
            args.append("--block-adult-content")
        if flags["blockGambling"]:
            args.append("--block-gambling")
        if flags["blockSocial"]:
            args.append("--block-social-media")
        code, out, err = run(args)
        return {"ok": code == 0, "error": (err or out).strip() if code else ""}
    return {"ok": False, "error": f"unknown setting {key}"}


def main() -> int:
    argv = sys.argv[1:]
    action = argv[0] if argv else "status"
    if action == "status":
        emit(cmd_status())
    elif action == "relays":
        emit(cmd_relays())
    elif action == "prefs":
        emit(cmd_prefs())
    elif action == "toggle-favorite":
        country = argv[1] if len(argv) > 1 else ""
        city = argv[2] if len(argv) > 2 else ""
        if not country or not city:
            emit({"ok": False, "error": "country and city required"})
            return 1
        emit(cmd_toggle_favorite(country, city))
    elif action == "connect":
        emit(cmd_connect())
    elif action == "disconnect":
        emit(cmd_disconnect())
    elif action == "set-location":
        country = argv[1] if len(argv) > 1 else ""
        city = argv[2] if len(argv) > 2 else ""
        hostname = argv[3] if len(argv) > 3 else ""
        if not country:
            emit({"ok": False, "error": "country required"})
            return 1
        emit(cmd_set_location(country, city, hostname))
    elif action == "set-setting":
        key = argv[1] if len(argv) > 1 else ""
        val = argv[2] if len(argv) > 2 else ""
        if not key:
            emit({"ok": False, "error": "key required"})
            return 1
        emit(cmd_set_setting(key, val))
    elif action == "login":
        account = argv[1] if len(argv) > 1 else ""
        if not account:
            emit({"ok": False, "error": "account required"})
            return 1
        emit(cmd_login(account))
    elif action == "logout":
        emit(cmd_logout())
    else:
        emit({"ok": False, "error": f"unknown action {action}"})
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
