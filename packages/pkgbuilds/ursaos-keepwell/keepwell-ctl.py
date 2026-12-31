#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Read-only Security, Privacy & System Care checks for UrsaOS Keepwell.

Outputs one JSON object. Never modifies the system — every action command
is returned as a transparent suggestion for the user to confirm and run.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path


def run(cmd: list[str], timeout: int = 4) -> tuple[int, str, str]:
    try:
        r = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
            env={**os.environ, "LC_ALL": "C"},
        )
        return r.returncode, (r.stdout or "").strip(), (r.stderr or "").strip()
    except FileNotFoundError:
        return 127, "", "not found"
    except subprocess.TimeoutExpired:
        return 124, "", "timeout"
    except OSError as exc:
        return 1, "", str(exc)


def dir_size_mb(path: Path) -> float:
    if not path.is_dir():
        return 0.0
    total = 0
    try:
        for entry in path.iterdir():
            try:
                if entry.is_file() and not entry.is_symlink():
                    total += entry.stat().st_size
            except OSError:
                pass
    except OSError:
        pass
    return total / (1024 * 1024)


def check_firewall() -> dict:
    if shutil.which("ufw"):
        code, out, _ = run(["systemctl", "is-active", "ufw.service"])
        if code == 0 and out == "active":
            return {
                "id": "firewall",
                "section": "security",
                "title": "Firewall (UFW)",
                "state": "ok",
                "summary": "Aktiv",
                "detail": "Der UFW-Dienst läuft und schützt eingehende Verbindungen.",
                "cmd": "sudo ufw status verbose",
                "cmdLabel": "Status anzeigen",
            }
        return {
            "id": "firewall",
            "section": "security",
            "title": "Firewall (UFW)",
            "state": "review",
            "summary": "Inaktiv",
            "detail": "UFW ist installiert, aber derzeit nicht aktiviert.",
            "cmd": "sudo systemctl enable --now ufw && sudo ufw enable",
            "cmdLabel": "UFW aktivieren",
        }
    code, out, _ = run(["systemctl", "is-active", "nftables.service"])
    if code == 0 and out == "active":
        return {
            "id": "firewall",
            "section": "security",
            "title": "Firewall (nftables)",
            "state": "ok",
            "summary": "Aktiv",
            "detail": "nftables ist aktiv und filtert Netzwerkverkehr.",
            "cmd": "sudo nft list ruleset",
            "cmdLabel": "Regeln anzeigen",
        }
    return {
        "id": "firewall",
        "section": "security",
        "title": "Firewall",
        "state": "info",
        "summary": "Nicht installiert",
        "detail": "Weder UFW noch ein aktives nftables-Profil erkannt. Im Heimnetz hinter einem Router oft okay, unterwegs ist UFW sinnvoll.",
        "cmd": "sudo pacman -S ufw && sudo systemctl enable --now ufw && sudo ufw enable",
        "cmdLabel": "UFW installieren",
    }


def check_failed_units() -> dict:
    _, sys_out, _ = run(["systemctl", "--failed", "--no-legend", "--plain"])
    _, usr_out, _ = run(["systemctl", "--user", "--failed", "--no-legend", "--plain"])
    failed = [ln.split()[0] for ln in (sys_out + "\n" + usr_out).splitlines() if ln.strip()]
    if not failed:
        return {
            "id": "failed-units",
            "section": "security",
            "title": "Systemd-Dienste",
            "state": "ok",
            "summary": "Alles läuft",
            "detail": "Keine fehlgeschlagenen System- oder Benutzerdienste.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "failed-units",
        "section": "security",
        "title": "Systemd-Dienste",
        "state": "action" if len(failed) >= 2 else "review",
        "summary": f"{len(failed)} fehlgeschlagen",
        "detail": "Fehlgeschlagen: " + ", ".join(failed[:5]),
        "cmd": "systemctl --failed; systemctl --user --failed",
        "cmdLabel": "Dienste prüfen",
    }


