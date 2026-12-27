# UrsaOS Hyprland Desktop (`Taiga`)

> Aktiver Entwicklungszweig für einen eigenständigen, ruhigen
> Hyprland + Quickshell Desktop mit strikt einheitlicher **§3.14-UX/UI-Linie**.
>
> **Aktuelle Paketstände auf `macbook` (`2026-12-26`):**
> - `ursaos-desktop-hyprland` **`0.1.0-84`**
> - `ursaos-files` **`0.2.0-3`** (natives Taiga-§3.14-Frontend, ersetzt `omarchy-files-git`)
> - `ursaos-bearwave` **`1.3.2-1`** (GitHub-Release-Tag `v1.3.2`)
> - `limine` **`12.12.0-1`** + `snap-pac` **`3.0.1-3`** + `fzf` **`0.76.0-1`**
> - `ursaos-taiga-boot` **`0.1.0-4`** (paketierte Limine-/Snapper-/OverlayFS-Integration)
> - KDE/Plasma (`240` Pakete) und `ursaos-bearhub` (`14` Pakete, `papirus-icon-theme` explizit geschützt) sind auf `macbook` entfernt; SDDM läuft KDE-frei über `DisplayServer=x11` + `ursaos-taiga`.
>
> Diese Liste beschreibt den installierten MacBook-Stand vom 26.12., nicht den
> aktuellen Paket- oder ISO-Quellstand. Lokal gebaut sind inzwischen
> `ursaos-desktop-hyprland 0.1.0-85`, `ursaos-taiga-boot 0.1.0-5` und
> `ursaos-taiga-installer 0.1.0-4`. Diese Versionen wurden nicht als frischer
> Taiga-ISO-Installationspfad auf dem MacBook oder in einer VM geprüft.
> BearWave auf diesem bereits vorhandenen Testsystem ist historisch; die neue
> Taiga-Autoinstallation enthält weder BearWave noch BearHub.

---

## 1. Testsystem & Zugang

| Eigenschaft | Wert |
|---|---|
| SSH-Alias | `macbook` (`10.10.10.160`, `root`, Key `~/.ssh/id_ed25519_dns`) |
| Desktop-User | `sebastian` (`WAYLAND_DISPLAY=wayland-1`, `XDG_RUNTIME_DIR=/run/user/1000`, Shell `/usr/bin/fish`) |
| Hardware | MacBook Air 7,2 (`Intel Core i5-5250U`, `Intel HD Graphics 6000`, `1440×900`, Broadcom BCM4360 `wl`) |
| Kernel / Stack | `6.18.71-2-lts`, `Hyprland 0.57.2-5` (`start-hyprland`), `Quickshell 0.3.2-1`, `Qt 6.12.1-2` |
| Bootloader | **Limine `12.12.0-1`** (`Boot0003* UrsaOS Limine`, `timeout: 10`, Taiga-Farben, `/Snapshots` via `ursaos-limine-sync.path` + `ursaos-btrfs-overlayfs`). Ein älterer GRUB-Firmwareeintrag `Boot0001` ist auf diesem bereits installierten MacBook historisch vorhanden; er gehört nicht zum Taiga-Installer oder zur neuen Installation. |
| Hinweis EDID | Internes Panel `eDP-1` meldet per EDID nur **einen** Modus: `1440x900@59.84Hz` |

---

## 2. Strikte UX/UI-Designregel (`AGENTS.md §3.14`)

Alle UrsaOS-Taiga-Apps folgen verbindlich derselben **linearen 2-Spalten-UX/UI-Linie**:

- **Außenfenster:** zentrierte gerundete Karte (`radius: 18`), `Theme.bgGlass`, umlaufender `1px`-Rahmen (`Theme.border`), **keine harten Schatten**, `RowLayout` mit `anchors.margins: 1`.
- **Linke Sidebar:** `radius: 17`, `Theme.bg` (rechte Kante bündig), `1px` vertikaler `Theme.borderSubtle`-Trenner.
- **Header rechts:** `Item { Layout.fillWidth: true; Layout.preferredHeight: 52–54 }` mit `RowLayout { anchors.fill: parent; anchors.leftMargin: 18–20; anchors.rightMargin: 14 }`, Titel links, `Item { Layout.fillWidth: true }` Spacer, Aktionen + rundes **`×`** (`radius: 13–14`) strikt **rechtsbündig**, `1px` horizontaler `Theme.borderSubtle`-Trenner.
- **Tokens:** Alle Farben/Typografie/Akzente reaktiv über `Theme.*` (keine hardcodierten Hex-Werte).
- **Verifikation:** Jede neue oder visuell geänderte App per echtem `grim`-Screenshot prüfen.

