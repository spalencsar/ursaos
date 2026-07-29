# UrsaOS

**UrsaOS** is an Arch Linux–based distribution.  
The name comes from Latin *ursa* (bear) — part of the Bear product family
(e.g. [BearWave](https://github.com/spalencsar/bearwave) and
[BearHub](https://github.com/spalencsar/bearhub)), without colliding with those
app names.

![UrsaOS desktop with the DMS overview](assets/screen4.png)

| Field        | Value    |
|--------------|----------|
| Pretty name  | UrsaOS   |
| ID           | `ursaos` |
| Base         | Arch Linux |
| Desktop      | **Niri + DMS** (edition) |
| CLI shell    | **Fish + Starship + Bat** with `pkgfile` command-not-found suggestions |
| Live         | **Try & Install** with Niri + DMS |
| Install      | **Calamares** copies the tested live system; no network required during the normal install |
| Filesystem   | **Btrfs** by default (`@`, `@home`, `@cache`, `@log`) |
| Snapshots    | Snapper (default), Timeshift, or none |

## Goals

- Rolling-release system on Arch foundations
- Own branding and packages (`ursaos-base`, `ursaos-keyring`, `ursaos-desktop-niri`, `ursaos-update`)
- Flatpak plus source-built Yay and Paru helpers for optional user-managed software
- Preinstalled BearHub graphical package manager, maintained as a pinned UrsaOS package
- Kitty terminal with Fish, branded Starship, command-not-found and Bat defaults
- Curated everyday desktop apps for files, archives, images, PDFs and media
- Bluetooth support through BlueZ and the DMS controls
- Graphical Try & Install ISO via **archiso**
- Graphical installation (`ursaos-install` / Calamares)
- Btrfs by default with Snapper, Timeshift, or no snapshot manager
- Advanced online fallback (`ursaos-install-advanced` / archinstall)

## Screenshots

<table>
  <tr>
    <td><img src="assets/screen1.png" alt="UrsaOS login screen"></td>
    <td><img src="assets/screen2.png" alt="DMS application launcher on UrsaOS"></td>
    <td><img src="assets/screen3.png" alt="DMS settings with UrsaOS branding"></td>
  </tr>
  <tr>
    <td align="center">Login</td>
    <td align="center">Application launcher</td>
    <td align="center">UrsaOS branding</td>
  </tr>
</table>

## Repository layout

```
.
├── archiso/           # Live ISO profile
├── branding/          # os-release, issue, …
├── configs/archinstall/ # advanced fallback
├── docs/
├── packages/
│   ├── pkgbuilds/     # base, desktop, updater, installer and AUR-helper packages
│   └── repo/          # built ursaos-*.pkg.tar.zst only
└── scripts/
```

## Quick start

```bash
sudo pacman -Syu --needed archiso git base-devel pacman-contrib cargo go \
  extra-cmake-modules libglvnd ninja python python-build python-installer \
  python-setuptools python-wheel qt6-tools qt6-translations \
  kcoreaddons kcrash kpmcore libpwquality qt6-declarative qt6-svg yaml-cpp

./scripts/build-package.sh all
sudo ./scripts/build-iso.sh
```

### Try and optionally install

The default boot entry opens the complete UrsaOS Niri+DMS desktop as the
ephemeral user `ursa`. Open **Install UrsaOS** from the application launcher
only when you want to install it. Calamares installs this tested live system;
an Arch mirror and network connection are not required for the normal
installation. Automatic partitioning creates Btrfs subvolumes and the
installer offers Snapper, Timeshift, or no snapshot manager.

The branded boot menu first offers **UrsaOS starten — Deutsch** and
**Start UrsaOS — English**. The choice configures both the live desktop
language and keyboard layout before Niri starts. Recovery and hardware tools
are grouped under **Erweiterte Optionen**.

```bash
ursaos-install
```

If graphics cannot start, open **Erweiterte Optionen** and choose the safe console.

See [`docs/install.md`](docs/install.md) and [`docs/desktop-niri.md`](docs/desktop-niri.md).

### Updates after installation

UrsaOS checks periodically for repository and optional AUR updates and shows a
desktop notification when updates are available. Updates are never installed
automatically. Start **Update UrsaOS** from the application launcher or run
`ursaos-update`; the normal sudo password is still required. See
[`docs/updates.md`](docs/updates.md).

Official UrsaOS packages are delivered from the signed repository at
`https://repo.ursaos.dev/x86_64`. The `ursaos-keyring` package installs the
dedicated repository key; package signatures are mandatory.

Flatpak, Yay and Paru are available after installation. Yay and Paru remain
manual tools: UrsaOS does not install AUR software automatically and AUR
packages are still user-maintained, unsupported third-party builds.

## Contributing and support

- [`CONTRIBUTING.md`](CONTRIBUTING.md) — development workflow and required tests
- [`SUPPORT.md`](SUPPORT.md) — useful bug reports and support scope
- [`SECURITY.md`](SECURITY.md) — private vulnerability reporting
- [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) — participation standards
- [`CHANGELOG.md`](CHANGELOG.md) — notable changes by release
- [`RELEASE_CHECKLIST.md`](RELEASE_CHECKLIST.md) — ISO validation and publication gates

## Status

UrsaOS remains in early development. The current public development preview is
[v0.1.0-alpha.2](https://github.com/spalencsar/ursaos/releases/tag/v0.1.0-alpha.2).
It fixes the installed-system Pacman keyring and protects ISO builds against a
stale or ABI-incomplete Calamares package. The release ISO boots through both
UEFI GRUB and BIOS Syslinux. The Calamares UEFI path and the BIOS/MBR install
path have been validated through reboot, tuigreet login and the branded
Niri+DMS desktop during development testing. This preview is not intended for
production systems.

## License

Original UrsaOS material is available under
[GPL-3.0-or-later](LICENSE).
Upstream software retains its own license; see
[`LICENSING.md`](LICENSING.md) for the package and third-party distinction.
