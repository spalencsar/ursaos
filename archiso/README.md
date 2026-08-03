# archiso profile

`profile/` is derived from the official Arch Linux **releng** profile
(`/usr/share/archiso/configs/releng/`, package `archiso`).

Customizations for UrsaOS:

- `profiledef.sh` — name, label, publisher, `install_dir=ursaos`
- `airootfs/etc/hostname`, `motd`
- Branding: **only** via package `ursaos-base` (do not put
  `usr/share/ursaos/branding/` or `etc/os-release` / `issue` / `lsb-release`
  in the airootfs overlay — pacstrap conflicts)
- UEFI-only boot through GRUB's reliable native text console; no Syslinux or
  legacy BIOS payload
- Primary boot choices select German or English (`ursaos_lang=de|en`)
- GRUB presents them in a flat native text menu without theme/font assets
- Live setup applies the selected locale and keyboard before greetd starts
- Recovery, speech and hardware tools are grouped under advanced options
- Graphical live stack: **`ursaos-base` + `ursaos-desktop-niri`** (Niri + DMS)
- Ephemeral user `ursa`, created by `ursaos-live-setup.service`
- greetd `initial_session` autostarts `ursaos-niri-session`; installed systems still use tuigreet
- Live networking uses NetworkManager (releng networkd/iwd service links are disabled)
- Desktop launcher: **Install UrsaOS**; target package installation remains online
- Recovery entries use `ursaos_console=1` to keep a root console without greetd
- Live offline repo staged at build time: `/srv/ursaos/repo/`
- Helpers: `ursaos-install` (archinstall), `ursaos-install-base` (package only)
- archinstall profile/config: `/usr/share/ursaos/archinstall/` (from `configs/archinstall/`)

`scripts/build-iso.sh` injects a host `[ursaos]` repo into `pacman.conf` for
mkarchiso, stages `/srv/ursaos/repo`, then cleans the staged files and the
temporary host-repo block from the working tree.

When rebasing onto a newer archiso release, diff against the host’s releng
profile and re-apply branding.