def check_updates() -> dict:
    if shutil.which("checkupdates"):
        code, out, _ = run(["checkupdates"], timeout=10)
        lines = [ln for ln in out.splitlines() if ln.strip()] if code in (0, 2) else []
    else:
        _, out, _ = run(["pacman", "-Qu"])
        lines = [ln for ln in out.splitlines() if ln.strip()]
    n = len(lines)
    if n == 0:
        return {
            "id": "updates",
            "section": "security",
            "title": "System-Updates",
            "state": "ok",
            "summary": "Aktuell",
            "detail": "Keine ausstehenden Paket-Updates gefunden.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "updates",
        "section": "security",
        "title": "System-Updates",
        "state": "review" if n < 15 else "action",
        "summary": f"{n} verfügbar",
        "detail": f"Es stehen {n} Paket-Updates bereit (inkl. potenzieller Sicherheitsfixes).",
        "cmd": "sudo pacman -Syu",
        "cmdLabel": "Updates installieren",
    }


def check_ssh() -> dict:
    code, out, _ = run(["systemctl", "is-active", "sshd.service"])
    if code == 0 and out == "active":
        return {
            "id": "ssh",
            "section": "security",
            "title": "SSH-Server (sshd)",
            "state": "review",
            "summary": "Aktiv",
            "detail": "SSH nimmt eingehende Verbindungen an. Nur aktiv lassen, wenn du Fernzugriff brauchst.",
            "cmd": "sudo systemctl disable --now sshd",
            "cmdLabel": "SSH deaktivieren",
        }
    return {
        "id": "ssh",
        "section": "security",
        "title": "SSH-Server (sshd)",
        "state": "ok",
        "summary": "Aus",
        "detail": "Kein offener SSH-Server aktiv.",
        "cmd": "",
        "cmdLabel": "",
    }


def check_open_ports() -> dict:
    code, out, _ = run(["ss", "-tuln"])
    if code != 0:
        return {
            "id": "open-ports",
            "section": "security",
            "title": "Offene Ports",
            "state": "info",
            "summary": "Unbekannt",
            "detail": "ss konnte nicht ausgeführt werden.",
            "cmd": "",
            "cmdLabel": "",
        }
    public_ports = []
    for ln in out.splitlines()[1:]:
        parts = ln.split()
        if len(parts) < 5:
            continue
        local = parts[4]
        if local.startswith(("127.", "[::1]", "127.0.0.53")):
            continue
        if "*" in local or "0.0.0.0:" in local or "[::]:" in local:
            port = local.rsplit(":", 1)[-1]
            if port not in public_ports:
                public_ports.append(port)
    if not public_ports:
        return {
            "id": "open-ports",
            "section": "security",
            "title": "Offene Ports",
            "state": "ok",
            "summary": "Nur lokal",
            "detail": "Keine nach außen lauschenden Ports erkannt.",
            "cmd": "ss -tuln",
            "cmdLabel": "Ports anzeigen",
        }
    return {
        "id": "open-ports",
        "section": "security",
        "title": "Offene Ports",
        "state": "info",
        "summary": f"{len(public_ports)} extern",
        "detail": "Lauschende Ports: " + ", ".join(public_ports[:10]),
        "cmd": "ss -tulnp",
        "cmdLabel": "Details anzeigen",
    }


def check_luks() -> dict:
    _, out, _ = run(["lsblk", "-no", "TYPE,MOUNTPOINT"])
    is_crypt = False
    root_crypt = False
    for ln in out.splitlines():
        parts = ln.split()
        if parts and parts[0] == "crypt":
            is_crypt = True
            if len(parts) > 1 and parts[1] == "/":
                root_crypt = True
    if is_crypt or root_crypt:
        return {
            "id": "luks",
            "section": "security",
            "title": "Festplattenverschlüsselung",
            "state": "ok",
            "summary": "LUKS aktiv",
            "detail": "Ein verschlüsseltes Laufwerk (LUKS2/dm-crypt) ist eingebunden.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "luks",
        "section": "security",
        "title": "Festplattenverschlüsselung",
        "state": "info",
        "summary": "Unverschlüsselt",
        "detail": "Kein LUKS/dm-crypt-Laufwerk aktiv erkannt.",
        "cmd": "",
        "cmdLabel": "",
    }


def check_audit() -> dict:
    if not shutil.which("arch-audit"):
        return {
            "id": "audit",
            "section": "security",
            "title": "arch-audit",
            "state": "info",
            "summary": "Nicht installiert",
            "detail": "Optionales Tool zur Prüfung bekannter Sicherheitslücken in installierten Arch-Paketen.",
            "cmd": "sudo pacman -S arch-audit && arch-audit -u",
            "cmdLabel": "Installieren & prüfen",
        }
    code, out, _ = run(["arch-audit", "-q", "-u"], timeout=10)
    lines = [ln for ln in out.splitlines() if ln.strip()] if code == 0 else []
    if not lines:
        return {
            "id": "audit",
            "section": "security",
            "title": "arch-audit",
            "state": "ok",
            "summary": "Keine Treffer",
            "detail": "Keine offenen, bereits gefixten Sicherheitslücken erkannt.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "audit",
        "section": "security",
        "title": "arch-audit",
        "state": "review",
        "summary": f"{len(lines)} Hinweise",
        "detail": "Betroffene Pakete: " + ", ".join(lines[:6]),
        "cmd": "arch-audit -u",
        "cmdLabel": "Bericht anzeigen",
    }


