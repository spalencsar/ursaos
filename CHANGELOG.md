# Changelog

All notable changes to **UrsaOS Taiga** are documented in this file.

> Previous releases (KDE Plasma `v0.1.0-beta.3` and earlier) are archived on
> branch [`archive/plasma-beta3`](https://github.com/spalencsar/ursaos/tree/archive/plasma-beta3).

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
