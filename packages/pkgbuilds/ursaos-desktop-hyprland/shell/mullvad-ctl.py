#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Thin Mullvad CLI adapter for the Taiga MullvadPopup. Prints one JSON object."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys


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


def parse_json_state(data: object) -> tuple[str, str, str]:
    state = "unknown"
    location = ""
    relay = ""
    if isinstance(data, dict):
        raw_state = data.get("state") or data.get("State")
        if isinstance(raw_state, str):
            state = raw_state.lower()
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
                    state = key.lower()
                    payload = data.get(key)
                    if isinstance(payload, dict):
                        data = {**data, **payload}
                    break
        details = data.get("details") if isinstance(data.get("details"), dict) else data
        loc = details.get("location") if isinstance(details, dict) else None
        if isinstance(loc, str):
            location = loc
        elif isinstance(loc, dict):
            city = str(loc.get("city") or loc.get("City") or "").strip()
            country = str(loc.get("country") or loc.get("Country") or "").strip()
            location = ", ".join([p for p in (city, country) if p])
        relay = str(
            (details.get("relay") if isinstance(details, dict) else "")
            or (details.get("hostname") if isinstance(details, dict) else "")
            or ""
        )
        endpoint = details.get("endpoint") if isinstance(details, dict) else None
        if isinstance(endpoint, dict) and not relay:
            relay = str(endpoint.get("hostname") or endpoint.get("relay") or "")
    return state, location, relay


def parse_text_location(text: str) -> tuple[str, str]:
    location = ""
    relay = ""
    for line in text.splitlines():
        s = line.strip()
        low = s.lower()
        if low.startswith("relay:"):
            rest = s.split(":", 1)[1].strip()
            relay = rest.split()[0] if rest else ""
            if " in " in rest:
                location = rest.split(" in ", 1)[1].strip()
        elif low.startswith("visible location:"):
            location = s.split(":", 1)[1].strip()
        elif "connected to " in low:
            m = re.search(r"connected to\s+(\S+)\s+in\s+(.+)$", s, re.I)
            if m:
                relay = m.group(1)
                location = m.group(2).strip()
    return location, relay


def parse_account(text: str) -> tuple[bool, str]:
    blob = text.strip()
    low = blob.lower()
    if not blob or "not logged in" in low or "no account" in low:
        return False, ""
    expires = ""
    for line in blob.splitlines():
        if re.search(r"expir", line, re.I):
            expires = line.split(":", 1)[-1].strip()
            break
    logged_in = bool(re.search(r"account", blob, re.I)) and "not logged" not in low
    return logged_in, expires


def cmd_status() -> dict:
    if not shutil.which("mullvad"):
        return {
            "available": False,
            "ok": True,
            "state": "missing",
            "location": "",
            "relay": "",
            "loggedIn": False,
            "expires": "",
            "version": "",
            "cliJson": False,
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
    state = "unknown"
    location = ""
    relay = ""
    code, out, err = run(["status", "-j"])
    if code == 0 and out.strip().startswith("{"):
        try:
            state, location, relay = parse_json_state(json.loads(out))
        except (json.JSONDecodeError, TypeError, ValueError):
            cli_json = False
    else:
        cli_json = False

    if state in ("unknown", "") or not location:
        code, out, err = run(["status", "-v"])
        if code != 0:
            code, out, err = run(["status"])
        text = out or err
        if state in ("unknown", ""):
            state = parse_state_from_text(text)
        tloc, trelay = parse_text_location(text)
        if not location:
            location = tloc
        if not relay:
            relay = trelay

    code, out, err = run(["account", "get"])
    logged_in, expires = parse_account(out or err)

    return {
        "available": True,
        "ok": True,
        "state": state,
        "location": location,
        "relay": relay,
        "loggedIn": logged_in,
        "expires": expires,
        "version": version,
        "cliJson": cli_json,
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
    country_re = re.compile(r"^(\S.+?)\s+\(([a-z]{2})\)")
    city_re = re.compile(
        r"^[\t ]+(\S.+?)\s+\(([a-z]{3})\)(?:\s*@\s*([0-9.]+)°([NS]),\s*([0-9.]+)°([EW]))?"
    )
    seen: set[tuple[str, str]] = set()
    for line in out.splitlines():
        if not line.strip():
            continue
        if line.startswith("\t\t") or line.startswith("        "):
            continue
        cm = country_re.match(line)
        if cm and not line.startswith("\t") and not line.startswith(" "):
            country = cm.group(1).strip()
            country_code = cm.group(2)
            continue
        sm = city_re.match(line)
        if sm and country_code:
            city = sm.group(1).strip()
            city_code = sm.group(2)
            key = (country_code, city_code)
            if key in seen:
                continue
            seen.add(key)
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
            }
            if lat is not None and lon is not None:
                entry["lat"] = lat
                entry["lon"] = lon
            cities.append(entry)
    return {"ok": True, "cities": cities, "error": ""}


def cmd_connect() -> dict:
    code, out, err = run(["connect"], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def cmd_disconnect() -> dict:
    code, out, err = run(["disconnect"], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def cmd_set_location(country: str, city: str) -> dict:
    args = ["relay", "set", "location", country]
    if city:
        args.append(city)
    code, out, err = run(args, timeout=12)
    if code != 0:
        return {"ok": False, "error": (err or out).strip()}
    ccode, cout, cerr = run(["connect"], timeout=20)
    return {"ok": ccode == 0, "error": (cerr or cout).strip() if ccode else ""}


def cmd_login(account: str) -> dict:
    code, out, err = run(["account", "login", account], timeout=20)
    if code != 0:
        code, out, err = run(["account", "set", account], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def cmd_logout() -> dict:
    code, out, err = run(["account", "logout"], timeout=20)
    return {"ok": code == 0, "error": (err or out).strip() if code else ""}


def main() -> int:
    argv = sys.argv[1:]
    action = argv[0] if argv else "status"
    if action == "status":
        emit(cmd_status())
    elif action == "relays":
        emit(cmd_relays())
    elif action == "connect":
        emit(cmd_connect())
    elif action == "disconnect":
        emit(cmd_disconnect())
    elif action == "set-location":
        country = argv[1] if len(argv) > 1 else ""
        city = argv[2] if len(argv) > 2 else ""
        if not country:
            emit({"ok": False, "error": "country required"})
            return 1
        emit(cmd_set_location(country, city))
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
