<p align="center">
  <img src="packages/pkgbuilds/ursaos-desktop-niri/artwork/ursaos-logo.png" width="160" alt="UrsaOS logo">
</p>

<h1 align="center">UrsaOS</h1>

<p align="center">
  An Arch Linux–based rolling distribution built around Niri and Dank Material Shell.
</p>

<p align="center">
  <a href="https://github.com/spalencsar/ursaos/releases"><img alt="GitHub release" src="https://img.shields.io/github/v/release/spalencsar/ursaos?include_prereleases&sort=semver"></a>
  <a href="LICENSE"><img alt="License GPL-3.0-or-later" src="https://img.shields.io/badge/license-GPL--3.0--or--later-663399"></a>
  <img alt="Platform x86-64 UEFI" src="https://img.shields.io/badge/platform-x86__64%20UEFI-1597a5">
  <img alt="Desktop Niri and DMS" src="https://img.shields.io/badge/desktop-Niri%20%2B%20DMS-1b9aaa">
</p>

<p align="center">
  <a href="https://sourceforge.net/projects/ursaos/files/v0.1.0-beta.1/"><strong>Download</strong></a>
  · <a href="docs/install.md">Installation</a>
  · <a href="docs/desktop-niri.md">Desktop</a>
  · <a href="SUPPORT.md">Support</a>
  · <a href="CONTRIBUTING.md">Contribute</a>
</p>

> [!IMPORTANT]
> **v0.1.0-beta.2 is the current prerelease.** UrsaOS is ready for broader
> testing, but it is not yet a stable production distribution. ISO images are
> hosted on SourceForge because the current image exceeds GitHub's per-asset
> size limit.

UrsaOS combines a graphical Try & Install live system with curated desktop
defaults, a signed package repository and an offline-capable Calamares
installation.

![UrsaOS desktop with the DMS overview](assets/ursaos_screen_dms.jpg)

## Why UrsaOS?

UrsaOS keeps Arch's rolling package base and familiar tooling while providing
a complete, preconfigured desktop:

- **Niri + DMS** as one focused Wayland desktop experience
- graphical **Try & Install** ISO with German and English live sessions
- **Calamares live-copy installation** that does not require a network
  connection
- **Btrfs** with an optimized subvolume layout and optional snapshots
- signed UrsaOS package updates through `repo.ursaos.dev`
- carefully selected defaults without hiding the underlying Arch system

UrsaOS is not a fork of the Arch package tree and does not carry a complete
offline Arch mirror. The tested live filesystem itself is the installation
payload.

## Desktop at a glance

| Area | UrsaOS default |
|------|----------------|
| Base | Arch Linux, rolling release, systemd and Pacman |
| Desktop | Niri + Dank Material Shell |
| Login | DankGreeter with `tuigreet`/`agreety` recovery |
| Terminal | Kitty |
| Shell | Fish with Fastfetch, Starship and `pkgfile` command suggestions |
| Files | Nautilus with archive, MTP and SMB integration |
| Icons | Papirus-Dark; BeautySolar is included as an alternative |
| Software | Arch repositories and Flatpak; Paru/AUR is optional |
| Updates | notification-only checks; installation remains user initiated |

Interactive Fish sessions show a branded UrsaOS system overview. The `cat`
abbreviation expands to `bat --style header,snip,changes` without replacing
the system's `/usr/bin/cat`.

## Screenshots

<table>
  <tr>
    <td><img src="assets/ursaos_screen_greeter.jpg" alt="UrsaOS DankGreeter login screen"></td>
    <td><img src="assets/ursaos_screen_dms.jpg" alt="Dank Material Shell overview on UrsaOS"></td>
  </tr>
  <tr>
    <td align="center">DankGreeter login</td>
    <td align="center">DMS overview</td>
  </tr>
  <tr>
    <td><img src="assets/ursaos_screen_system.jpg" alt="DMS settings with UrsaOS branding"></td>
    <td><img src="assets/ursaos_screen_weather.jpg" alt="DMS weather dashboard on UrsaOS"></td>
  </tr>
  <tr>
    <td align="center">UrsaOS system branding</td>
    <td align="center">Weather dashboard</td>
  </tr>
</table>

## System requirements

- x86_64 processor
- **UEFI firmware** and a GPT-capable installation target
- at least **2 GiB RAM**
- at least **12 GiB free storage**
- graphics hardware capable of running a modern Wayland desktop

Legacy BIOS/CSM installation is intentionally not supported. UrsaOS targets
modern Wayland-capable systems and keeps one maintainable boot and install
path.

## Try and install

