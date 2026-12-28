# Changelog

All notable changes to **UrsaOS Taiga** are documented in this file.

> Previous releases (KDE Plasma `v0.1.0-beta.3` and earlier) are archived on
> branch [`archive/plasma-beta3`](https://github.com/spalencsar/ursaos/tree/archive/plasma-beta3).

## Unreleased — 2026-12-28 (Mullvad popup)

### Added

- **Wallpapers (`ursaos-desktop-hyprland 0.1.0-119`):** regrade `polar.png`
  (ice blue), `nordic.png` (frost + gold horizon), and `obsidian.png`
  (copper) from `taiga.png` so each palette is a distinct hue, not a
  second teal night. Same 2560×1440 silhouette, quiet sky for glass UI.
- **Wallpapers (`ursaos-desktop-hyprland 0.1.0-118`):** bundled Polar /
  Obsidian / Nordic files; Settings wallpaper picker lists every image in
  `/usr/share/ursaos/shell/wallpaper/`.
- **Mullvad VPN popup (`ursaos-desktop-hyprland 0.1.0-116`):** drop the extra
  footer rule and "N Standorte" caption (not used in other Taiga popups).
- **Mullvad VPN popup (`ursaos-desktop-hyprland 0.1.0-115`):** bar shield pill
  (only if the `mullvad` CLI is present), §3.14 card with connect/disconnect
  toggle, location search, city list (`mullvad relay list`), account login, and
  expiry line. Talks to `mullvad-ctl.py`. Not shipped as a Mullvad package.

## v0.2.0-alpha.2 — 2026-12-28

Second **UrsaOS Taiga** pre-release ISO. Installer and boot stack are unchanged
from alpha.1; the image now ships `ursaos-desktop-hyprland 0.1.0-114` and
`ursaos-files 0.3.0-8`.

### Added

- **Keyboard backlight & OSD (`ursaos-desktop-hyprland 0.1.0-114`):** added
  `*kbd_backlight*` udev rule (`90-ursaos-backlight.rules`, `video` group),
  `XF86KbdBrightnessUp` / `XF86KbdBrightnessDown` keybinds in `hyprland.lua`,
  instant `showKbdBrightnessOsd` IPC handler (`kbdOsdProc`) + `KBD=` status
  polling in `shell.qml`, and gold `keyboard` OSD pill in `Osd.qml`. Verified
  on `MacBookAir7,2` (`smc::kbd_backlight`) with `grim`.
- **Taiga `AboutPopup.qml` (`ursaos-desktop-hyprland 0.1.0-113`):** redesigned
  as a dedicated OS info window (§3.14 2-column layout): removed redundant
  `Speicher`/`Netzwerk` tabs, added live rendered Markdown **Changelog** from
  GitHub (`raw.githubusercontent.com/spalencsar/ursaos/main/CHANGELOG.md`, lazy
  load + offline cache + refresh button + clickable links), **Betriebssystem**
  with Creator (Sebastian Palencsar), `ursaos-desktop-hyprland`/`Quickshell`/
  `Qt` versions, Arch/Limine/Btrfs/Snapper facts and links, fuller bug-report
  `Info kopieren`, direct **Updates** button in `Übersicht`, comfortable spacing
  below `Akku`, and clickable project/license links across all 15 third-party
  entries in **Lizenzen & Credits** (incl. Open-Meteo `CC BY 4.0`).
- **Taiga `WeatherPopup.qml` & bar weather hint (`ursaos-desktop-hyprland 0.1.0-110`):**
  responsive Open-Meteo weather card with pinned header/footer and interactive
  `Flickable` body (`contentHeight` fixed to include top/bottom margins — zero
  clipping and smooth scroll on smaller displays, zero scroll on `900p+`), 2-hour
  `minutely_15` rain strip, smooth Bezier 24h temperature curve with
  precipitation bars, 7-day proportional range bars with current-temperature
  marker, 4-metric grid (Wind + compass arrow + gusts, Humidity + dew point, UV
  max, European AQI), dotted sun arc with daylight duration, keyboard navigation
  (`↑↓`, `r`, `o`, `Esc`), and concise live bar hint (e.g. `Regen`,
  `Schauer ab 9 Uhr`).
- **Taiga `NetworkPopup.qml` (`ursaos-desktop-hyprland 0.1.0-106`):** dedicated
  floating Taiga §3.14 topbar popup (`topMargin: Theme.barHeight + 6`,
  `rightMargin: 14`, `radius: 16`, `Theme.bgGlass`, `1px` `Theme.border`; reverted
  experimental edge-docked drawer from `0.1.0-105`), with active Ethernet/Wi-Fi
  link, Settings → Network shortcut, Wi-Fi radio toggle, live 2-column
  Ping/Packet-Loss/RX/TX/Totals/IP/Gateway stats polled only while open,
  click-to-copy IP/Gateway via `wl-copy`, optional VPN toggle section,
  IPv4+IPv6 `DNS-ANBIETER` switcher (`DHCP`/`Cloudflare`/`Google`/`Manuell` via
  `nmcli`), and scrollable Wi-Fi list with disconnect & inline password. Fixed
  locale-safe `ping` parsing (`LC_ALL=C`, `<1 ms` formatting).

### Changed

- **Omarchy-style screensaver (`ursaos-desktop-hyprland 0.1.0-95`):** replaced
  the aurora/wallpaper/clock overlay in `Screensaver.qml` with a pure-QML
  `Canvas` Terminal-Text-Effects animation on a dark `Theme.bg` backdrop showing
  the solid 48×5 `URSAOS` block logo cycling through `rain`, `decrypt`, `beams`,
  `sweep`, `waves`, and `middleout`. Any key, click, wheel, or real pointer
  movement dismisses immediately.
- **Decoupled auto-lock (`ursaos-desktop-hyprland 0.1.0-95`):** default
  `lockTimeout` changed from `300` s to `0` (off) so the screensaver never
  locks the screen automatically. Auto-lock remains optional in Settings →
  Screensaver; `Super+L` still locks at any time.
- **Taiga icon theme (`ursaos-desktop-hyprland 0.1.0-98`):** added
  `papirus-icon-theme` as a dependency and set `Papirus-Dark` as default across
  `QS_ICON_THEME`, `QT_ICON_THEME`, GTK 3/4, and `gsettings`.
- **File manager icons (`ursaos-files 0.3.0-8`):** list and grid views now
  load `Papirus-Dark` file icons and **`folder-teal-*`** folder icons
  (`#12806a`/`#16a085`, matching Taiga `#5db89e`) with `Icon.qml` fallback.
  The left sidebar, toolbar, and dialogs remain monochrome (`Icon.qml`).
- **SDDM login & LockScreen (`ursaos-desktop-hyprland 0.1.0-99`):** redesigned
  `sddm/theme/Main.qml` and `shell/LockScreen.qml` as matching 2-column §3.14
  Taiga cards (`radius: 18`, `Theme.bgGlass`, compact `Fira Code` clock, flat
  password field with inline `→` submit button). `LockScreen.qml` now follows
  reactive `Theme.*` tokens and `shellRoot.wallpaperPath`.

### Fixed

- **Launcher deduplication (`ursaos-desktop-hyprland 0.1.0-96`):** added
  `dedupeApps()` in `Launcher.qml` to prevent duplicate app entries (e.g.
  multiple `Dateien` items), preferring `ursaos-*` IDs and filtering legacy
  `omarchyfiles`.

### Published

- `repo.ursaos.dev` updated (`2026-12-28`): all 9 signed Taiga packages
  including `ursaos-desktop-hyprland 0.1.0-114` and `ursaos-files 0.3.0-8`.

### Verified

- Offline UEFI VM install of this ISO **passed**. **LUKS2** reached SDDM Taiga
  (`ursa` / Hyprland). Unencrypted Btrfs is the same installer path without
  cryptsetup.
- Bare-metal USB install of this ISO **passed** on **AMD Ryzen 7 4700G**
  (Renoir APU / Vega iGPU): unencrypted Btrfs and LUKS2, including reboot.

### ISO & Checksum

- **Download:** [SourceForge (`v0.2.0-alpha.2`)](https://sourceforge.net/projects/ursaos/files/v0.2.0-alpha.2/) *(2.8 GiB ISO; exceeds GitHub's 2 GiB asset limit)*
- **File:** `ursaos-taiga-2026.12.28-x86_64.iso`
- **SHA-256:** `6922a7465abad012eff140e81e7068838c5c32c2d5bc29a3ad4c6d60ab1553b2`

## Unreleased — 2026-12-27 (package updates)

### Added

- **Taiga screensaver & idle lock (`ursaos-desktop-hyprland 0.1.0-94`):**
  animated §3.14 full-screen screensaver (drifting aurora, glow particles,
  pulse rings, logo, clock) after `screensaver` seconds idle, followed by the
  lock screen after `lock` seconds; options in Settings → Screensaver
  (`~/.local/state/ursaos/idle.json`, IPC `showScreensaver`,
  `dismissScreensaver`, `idleStatus`). Settings gained the matching section.
- **File manager `ursaos-files 0.3.0-6`:** right-click context menu on items
  and empty space, multi-select (`Ctrl`/`Shift`+click, `Shift`+arrows,
  `Ctrl+A`), drag & drop onto folders, the other pane and sidebar places,
  `Open with …` dialog, properties dialog, duplicate/new file, internal
  clipboard (`wl-clipboard` dependency), trash confirmation dialog and full
  trash management (restore, delete permanently, empty trash).

### Fixed

- `Agents.qml` warning `Unable to assign [undefined] to bool` (`0.1.0-87`).

### Published

- `repo.ursaos.dev` updated and verified: `ursaos-desktop-hyprland 0.1.0-94`,
  `ursaos-files 0.3.0-6` and refreshed repository database, signed by
  `UrsaOS Repository <dev@ursaos.dev>` (subkey `69113E688B6FB29F`).

## v0.2.0-alpha.1 — 2026-12-27

First **UrsaOS Taiga** pre-release and clean cut on `main` (Taiga-only).

### Added

- **Taiga desktop (`ursaos-desktop-hyprland 0.1.0-86`):** Hyprland (`0.57+` Lua
  config) with pure-QML **Quickshell** shell, unified Taiga design tokens
  (`#101514`, `#5db89e`, `#c9a66b`), topbar with workspaces 1–5 and system tray,
  System Settings, Task Manager, Snapshots manager, Packages/Store
  (`pacman` / `AUR` / `Flatpak`), Agents usage/install center, Launcher, and
  cross-workspace Overview switcher (`Super+Tab`).
- **Native file manager (`ursaos-files 0.2.0-3`):** standalone dual-pane file
  manager with GVfs/network shares and responsive tiling.
- **Boot & snapshots (`ursaos-taiga-boot 0.1.0-5`):** UEFI-only **Limine**
  bootloader integration with automatic **Snapper** snapshots (`snap-pac` +
  `ursaos-btrfs-overlayfs`).
- **Direct offline installer (`ursaos-taiga-installer 0.3.6-1`):** boots
  straight into an Omarchy-style `gum` TUI on `tty1` (`uefi.systemd-boot`,
  `timeout 0`, `quiet systemd.show_status=false`) with separate keyboard layout
  selection, searchable timezones, compact `Feld | Wert` summary table, native
  arrow-key confirm toggle, optional **LUKS2**, animated installation screen,
  `snapper --no-dbus`, and explicit EFI payload verification.
- **VM test helper:** `scripts/test-taiga-vm.sh` for disposable offline UEFI
  QEMU/KVM installation and disk boot testing.

### Fixed

- Staged `/etc/skel/.config/hypr/hyprland.lua` in `ursaos-desktop-hyprland`
  so fresh accounts always launch the full Taiga desktop even if the upstream
  `Hyprland` session entry is selected in SDDM.
- Removed `systemd-time-wait-sync.service` from the Taiga ISO and installed
  target to prevent infinite offline boot hangs.
- Dropped removed Arch package `broadcom-wl` from the ISO package list.
- Passed explicit `-t btrfs` / `-t vfat` to installer mounts to eliminate
  harmless `EXT4-fs` kernel probe noise on `tty1`.
- Fixed `gum_filter` pre-filtering keymaps and timezones down to one item.
- Fixed unbuffered arrow-key reading (`os.read(fd, 1)`) in the installer
  confirmation toggle.

### Changed

- Streamlined `main`, `scripts/`, `README.md` and `archiso/README.md` to
  **UrsaOS Taiga** only; archived legacy Plasma, Niri, DMS, Calamares,
  `archinstall`, BearHub, BeautySolar and Kara files on `archive/plasma-beta3`.
- Enabled `ursaos-paru` and `/etc/ursaos/aur-enabled` by default on Taiga
  (AUR packages remain strictly user-invoked). BearHub and BearWave are not
  auto-installed.

### Verified

- Offline UEFI VM end-to-end installation **passed** for both **unencrypted
  Btrfs** and **LUKS2** (Limine → SDDM → full Taiga desktop).
- Limine `/Snapshots` OverlayFS boot and return to normal boot passed on
  `MacBookAir7,2` (snapshot `#82`).

### ISO & Checksum

- **Download:** [SourceForge (`v0.2.0-alpha.1`)](https://sourceforge.net/projects/ursaos/files/v0.2.0-alpha.1/) *(2.8 GiB ISO; exceeds GitHub's 2 GiB asset limit)*
- **File:** `ursaos-taiga-2026.12.27-x86_64.iso`
- **SHA-256:** `357800d9801e11511eccfd3dd009d3c53a30e80eacfdc4f2fbccdf7f0f10b403`