---

## 3. Build- & Deploy-Workflow

Alle `arch=('any')`-Pakete bauen lokal in `/tmp/` (Workspace liegt auf NFS — nie im NFS-Verzeichnis bauen):

```bash
rm -rf /tmp/ursaos-hypr-build && cp -r packages/pkgbuilds/ursaos-desktop-hyprland /tmp/ursaos-hypr-build
cd /tmp/ursaos-hypr-build && makepkg -d -f --noconfirm
cp -f ursaos-desktop-hyprland-0.1.0-<REL>-any.pkg.tar.zst \
  /home/sebastian/Projects/development/current/linux/packages/repo/
repo-add /home/sebastian/Projects/development/current/linux/packages/repo/ursaos.db.tar.zst \
  /home/sebastian/Projects/development/current/linux/packages/repo/ursaos-desktop-hyprland-0.1.0-<REL>-any.pkg.tar.zst
```

Deploy auf `macbook`:

```bash
scp -i ~/.ssh/id_ed25519_dns packages/repo/ursaos-desktop-hyprland-0.1.0-<REL>-any.pkg.tar.zst root@10.10.10.160:/tmp/
ssh -i ~/.ssh/id_ed25519_dns root@10.10.10.160 "pacman -U --noconfirm /tmp/ursaos-desktop-hyprland-0.1.0-<REL>-any.pkg.tar.zst && rm -f /tmp/ursaos-desktop-hyprland-0.1.0-<REL>-any.pkg.tar.zst"
```

Quickshell sauber über SSH neu starten (**immer über Hyprland in `seat0`**, sonst verliert `quickshell` die `logind`-Session und `systemctl reboot`/`poweroff` scheitert!):

```bash
HYPR_SIG=$(ls -t /run/user/1000/hypr/ | head -n1)
ps -eo pid,comm,args | awk '$2=="quickshell" && $0 ~ /ursaos\/shell/{print $1}' | xargs -r kill
sleep 0.5
XDG_RUNTIME_DIR=/run/user/1000 HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG \
  hyprctl dispatch 'hl.dsp.exec_cmd("quickshell -p /usr/share/ursaos/shell")'
```

*(Niemals `pkill -f` auf einen String in derselben Shell-Befehlszeile nutzen und niemals `su - sebastian -c ...` ohne `-s /bin/bash`, da `sebastian` `fish` als Login-Shell hat.)*

---

## 4. Shell-Komponenten (`packages/pkgbuilds/ursaos-desktop-hyprland/shell/`)

