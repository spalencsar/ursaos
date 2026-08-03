# UrsaOS Roadmap

UrsaOS currently ships one supported edition: **Niri + Dank Material Shell**.
The project targets x86_64 UEFI systems and deliberately keeps its supported
surface small enough for a one-maintainer distribution.

## Completed foundation

- [x] Archiso-based graphical Try & Install image
- [x] UrsaOS identity, branding and package naming
- [x] German and English live boot choices
- [x] UEFI-only native text GRUB path with Safe console recovery
- [x] Niri + DMS live desktop and installed session
- [x] Calamares live-copy installer with offline-capable normal installation
- [x] Btrfs defaults with Snapper, Timeshift or no snapshot manager
- [x] Regular Linux kernel plus optional Linux LTS
- [x] DankGreeter with `tuigreet`/`agreety` recovery
- [x] Fish, Starship, Fastfetch, Kitty and `pkgfile` command suggestions
- [x] NetworkManager integration and advanced connection editor
- [x] Nautilus integration with archives, MTP and SMB support
- [x] Pavucontrol and Blueman advanced controls
- [x] Signed UrsaOS package repository and dedicated keyring
- [x] Manual full-system updater with notification-only checks
- [x] Optional BearHub, BearWave, BeautySolar and Paru packages
- [x] Legacy BIOS/Syslinux support retired

## Beta 1

- [x] Current package set builds and passes profile validation
- [x] `ursaos-installer 0.1.0-24` rebuilt against Python 3.14 with complete runtime links
- [x] UEFI live boot
- [x] Calamares installation
- [x] Reboot from the installed target
- [x] DankGreeter login into UrsaOS Niri
- [x] Working Niri+DMS session
- [x] Current public screenshots and GitHub README
- [x] Publish `v0.1.0-beta.1` with the tested ISO and matching checksum

The approved artifact is `ursaos-2026.08.02-x86_64.iso` with SHA-256:

```text
491df40ea01cd2a3933e8af026a7e524c8bd9c777529099a16e87433f93bad5f
```

Any change to packages or ISO content after this candidate requires a new
build and end-to-end validation.

## Next beta work

- [ ] Validate logout/re-login and deliberately forced text-greeter fallback
- [ ] Expand bare-metal testing across different GPU, Wi-Fi and firmware combinations
- [ ] Exercise every optional Calamares combination after installer changes
- [ ] Improve first-run guidance without adding a second setup framework
- [ ] Continue DMS integration work only through small, reviewable patches
- [ ] Document known hardware limitations and recovery procedures

## Infrastructure

- [x] Custom-only local package repository
- [x] Signed public repository at `repo.ursaos.dev`
- [x] Version-aware repository staging
- [x] GitHub prereleases with ISO checksums
- [x] SourceForge hosting for ISO files that exceed GitHub's asset limit
- [ ] Evaluate CI for validation and package metadata
- [ ] Add mirrors only when project demand justifies their maintenance cost

## Later

- optional Plymouth transition after reliability testing
- additional hardware-aware cleanup and driver guidance
- minimal/server image only if it can be maintained without weakening the desktop edition
