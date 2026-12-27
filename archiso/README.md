# archiso profile

`profile/` is derived from the official Arch Linux **releng** profile
(`/usr/share/archiso/configs/releng/`, package `archiso`).

Customizations for UrsaOS:

- `profiledef.sh` — name, label, publisher, `install_dir=ursaos`
- `airootfs/etc/hostname`, `motd`
- Branding: **only** via package `ursaos-base` (do not put
  `usr/share/ursaos/branding/` or `etc/os-release` / `issue` / `lsb-release`
  in the airootfs overlay — pacstrap conflicts)
- UEFI-only boot. Legacy Plasma uses its graphical GRUB theme with console
  fallback; the Taiga installer ISO uses systemd-boot and installs Limine.
  Neither edition supports Syslinux or legacy BIOS.
- Primary boot choices select German or English (`ursaos_lang=de|en`)
- Legacy Plasma GRUB presents them with the staged UrsaOS background, bundled
  Unicode font and a minimal centered menu
- Plasma live setup applies the selected locale and keyboard before the greeter
  starts; Taiga's console installer handles its own locale/keymap prompts
- Plasma recovery, speech and hardware tools are grouped under advanced options
- **Legacy Plasma Beta 3 maintenance ISO:** build with
  `sudo ./scripts/build-iso.sh plasma`
  - Delta: `archiso/plasma/`
  - Packages: `ursaos-desktop-plasma` (pulls theme, Kara, BearHub, BearWave),
    SDDM autologin for ephemeral live user `ursa`
- **Taiga ISO build:** `sudo ./scripts/build-iso.sh taiga` (also the default
  with no argument). The checked-in delta uses `uefi.systemd-boot` with
  German, English and safe-console entries, starting the installer on tty1.
  ISO build and VM boot remain unverified.
- Taiga is the sole active development line. `archiso/taiga/` contains the
  unverified direct installer profile; there will be no later KDE Plasma Beta.
- The build always composes a local working copy and never mutates either
  checked-in profile permanently
- Legacy Plasma: ephemeral user `ursa`, created by `ursaos-live-setup.service`
- Live networking uses NetworkManager (releng networkd/iwd service links are disabled)
- Desktop launcher: **Install UrsaOS** / **UrsaOS installieren** (live-only on Plasma)
- Legacy Plasma recovery entries use `ursaos_console=1` to keep a root console
  without greeter; Taiga provides a safe-console entry and tty2 root console
- Live offline repo staged at build time: `/srv/ursaos/repo/`
- Legacy Plasma helpers: `ursaos-install` (Calamares),
  `ursaos-install-advanced` (archinstall)
- Legacy Plasma archinstall profile/config: `/usr/share/ursaos/archinstall/`
  (from `configs/archinstall/`)

`scripts/build-iso.sh` injects a host `[ursaos]` repo into `pacman.conf` for
mkarchiso, stages `/srv/ursaos/repo`, then cleans the staged files and the
temporary host-repo block from the working tree.

When rebasing onto a newer archiso release, diff against the host’s releng
profile and re-apply branding.

See also [`docs/desktop-plasma-iso.md`](../docs/desktop-plasma-iso.md) and
[`docs/build.md`](../docs/build.md).