Download the current image and matching checksum from the
**[UrsaOS SourceForge files page](https://sourceforge.net/projects/ursaos/files/v0.1.0-beta.2/)**.
Release notes, tags and the checksum attachment remain available on the
**[GitHub Releases page](https://github.com/spalencsar/ursaos/releases/tag/v0.1.0-beta.2)**.
Verify the download before writing it to a USB drive:

```bash
sha256sum -c ursaos-*.iso.sha256
```

Booting the ISO opens a deliberately text-based, firmware-compatible GRUB
menu with two primary choices:

- **UrsaOS starten — Deutsch**
- **Start UrsaOS — English**

The selected language also configures the live keyboard layout before the
Niri session starts. Console recovery and hardware utilities remain grouped
under **Advanced options / Erweiterte Optionen**.

The live desktop runs as the temporary user `ursa`. Explore the complete
desktop first, then start **Install UrsaOS** from the application launcher:

```bash
ursaos-install
```

Calamares copies the running live system to disk. The normal installation
therefore remains available without an internet connection.

### Installer choices

| Choice | Default | Notes |
|--------|---------|-------|
| Filesystem | Btrfs | Creates `@`, `@home`, `@cache` and `@log` subvolumes |
| Snapshots | Snapper | Timeshift or no snapshot manager can be selected instead |
| Kernels | Linux + Linux LTS | LTS is offered as a recommended additional kernel |
| BearHub | Recommended | Graphical package manager; removable after installation |
| Paru / AUR | Disabled | Explicit opt-in; retains `base-devel` and enables AUR checks |

For expert users, `ursaos-install-advanced` keeps Archinstall available as an
online fallback. It is not the primary or recommended installation path.

Detailed guides: [installation](docs/install.md),
[Niri/DMS desktop](docs/desktop-niri.md) and [updates](docs/updates.md).

## Included UrsaOS components

- `ursaos-base` — identity, Pacman configuration and shared CLI defaults
- `ursaos-desktop-niri` — Niri session, desktop defaults and greeter stack
- `ursaos-dms-shell` — DMS packaged with focused UrsaOS integrations
- `ursaos-installer` — Calamares configuration and target cleanup
- `ursaos-keyring` — package-repository trust
- `ursaos-update` — manual updater and notification-only update checks
- `ursaos-dsearch` and `ursaos-dankcalendar` — optional DMS integrations
- `ursaos-bearhub` — optional graphical package manager
- `ursaos-bearwave` — optional UrsaOS/Niri presentation of BearWave
- `ursaos-paru` — optional AUR helper
- `ursaos-icons-beautysolar` — optional icon-theme alternative

Official UrsaOS packages are distributed through the signed repository at
`https://repo.ursaos.dev/x86_64`. Package signatures are mandatory. Flatpak is
installed by default; AUR packages remain unsupported, user-maintained
third-party software and are never installed automatically by UrsaOS.

## Updates

UrsaOS periodically checks for repository updates and displays a desktop
notification when updates are available. It never installs them silently.
Start **Update UrsaOS** from the application launcher or run:

```bash
ursaos-update
```

The update uses one complete `pacman -Syu` transaction and requires normal
sudo authentication. AUR checks occur only after the separate Paru/AUR opt-in
during installation or an explicitly requested one-shot check.

<details>
<summary><strong>Build from source</strong></summary>

<br>

On an up-to-date Arch Linux build host:

```bash
sudo pacman -Syu --needed archiso git base-devel pacman-contrib cargo go \
  extra-cmake-modules libglvnd ninja python python-build python-installer \
  python-setuptools python-wheel qt6-tools qt6-translations \
  kcoreaddons kcrash kpmcore libpwquality qt6-declarative qt6-svg yaml-cpp

./scripts/validate-profile.sh
./scripts/build-package.sh all
sudo rm -rf /var/tmp/ursaos-iso-work
sudo ./scripts/build-iso.sh
```

The ISO is written below `out/` together with its `.sha256` file. The
mkarchiso work tree must remain on a local filesystem, not NFS or CIFS. See
[docs/build.md](docs/build.md) for the complete build and validation workflow.

</details>

## Project status

The current public prerelease is
[v0.1.0-beta.2](https://github.com/spalencsar/ursaos/releases/tag/v0.1.0-beta.2).
Its ISO and matching checksum are hosted in the
[SourceForge Beta 2 folder](https://sourceforge.net/projects/ursaos/files/v0.1.0-beta.2/).
UrsaOS now follows a UEFI-only Niri+DMS product line with DankGreeter, the
signed package repository, installer component choices and expanded desktop
integration.

Every release candidate must pass the complete
[release checklist](RELEASE_CHECKLIST.md) as one coherent artifact: live boot,
clean Calamares installation, reboot, login, desktop startup and package
update.

Known scope boundaries:

- no legacy BIOS/CSM installation
- no stable-release or production-support guarantee yet
- AUR software is outside Arch and UrsaOS support
- hardware-specific Wayland and driver issues may still require investigation

See [CHANGELOG.md](CHANGELOG.md) for release changes and
[docs/roadmap.md](docs/roadmap.md) for planned work.

## Contributing and support

- [CONTRIBUTING.md](CONTRIBUTING.md) — development workflow and required tests
- [SUPPORT.md](SUPPORT.md) — support scope and useful bug reports
- [SECURITY.md](SECURITY.md) — private vulnerability reporting
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) — participation standards
- [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) — release gates

The name comes from Latin *ursa* (bear) and connects UrsaOS to the independent
[BearWave](https://github.com/spalencsar/bearwave) and
[BearHub](https://github.com/spalencsar/bearhub) projects without reusing their
application names for the distribution.

## License

Original UrsaOS material is licensed under
[GPL-3.0-or-later](LICENSE). Upstream software retains its own license; see
[LICENSING.md](LICENSING.md) for the distinction between repository material
and packaged third-party projects.