def check_vpn() -> dict:
    if not shutil.which("mullvad"):
        return {
            "id": "vpn",
            "section": "privacy",
            "title": "VPN (Mullvad)",
            "state": "info",
            "summary": "Nicht installiert",
            "detail": "Kein Mullvad CLI erkannt. Du kannst VPN bei Bedarf jederzeit nachinstallieren.",
            "cmd": "",
            "cmdLabel": "",
        }
    _, out, _ = run(["mullvad", "status"])
    low = out.lower()
    if "connected" in low and "disconnected" not in low:
        return {
            "id": "vpn",
            "section": "privacy",
            "title": "VPN (Mullvad)",
            "state": "ok",
            "summary": "Verbunden",
            "detail": "Dein Datenverkehr wird über Mullvad VPN verschlüsselt.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "vpn",
        "section": "privacy",
        "title": "VPN (Mullvad)",
        "state": "info",
        "summary": "Getrennt",
        "detail": "Mullvad ist installiert, aber aktuell nicht verbunden.",
        "cmd": "mullvad connect",
        "cmdLabel": "Verbinden",
    }


def check_dns() -> dict:
    servers: list[str] = []
    rc = Path("/etc/resolv.conf")
    if rc.is_file():
        try:
            for ln in rc.read_text(encoding="utf-8", errors="ignore").splitlines():
                ln = ln.strip()
                if ln.startswith("nameserver "):
                    servers.append(ln.split()[1])
        except OSError:
            pass
    if not servers:
        return {
            "id": "dns",
            "section": "privacy",
            "title": "DNS-Resolver",
            "state": "info",
            "summary": "Unbekannt",
            "detail": "Keine Nameserver in /etc/resolv.conf gefunden.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "dns",
        "section": "privacy",
        "title": "DNS-Resolver",
        "state": "ok",
        "summary": servers[0],
        "detail": "Aktive DNS-Server: " + ", ".join(servers[:4]),
        "cmd": "cat /etc/resolv.conf",
        "cmdLabel": "Anzeigen",
    }


def check_keyring() -> dict:
    code, _, _ = run(["pgrep", "-f", "gnome-keyring-daemon"])
    if code == 0:
        return {
            "id": "keyring",
            "section": "privacy",
            "title": "Schlüsselbund (Keyring)",
            "state": "ok",
            "summary": "Aktiv",
            "detail": "gnome-keyring läuft für sichere Browser- & App-Passwörter.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "keyring",
        "section": "privacy",
        "title": "Schlüsselbund (Keyring)",
        "state": "review",
        "summary": "Nicht aktiv",
        "detail": "gnome-keyring-daemon läuft aktuell nicht — Browser könnten Logins vergessen.",
        "cmd": "systemctl --user enable --now gnome-keyring-daemon.socket",
        "cmdLabel": "Dienst aktivieren",
    }


def check_snapper() -> dict:
    if not shutil.which("snapper"):
        return {
            "id": "snapper",
            "section": "care",
            "title": "Snapshots (Snapper)",
            "state": "review",
            "summary": "Fehlt",
            "detail": "Snapper wurde nicht gefunden.",
            "cmd": "",
            "cmdLabel": "",
        }
    if Path("/etc/snapper/configs/root").is_file():
        return {
            "id": "snapper",
            "section": "care",
            "title": "Snapshots (Snapper)",
            "state": "ok",
            "summary": "Konfiguriert",
            "detail": "Snapper-Konfiguration für root ist aktiv (automatisch vor/nach pacman).",
            "cmd": "sudo snapper list",
            "cmdLabel": "Snapshots anzeigen",
        }
    return {
        "id": "snapper",
        "section": "care",
        "title": "Snapshots (Snapper)",
        "state": "review",
        "summary": "Nicht eingerichtet",
        "detail": "Keine Snapper-Konfiguration unter /etc/snapper/configs/root gefunden.",
        "cmd": "sudo snapper list-configs",
        "cmdLabel": "Prüfen",
    }


