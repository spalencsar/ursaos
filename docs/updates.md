# Updating UrsaOS

UrsaOS follows Arch Linux's full-system upgrade model. The installed
`ursaos-update` package separates update discovery from installation:

- `ursaos-update-check.timer` runs as a systemd user timer and only checks for
  repository and optional AUR updates.
- The check is suppressed in the temporary Archiso live session.
- A desktop notification is shown when updates are available.
- `ursaos-update` is started manually from the application launcher or a
  terminal and performs the upgrade only after normal sudo authentication.

No automatic update service and no passwordless Pacman sudo rule are shipped.

## Official UrsaOS repository

Installed systems use the HTTPS repository below for UrsaOS-owned packages:

```ini
[ursaos]
SigLevel = Required DatabaseOptional
Server = https://repo.ursaos.dev/$arch
```

`ursaos-keyring` installs the trusted UrsaOS repository key. Package
signatures are required; the database signature is verified when present.
Arch packages continue to come directly from the official Arch repositories.

## Manual update

Open **Update UrsaOS** in the launcher or run:

```bash
ursaos-update
```

The updater checks current Arch news, previews available packages and performs
one complete `pacman -Syu` transaction. Yay and Paru are both shipped; the
updater prefers Yay when both are present. Flatpak, Snap and Reflector are
offered as optional follow-up steps when available.

AUR and Flatpak operations remain explicit user actions. Their software is not
part of the official Arch repositories and is not automatically installed by
UrsaOS.

Useful commands:

```bash
ursaos-update --dry-run
ursaos-update --skip-aur --skip-flatpak --skip-snap
systemctl --user status ursaos-update-check.timer
systemctl --user list-timers ursaos-update-check.timer
```

Do not replace the full upgrade with `pacman -Sy` followed by selective package
installation; partial upgrades are unsupported on Arch Linux.
