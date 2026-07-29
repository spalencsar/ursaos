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

## Manual update

Open **Update UrsaOS** in the launcher or run:

```bash
ursaos-update
```

The updater checks current Arch news, previews available packages and performs
one complete `pacman -Syu` transaction. If an AUR helper, Flatpak, Snap or
Reflector is installed, the corresponding optional step is offered as well.

Useful commands:

```bash
ursaos-update --dry-run
ursaos-update --skip-aur --skip-flatpak --skip-snap
systemctl --user status ursaos-update-check.timer
systemctl --user list-timers ursaos-update-check.timer
```

Do not replace the full upgrade with `pacman -Sy` followed by selective package
installation; partial upgrades are unsupported on Arch Linux.
