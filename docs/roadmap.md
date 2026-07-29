# UrsaOS Roadmap

Rough order of work. Dates intentionally omitted.

## Phase 0 — Scaffold ✅

- [x] Project name and identity (`ursaos`)
- [x] Repo layout
- [x] Branding stubs (`os-release`, `issue`, …)
- [x] Minimal archiso profile + build script

## Phase 1 — Bootable live ISO 🚧

- [x] Base profile on official **releng**
- [x] Branding via payload + pacman hook (no pacstrap conflicts)
- [x] Brand bootloader menus (syslinux / EFI / grub)
- [x] Replace text-only UEFI systemd-boot with branded GRUB menu
- [x] Boot-time live language + keyboard choice (German / English)
- [x] Group console, speech and hardware tools under advanced options
- [x] `packages.x86_64` (releng + extras)
- [x] `scripts/build-iso.sh` + build docs
- [x] First successful `mkarchiso` build (`out/ursaos-2026.07.27-x86_64.iso`)
- [x] Smoke-test in virt-manager / QEMU/KVM (boots OK)
- [x] Graphical Try & Install profile (live user, Niri+DMS autostart, NetworkManager)
- [x] Installer desktop entry + DMS live pin
- [x] Safe console / speech boot path (`ursaos_console=1`)
- [x] E2E boot and live desktop in UEFI mode
- [x] E2E boot and live desktop in BIOS mode

## Phase 2 — Install path 🚧

- [x] Metapackage `ursaos-base` (PKGBUILD + local repo)
- [x] Document manual install (pacstrap + `ursaos-base`) — `docs/install.md`
- [x] Chroot helper `scripts/ursaos-chroot-setup.sh`
- [x] Ship `ursaos-base` on the live ISO (`/srv/ursaos/repo` + `ursaos-install-base`)
- [x] Advanced installer fallback: `ursaos-install-advanced` (archinstall + UrsaOS profile)
- [x] No full offline package mirror; Calamares uses the complete live squashfs as its offline payload
- [x] Historical end-to-end: ISO → archinstall → reboot → Niri+DMS, `ID=ursaos`
- [x] Calamares primary installer package + UrsaOS branding and live-copy workflow
- [x] Target cleanup for live autologin, Archiso initramfs and installer packages
- [x] Btrfs automatic layout and Snapper / Timeshift / none installer choice
- [x] Calamares installation completes with the default Btrfs + Snapper path
- [x] Fix GRUB/Btrfs sparse-kernel EOF and package the fix in `ursaos-installer 0.1.0-10`
- [x] Fresh-ISO UEFI end-to-end without hotfix: Calamares → reboot → GRUB → tuigreet → Niri+DMS with UrsaOS branding, `ID=ursaos`
- [x] BIOS end-to-end: Calamares → reboot → GRUB → tuigreet → Niri+DMS, `ID=ursaos`
- [ ] Optional Hyprland edition

## Phase 3 — Desktop defaults 🚧

- [x] Choose default: **Niri + DMS** (UrsaOS · Niri)
- [x] Metapackage `ursaos-desktop-niri` (+ skel configs, greetd)
- [x] archinstall profile `UrsaOS Niri` retained as advanced fallback
- [x] End-to-end: install → graphical login → niri+dms session
- [ ] Optional later: Hyprland edition (`ursaos-desktop-hyprland`)
- [x] Initial desktop artwork + themed tuigreet
- [x] Fish as default CLI shell with official `pkgfile` command-not-found integration
- [x] Starship prompt, Flatpak and source-built Yay/Paru helpers
- [x] Bat as the styled interactive `cat` abbreviation in Fish
- [x] Kitty as the branded default terminal with Fish shell integration
- [x] Initial branded GRUB/Syslinux background
- [x] Flat branded GRUB language menu (centered logo, text entries, focus bar)
- [ ] Plymouth transition (optional)

## Phase 4 — Own repo & CI

- [x] Local custom-package repo layout (`packages/repo`, `ursaos-*` only)
- [x] Version-aware repository refresh and newest-package ISO staging
- [x] Manual `ursaos-update` workflow with notification-only update checks
- [x] Public signed package repository (`repo.ursaos.dev`) and dedicated keyring
- [ ] CI ISO builds
- [x] Public GitHub development release / checksums

## Later

- Server edition / minimal edition
- Optional installer polish (slides, release notes, hardware profiles)
- Mirror / update infrastructure
