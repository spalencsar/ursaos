# Updates

UrsaOS Taiga stays close to Arch Linux rolling updates with minimal custom policy:

- Updates are **always user-initiated** via `ursaos-update` (a single full
  `pacman -Syu` transaction).
- Background timers may check for available updates and notify the user, but
  **never install updates automatically** and never use passwordless Pacman
  `sudo` rules.
- `snap-pac` creates automatic pre/post Btrfs snapshots around Pacman
  transactions, synced to Limine `/Snapshots` via `ursaos-limine-sync`.

## AUR support

- `ursaos-paru` and `/etc/ursaos/aur-enabled` are enabled by default on Taiga.
- AUR packages are unsupported, user-maintained software and are **never**
  installed automatically or as root.
- Yay is not shipped.

## Custom package repository

- Taiga packages are served from `https://repo.ursaos.dev/x86_64` and verified
  by `ursaos-keyring`.
- Maintainers publish signed updates with `./scripts/publish-repo.sh`.
- Current published Taiga stack (2026-12-28): `ursaos-keyring 20260729-1`,
  `ursaos-paru 2.1.0-1`, `ursaos-bearwave 1.3.2-1`, `ursaos-base 0.1.1-31`,
  `ursaos-update 0.1.0-2`, `ursaos-taiga-boot 0.1.0-5`,
  `ursaos-taiga-installer 0.3.6-1`, `ursaos-desktop-hyprland 0.1.0-99`,
  `ursaos-files 0.3.0-8`.
- Local repo (`packages/repo/`) is ahead with `ursaos-desktop-hyprland 0.1.0-113`
  (not yet published to `repo.ursaos.dev`).
