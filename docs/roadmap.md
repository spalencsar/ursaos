# UrsaOS Roadmap

**Plasma is the active product line** (Beta 3+). Beta 2 was the final
**Niri + Dank Material Shell** edition and is not under active feature
development.
The project targets x86_64 UEFI systems and deliberately keeps its supported
surface small enough for a one-maintainer distribution.

## Completed foundation

- [x] Archiso-based graphical Try & Install image
- [x] UrsaOS identity, branding and package naming
- [x] German and English live boot choices
- [x] UEFI-only UrsaOS GRUB theme with Safe console recovery
- [x] Niri + DMS live desktop and installed session (final Beta 2)
- [x] Permanent Plasma desktop package and archiso delta (`ursaos-desktop-plasma`, `archiso/plasma/`)
- [x] Calamares live-copy installer with offline-capable normal installation
- [x] Btrfs defaults with Snapper, Timeshift or no snapshot manager
- [x] Regular Linux kernel plus optional Linux LTS
- [x] SDDM greeter path for Plasma; DankGreeter path for Niri Beta 2
- [x] Fish, Starship, Fastfetch, Kitty and `pkgfile` command suggestions
- [x] NetworkManager integration
- [x] Signed UrsaOS package repository and dedicated keyring
- [x] Manual full-system updater with notification-only checks
- [x] Source-built BearHub and BearWave on `repo.ursaos.dev`
- [x] Plasma standard stack includes BearHub + BearWave as hard depends
- [x] Plasma look stack (UrsaOS Aurora, Kara pager, BeautySolar icons)
- [x] Publish script includes Plasma packages (`desktop-plasma`, theme, kara)
- [x] Legacy BIOS/Syslinux support retired

## Beta 3 — Plasma standard

Package and repository work landed in-tree and on `repo.ursaos.dev`:
- [x] Plasma metapackage, theme, Kara, SDDM greeter fixes, keyboard persistence
- [x] BearHub **0.10.8** and BearWave **1.3.0** source-built and published
- [x] Installer and desktop packages staged for Plasma ISO builds
- [x] Build and archive the Plasma live ISO (`sudo ./scripts/build-iso.sh plasma`)
- [x] Validate Plasma live boot, Calamares install, reboot and SDDM login
- [x] Successful E2E validation on bare metal hardware (HP Pavilion Desktop TP01-1xxx)
- [x] Successful E2E validation on virtual disk (live + install + boot)

## Next product work

- [ ] Expand bare-metal testing across different GPU, Wi-Fi and firmware combinations
- [ ] Exercise every optional Calamares combination after installer changes
- [ ] Improve first-run guidance without adding a second setup framework
- [ ] Document known hardware limitations and recovery procedures
- [ ] Niri/DMS: maintenance fixes only if a critical Beta 2 regression appears

## Infrastructure

- [x] Custom-only local package repository
- [x] Signed public repository at `repo.ursaos.dev`
- [x] Version-aware repository staging (including Plasma stack packages)
- [x] GitHub prereleases with ISO checksums
- [x] SourceForge hosting for ISO files that exceed GitHub's asset limit
- [ ] Evaluate CI for validation and package metadata
- [ ] Add mirrors only when project demand justifies their maintenance cost

## Later

- optional Plymouth transition after reliability testing
- additional hardware-aware cleanup and driver guidance
- minimal/server image only if it can be maintained without weakening the desktop edition

## Next product work

- [ ] Validate logout/re-login and greeter recovery paths on Plasma
- [ ] Expand bare-metal testing across different GPU, Wi-Fi and firmware combinations
- [ ] Exercise every optional Calamares combination after installer changes
- [ ] Improve first-run guidance without adding a second setup framework
- [ ] Document known hardware limitations and recovery procedures
- [ ] Niri/DMS: maintenance fixes only if a critical Beta 2 regression appears

## Infrastructure

- [x] Custom-only local package repository
- [x] Signed public repository at `repo.ursaos.dev`
- [x] Version-aware repository staging (including Plasma stack packages)
- [x] GitHub prereleases with ISO checksums
- [x] SourceForge hosting for ISO files that exceed GitHub's asset limit
- [ ] Evaluate CI for validation and package metadata
- [ ] Add mirrors only when project demand justifies their maintenance cost

## Later

- optional Plymouth transition after reliability testing
- additional hardware-aware cleanup and driver guidance
- minimal/server image only if it can be maintained without weakening the desktop edition
