# archiso profile

`profile/` is derived from the official Arch Linux **releng** profile
(`/usr/share/archiso/configs/releng/`, package `archiso`).

Customizations for UrsaOS:

- `profiledef.sh` — name, label, publisher, `install_dir=ursaos`
- `airootfs/etc/hostname`, `motd`
- Branding: **only** via package `ursaos-base` (do not put
  `usr/share/ursaos/branding/` or `etc/os-release` / `issue` / `lsb-release`
  in the airootfs overlay — pacstrap conflicts)
- UEFI-only boot through GRUB's lightweight UrsaOS graphical theme with native
  console fallback; no Syslinux or legacy BIOS payload
- Primary boot choices select German or English (`ursaos_lang=de|en`)
- GRUB presents them with the staged UrsaOS background, bundled Unicode font
  and a minimal centered menu
- Live setup applies the selected locale and keyboard before the greeter starts
- Recovery, speech and hardware tools are grouped under advanced options
- **Standard product ISO (Plasma):** build with
  `sudo ./scripts/build-iso.sh plasma`
  - Delta: `archiso/plasma/`
  - Packages: `ursaos-desktop-plasma` (pulls theme, Kara, BearHub, BearWave),
    SDDM autologin for ephemeral live user `ursa`
- **Final Beta 2 ISO (Niri + DMS):** `sudo ./scripts/build-iso.sh`
  - Packages: `ursaos-base` + `ursaos-desktop-niri` + DMS integrations
  - greetd `initial_session` autostarts `ursaos-niri-session`
- The build always composes a local working copy and never mutates either
  checked-in profile permanently
- Ephemeral user `ursa`, created by `ursaos-live-setup.service`
- Live networking uses NetworkManager (releng networkd/iwd service links are disabled)
- Desktop launcher: **Install UrsaOS** / **UrsaOS installieren** (live-only on Plasma)
- Recovery entries use `ursaos_console=1` to keep a root console without greeter
- Live offline repo staged at build time: `/srv/ursaos/repo/`
- Helpers: `ursaos-install` (Calamares), `ursaos-install-advanced` (archinstall)
- archinstall profile/config: `/usr/share/ursaos/archinstall/` (from `configs/archinstall/`)

`scripts/build-iso.sh` injects a host `[ursaos]` repo into `pacman.conf` for
mkarchiso, stages `/srv/ursaos/repo`, then cleans the staged files and the
temporary host-repo block from the working tree.

When rebasing onto a newer archiso release, diff against the host’s releng
profile and re-apply branding.

See also [`docs/desktop-plasma-iso.md`](../docs/desktop-plasma-iso.md) and
[`docs/build.md`](../docs/build.md).
