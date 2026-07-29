# Changelog

All notable project changes will be documented in this file. UrsaOS has not
made a stable release yet; published builds are development previews.

## Unreleased

### Added

- Added the dedicated `ursaos-keyring` package and signed public package
  repository at `repo.ursaos.dev` for UrsaOS-owned package updates.
- Added `ursaos-update`, a manually started system updater plus a user timer
  that only checks for updates and displays desktop notifications.
- Added Fish as the default shell for new UrsaOS users with the official
  `pkgfile` command-not-found integration and database update timer.
- Added Starship with a branded UrsaOS prompt as the default Fish prompt and
  Flatpak as an installed software source.
- Added source-built `ursaos-yay` and `ursaos-paru` packages while preserving
  the upstream GPL license notices.
- Added Bat with an interactive Fish abbreviation that visibly expands `cat`
  to `bat --style header,snip,changes` without replacing `/usr/bin/cat`.
- Replaced Alacritty with a branded Kitty configuration across Niri, DMS, the
  emergency fallback and the advanced archinstall profile.
- Added a compact everyday desktop set: Nautilus with MTP support, File Roller,
  Loupe, Papers, Celluloid, GNOME Text Editor and Calculator, plus common free
  archive tools.
- Added BlueZ and its command-line utilities and enabled the Bluetooth service
  for the DMS Bluetooth controls.
- Added BearHub as the source-built `ursaos-bearhub` package and installed it
  with the default Niri desktop, including its upstream icon and XWayland
  launch integration.

### Changed

- Installed systems now persist the official `[ursaos]` Pacman repository;
  package signatures are mandatory and Calamares populates both Arch and
  UrsaOS keyrings in the target.
- Enabled Arch Linux's `[multilib]` repository in both the ISO build profile
  and the Pacman configuration used by the live and installed systems.

### Fixed

- Rebuilt `ursaos-installer` as `0.1.0-13` against the current Arch Python ABI
  after the previous Calamares binary still required `libpython3.11.so.1.0`.
- ISO builds now create or replace the matching `.sha256` file, preventing an
  older release checksum from remaining next to a newly rebuilt ISO.

## 0.1.0-alpha.2 — 2026-07-29

### Fixed

- ISO builds now rebuild stale UrsaOS packages and reject a Calamares binary
  with unresolved runtime libraries, preventing Python ABI mismatches.
- Calamares now replaces the temporary live Pacman keyring with a persistent
  target keyring, preventing `unknown trust` failures after installation; an
  installed BIOS target completed a full `pacman -Syu` successfully.

### Validation

- The release ISO boots through both UEFI GRUB and BIOS Syslinux.
- The BIOS/MBR installation path completed installation, reboot, login and the
  branded Niri+DMS desktop during development testing.

## 0.1.0-alpha.1 — 2026-07-28

### Added

- Graphical Niri + Dank Material Shell Try & Install live environment.
- Branded German/English GRUB and Syslinux boot paths with safe-console
  recovery.
- Calamares live-squashfs installer as the primary installation path.
- Btrfs automatic layout with Snapper, Timeshift or no snapshot manager.
- UrsaOS installer, desktop and base packages in a custom-only local repo.

### Changed

- Original UrsaOS project material is licensed under `GPL-3.0-or-later`.
- Archinstall is now an advanced online fallback instead of the normal user
  path.
- Package repository refresh and ISO staging are version-aware.
- DMS and installer branding use the UrsaOS identity and artwork.

### Fixed

- Calamares startup under Niri/Wayland and missing KDE runtime libraries.
- Target initramfs generation and required chroot virtual filesystems.
- Snapper configuration without a running target D-Bus.
- GRUB Btrfs boot failure caused by a sparse trailing kernel block.

### Validation

- A newly built ISO with `ursaos-installer 0.1.0-10` completed a clean UEFI
  installation without a live hotfix, through Btrfs + Snapper, GRUB, tuigreet
  and the branded Niri+DMS desktop.
- BIOS end-to-end installation remains pending.