def check_orphans() -> dict:
    code, out, _ = run(["pacman", "-Qtdq"])
    orphans = [ln.strip() for ln in out.splitlines() if ln.strip()] if code == 0 else []
    if not orphans:
        return {
            "id": "orphans",
            "section": "care",
            "title": "Verwaiste Pakete",
            "state": "ok",
            "summary": "Keine",
            "detail": "Keine ungenutzten Abhängigkeiten im System.",
            "cmd": "",
            "cmdLabel": "",
        }
    return {
        "id": "orphans",
        "section": "care",
        "title": "Verwaiste Pakete",
        "state": "info",
        "summary": f"{len(orphans)} Pakete",
        "detail": "Ungenutzte Pakete: " + ", ".join(orphans[:6]),
        "cmd": "sudo pacman -Rns $(pacman -Qtdq)",
        "cmdLabel": "Aufräumen",
    }


def check_pacman_cache() -> dict:
    mb = dir_size_mb(Path("/var/cache/pacman/pkg"))
    gb = mb / 1024
    label = f"{gb:.1f} GB" if gb >= 1.0 else f"{int(round(mb))} MB"
    state = "review" if gb >= 5.0 else "ok"
    return {
        "id": "cache",
        "section": "care",
        "title": "Pacman-Cache",
        "state": state,
        "summary": label,
        "detail": "Alte Paketversionen im Cache lassen sich mit paccache sicher auf die letzten 2 reduzieren.",
        "cmd": "sudo paccache -rk2",
        "cmdLabel": "Cache bereinigen" if state != "ok" else "Alte entfernen",
    }


def check_journal() -> dict:
    _, out, _ = run(["journalctl", "--disk-usage"])
    m = re.search(r"([0-9.,]+)\s*([KMGTP])", out)
    summary = f"{m.group(1)} {m.group(2)}B" if m else "OK"
    big = False
    if m and m.group(2) == "G":
        try:
            big = float(m.group(1).replace(",", ".")) >= 1.0
        except ValueError:
            pass
    return {
        "id": "journal",
        "section": "care",
        "title": "System-Journal",
        "state": "review" if big else "ok",
        "summary": summary,
        "detail": out or "Journal-Größe konnte nicht gelesen werden.",
        "cmd": "sudo journalctl --vacuum-size=500M",
        "cmdLabel": "Auf 500 MB begrenzen",
    }


def check_disk() -> dict:
    code, out, _ = run(["df", "-h", "/"])
    free = "—"
    pct = 0
    if code == 0:
        lines = out.splitlines()
        if len(lines) >= 2:
            parts = lines[1].split()
            if len(parts) >= 5:
                free = parts[3]
                try:
                    pct = int(parts[4].replace("%", ""))
                except ValueError:
                    pass
    state = "action" if pct >= 92 else ("review" if pct >= 82 else "ok")
    return {
        "id": "disk",
        "section": "care",
        "title": "Speicherplatz (/)",
        "state": state,
        "summary": f"{free} frei",
        "detail": f"Belegt: {pct}% des Root-Dateisystems.",
        "cmd": "df -h",
        "cmdLabel": "Details anzeigen",
    }


def run_all(quick: bool = False) -> dict:
    checks = [
        check_firewall(),
        check_failed_units(),
        check_ssh(),
        check_open_ports(),
        check_luks(),
        check_vpn(),
        check_dns(),
        check_keyring(),
        check_snapper(),
        check_orphans(),
        check_pacman_cache(),
        check_journal(),
        check_disk(),
    ]
    if not quick:
        checks.insert(2, check_updates())
        checks.insert(6, check_audit())

    counts = {"action": 0, "review": 0, "ok": 0, "info": 0}
    for c in checks:
        st = c.get("state", "info")
        if st in counts:
            counts[st] += 1

    overall = "action" if counts["action"] > 0 else ("review" if counts["review"] > 0 else "ok")
    return {
        "ok": True,
        "overall": overall,
        "counts": counts,
        "checkedAt": time.strftime("%H:%M"),
        "checks": checks,
    }


def main() -> int:
    action = sys.argv[1] if len(sys.argv) > 1 else "check"
    if action == "status":
        print(json.dumps(run_all(quick=True), ensure_ascii=False), flush=True)
    else:
        print(json.dumps(run_all(quick=False), ensure_ascii=False), flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