| Komponente | Aufgabe | IPC (`call ursaos ...`) |
|---|---|---|
| `Theme.qml` | Singleton mit 4 live umschaltbaren Paletten (`taiga`, `polar`, `obsidian`, `nordic`), `barHeight: 38` | — |
| `Icon.qml` | Lucide-artige Inline-SVG-Vektoricons (`bot`, `terminal`, Datei-/Ordner-Icons, etc.) | — |
| `Background.qml` | Native Wallpaper-Ebene (`~/.local/state/ursaos/wallpaper.txt`, Fallback `taiga.png`) | — |
| `Bar.qml` | Randlose `38px`-Topbar (ohne Underline-Border): `● UrsaOS` (About), Workspaces `1–5` (Lua-Dispatch), Uhr + Wetter-Pill, nativer **System-Tray** (`StatusNotifierWatcher`), `Agenten`/`Clipboard`/`Monitor`-Quick-Icons, Status-Pill | — |
| `Launcher.qml` | Raycast-artige Command-Palette (inkl. `Store`, `Agenten`, `Snapshots`, `Updates`, `Rechner`, Pacman/AUR) | `toggleLauncher` |
| `Switcher.qml` | §3.14-2-Spalten-**Übersicht** über alle Workspaces (`1–5`), Live-`ScreencopyView`-Vorschau, **`Super`-Loslassen wechselt sofort** | `switcherNext`, `switcherPrev` |
| `ControlCenter.qml` | Bento-Kontrollzentrum (WLAN, Bluetooth + Scan/Pairing, Audio, DND, Screenshot, Slider, MPRIS, Power mit `hl.dsp.exit()`) | `toggleControl` |
| `ClockPopup.qml` | Kalender-Karte mit `Heute`-Sprung | `toggleClock` |
| `WeatherPopup.qml` | Open-Meteo-Wetterkarte + Geocoding-Ortssuche (`~/.local/state/ursaos/weather.json`) | `toggleWeather` |
| `AboutPopup.qml` | §3.14-2-Spalten-Systeminfo (`Übersicht`, `Speicher`, `Netzwerk`, `ursaos-logo.png`, `Info kopieren`) | `toggleAbout` |
| `Settings.qml` | Kategorisierte §3.14-Einstellungs-App (Suche + scrollbare Sidebar, 13 Seiten, Buttons für `Pakete`, `Snapshots`, `Wetter`, `Über UrsaOS`) | `toggleSettings` |
| `Monitor.qml` | Taskmanager-artiger Systemmonitor (`Leistung`, `Prozesse`, `Dienste`, `Datenträger`, `Netzwerk`) | `toggleMonitor` |
| `Clipboard.qml` | `cliphist`-Zwischenablage mit Live-Suche, Text- & Bild-Vorschau | `toggleClipboard` |
| `Updates.qml` | §3.14-Updates-App (rein manuell, kein Auto-Install, `Ausstehend` + `Verlauf`) | `toggleUpdates` |
| `Snapshots.qml` | §3.14-Snapper-Manager (`Alle`, `Manuell`, `System-Updates`, `Timeline`, Diff, `Öffnen`, `+ Neu`, `Limine-Sync`, `Rollback`) | `toggleSnapshots` |
| `Packages.qml` | §3.14-Store (`Offiziell (Pacman)`, `AUR (Paru)` + `PKGBUILD`-Vorschau, `Flatpak`, `Installiert`) | `togglePackages`, `togglePackagesAur` |
| `AgentsPopup.qml` | Topbar-Popover für KI-Agenten (echte Erkennung, lokale Session-Zähler, 3-Spalten-Quota-Balken) | `toggleAgentsPopup` |
| `Agents.qml` | §3.14-KI-Hub (`Übersicht`, `CLI-Agenten` inkl. `agy`/`freebuff`/`hermes`, `Desktop-Apps` inkl. `ChatGPT`/`Antigravity`/`Antigravity IDE`/`Hermes Desktop`/`Claude Desktop`/`Cursor`/`LM Studio` + Web-Apps, `Lokale Modelle`) | `toggleAgents` |
| `collect-agents-usage.py` | Live-OAuth-Polling (`Claude`, `Codex`, 5-Min-Cache), lokale Session-Aktivität & `ollama list` | — |
| `Calculator.qml` | §3.14-Rechner (`Standard`, `Einheiten`, `Verlauf`) | `toggleCalculator` |
| `Screenshot.qml` | Capture-Overlay (`Bereich`/`Fenster`/`Bildschirm`, Vorschau, Kopieren, Speichern) | `toggleScreenshot` |
| `Osd.qml` | Lautstärke-/Helligkeits-OSD | `showVolumeOsd`, `showBrightnessOsd` |
| `Notifications.qml` | FreeDesktop-Notification-Server (respektiert `dndEnabled`) | — |
| `PowerMenu.qml` | 4-Kachel-Power-Menü (`Sperren`, `Abmelden`, `Neustart`, `Ausschalten`) | `togglePower` |
| `LockScreen.qml` | `WlSessionLock` + PAM (`config: "login"`) | `lock` |

Zusätzlich als CLI-Werkzeuge im Paket: `ursaos-pkg-install` (`fzf` + `pacman -Sii`) und `ursaos-aur-install` (`fzf` + `paru -Si` / `PKGBUILD`, strikt non-root).

---

## 5. Eigenständiger Dateimanager (`packages/pkgbuilds/ursaos-files/`)

