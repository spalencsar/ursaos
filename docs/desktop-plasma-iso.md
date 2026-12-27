# UrsaOS Plasma ISO

This document describes the legacy Plasma ISO build used for Beta 3 and
maintenance. Taiga is the sole active development line. There will be no later
Beta release with KDE Plasma. Niri + DMS has been retired; its old profile and
package sources remain archive material and are not build targets.

## Product and source layout

The last Plasma Beta uses SDDM, UrsaOS Aurora, BearHub and BearWave.
The source of the desktop and ISO-specific settings is:

```text
packages/pkgbuilds/ursaos-desktop-plasma/
packages/pkgbuilds/ursaos-plasma-theme/
packages/pkgbuilds/ursaos-kara/
archiso/plasma/
```

`archiso/profile/` is the inherited base profile. The ISO build copies it to a
temporary local directory, applies `archiso/plasma/`, removes the retired
Niri/DMS packages and live session files, then runs `mkarchiso`. The checked-in
base is not a supported edition and is never built directly.

The Plasma delta controls:

- `packages.remove` and `packages.add` for the live package set
- `files.remove` for greetd and Niri/DMS live configuration
- Plasma live SDDM autologin and the live-only installer launcher
- the ISO name and application description

The installed target keeps the tested live Plasma filesystem. Calamares runs
`prepare-target` before initcpio and `finalize-target` before unmounting. Those
steps remove live-only state, restore regular and optional LTS kernels with
block writes, configure installed SDDM, and remove installer packages.

## Build

Build packages as the normal user, then build the ISO with root privileges:

```bash
./scripts/build-package.sh all
./scripts/validate-profile.sh
sudo ./scripts/build-iso.sh plasma
```

Build legacy Plasma explicitly with `sudo ./scripts/build-iso.sh plasma`.
The no-argument build now selects the Taiga installer profile. A Plasma
maintenance build does not create a new Beta release.
The default work directory is `/var/tmp/ursaos-iso-work` and must be on local
storage, not NFS or CIFS.

For a complete custom-package rebuild before ISO creation:

```bash
sudo URSAOS_REBUILD_PKG=1 ./scripts/build-iso.sh
```

Output and checksum files are written to `out/`. An ISO build or package build
does not publish the package repository or release the ISO.

## Validation

`./scripts/validate-profile.sh` composes the legacy Plasma profile in a temporary
directory and checks the resulting package list, SDDM session, boot menu,
branding boundaries, Calamares order and repository selection. It also checks
that retired Niri/DMS packages do not appear in the final profile.

Before a new ISO is treated as release ready, test at least:

1. UEFI GRUB branding, German and English entries, and Safe console recovery.
2. Live SDDM login to Plasma as the temporary `ursa` user.
3. Kitty, Firefox, Dolphin, Kate, Ark, Spectacle, Gwenview and Okular.
4. Elisa, Discover, BearHub and BearWave.
5. UrsaOS Aurora settings, icons, Kara panel widget and keyboard layout.
6. NetworkManager connectivity and Calamares startup.
7. Btrfs installation, reboot without the ISO, and installed SDDM login.
8. Removal of live autologin, installer packages and archiso state from the target.
9. Regular and optional LTS kernel readability with `grub-fstest` after installer changes.

Record the date and evidence in `Memory.md`. A successful profile or package
check does not establish that the ISO install path passed.

## Historical artifact

`ursaos-2026.08.02-x86_64.iso` was a Niri + DMS Beta 1 candidate. Its old test
record is kept in `docs/build.md` and `docs/install.md` for release history. It
is not a current UrsaOS product image.
