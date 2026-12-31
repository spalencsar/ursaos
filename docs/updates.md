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
- Current published Taiga stack (2026-12-31): `ursaos-keyring 20260729-1`,
  `ursaos-paru 2.1.0-1`, `ursaos-bearwave 1.3.2-1`, `ursaos-base 0.1.1-32`,
  `ursaos-update 0.1.0-2`, `ursaos-taiga-boot 0.1.0-5`,
  `ursaos-taiga-installer 0.3.6-3`, `ursaos-desktop-hyprland 0.1.0-185`,
  `ursaos-keepwell 0.1.0-4` (optional), `hyprland-plugin-hyprbars 0.57.2-4.1`,
  `ursaos-files 0.3.0-13`, `ursaos-archive 0.1.0-7`, `ursaos-view 0.1.0-2`,
  `ursaos-edit 0.1.0-2`, `ursaos-pdf 0.1.0-2`, `ursaos-media 0.1.0-2`,
  `ursaos-deskify 0.1.1alpha4-1`, `ursaos-webapps 0.1.0-10`,
  `ursaos-netmount 0.1.0-2`, `ursaos-pinentry 0.1.0-4`,
  `ursaos-opnsense 0.1.0-9` (optional).
