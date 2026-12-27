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
- Current published Taiga stack: `ursaos-keyring`, `ursaos-paru`,
  `ursaos-bearwave`, `ursaos-base`, `ursaos-update`, `ursaos-taiga-boot`,
  `ursaos-taiga-installer`, `ursaos-desktop-hyprland`, `ursaos-files`.