- **`ursaos-files 0.2.0-3`** (`0,08 MiB`, `arch=('any')`, `FloatingWindow` — echtes Hyprland-Tiling-Fenster).
- Strikt nach **`§3.14`**: dunklere Sidebar (`Theme.bg`, `1px`-Trenner), `54px`-Header mit Breadcrumbs, Suche, `[Liste|Raster]`, Split-Toggle, `+ Ordner`, Reload, rundem `×` rechtsbündig.
- **Dual-Pane Split-View** (`F3` / `Ctrl+\`, `Tab` wechselt Fenster, `Kopieren →` / `← Kopieren`).
- **`SYSTEM → Netzwerk`** (`network://`): `gio mount` für `smb://`/`sftp://`/`nfs://` + Live-Liste eingebundener GVfs-/CIFS-/NFS-/SSHFS-Freigaben.
- **Responsives Half-Screen-Tiling** (`minimumSize: 520×400`, Breakpoints `< 820` / `< 660`).
- Verdrahtet als **`Super + E`** und System-Standard **`inode/directory`**.

---

## 6. Tastenkürzel (`hypr/hyprland.lua`)

Hyprland `0.57.2` nutzt **ausschließlich Lua** (`~/.config/hypr/hyprland.lua`, gestartet via `start-hyprland`):

| Shortcut | Aktion |
|---|---|
| `Super + Space` | Launcher (inkl. `Store`, `Agenten`, `Snapshots`, …) |
| `Super + Tab` / `Super + Shift + Tab` | Übersicht / MRU-Fenster-Wechsler (**`Super` loslassen = sofort wechseln**) |
| `Super + ,` | Einstellungen |
| `Super + Return` | Terminal (`kitty`, ohne Auto-`fastfetch`) |
| `Super + E` | Dateien (`ursaos-files`) |
| `Super + W` | Aktives Fenster schließen |
| `Super + V` | Floating umschalten |
| `Super + F` | Vollbild |
| `Super + 1–5` / `Super + Shift + 1–5` | Arbeitsbereich wechseln / Fenster verschieben |
| `Super + L` | Bildschirm sperren |
| `Super + X` | Power-Menü |
| `Super + Shift + S` | Screenshot-Overlay |
| `Super + Shift + V` | Zwischenablage (`cliphist`) |
| `Ctrl + Shift + Esc` | Systemmonitor |

---

## 7. Bootloader & Btrfs-Snapshots (`macbook`)

- **Limine `12.12.0-1`** unter `/boot/efi/EFI/limine/` (`limine.conf` im Taiga-Stil, `timeout: 10`, `quiet: no`, `86 MB / 511 MB` ESP belegt).
- **Auto-Sync:** `/usr/local/sbin/ursaos-limine-sync` (Python-Generator) + `95-ursaos-limine-sync.hook` (Kernel/ucode/mkinitcpio/limine) + `ursaos-limine-sync.path` (überwacht `/.snapshots`).
- **Snapper + `snap-pac`:** erzeugt automatisch Pre-/Post-Snapshots bei jedem `pacman`-Vorgang und trägt die neuesten 8 unter `/Snapshots` ein.
- **Writable Snapshot-Boot:** `mkinitcpio`-Hook `ursaos-btrfs-overlayfs` (Backup: `/etc/mkinitcpio.conf.pre-overlayfs`) hängt bei `/.snapshots/` ein `tmpfs`-Overlay über den Snapshot.
- **EFI:** Verwaiste Einträge `Boot0000` & `Boot0002` entfernt (`BootOrder: 0003,0001`).

---

## 8. Offene Punkte / Nächste sinnvolle Schritte

- [x] **Snapshot-Boot:** Snapshot `#82` über Limine gestartet; während dieses Boots ist `/` als `overlay` mit `lowerdir=/lower` und `upperdir=/overlay/upper` eingebunden. Ein Neustart erreichte wieder das normale `@`-System und den Login-Bildschirm (2026-12-27). Der historische GRUB-Firmwareeintrag ist keine Voraussetzung für Taiga.
- [ ] **Interaktiv testen (Nutzer):** `Super+L` PAM-Entsperrung, `pkexec`-Passwortdialog (`hyprpolkitagent`), OpenVPN-`.ovpn`-Import, Bluetooth-Pairing, Live-OAuth-Quotas nach Login in `claude`/`codex`.
- [ ] **Optional aufräumen:** Ältere `ursaos-desktop-hyprland`-Revisionen in `packages/repo/` ausmisten.
- [ ] **Nächste Taiga-App-Ideen:** Bildbetrachter (`ursaos-viewer`), Text-/Notiz-Editor (`ursaos-notes`), Archiv-Manager (`ursaos-archive`), PDF-Viewer (`ursaos-docs`).
- [ ] **Installer-ISO:** `archiso/taiga/` und das direkte Konsolen-Installerpaket sind im Quellbaum. ISO-Build und Installation in einer UEFI-VM sind noch nicht verifiziert. Taiga ist die aktive Entwicklungslinie; Plasma Beta 3 bleibt die letzte Plasma-Beta.
