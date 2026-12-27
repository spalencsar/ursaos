<p align="center">
  <img src="packages/pkgbuilds/ursaos-desktop-plasma/ursaos-logo.png" width="160" alt="UrsaOS logo">
</p>

<h1 align="center">UrsaOS</h1>

<p align="center">
  An Arch Linux–based rolling distribution — last public Beta: <strong>Plasma (Beta 3)</strong> · active development: <strong>Hyprland (Taiga · Pre-Alpha)</strong>.
</p>

<p align="center">
  <a href="https://github.com/spalencsar/ursaos/releases"><img alt="GitHub release" src="https://img.shields.io/github/v/release/spalencsar/ursaos?include_prereleases&sort=semver"></a>
  <a href="LICENSE"><img alt="License GPL-3.0-or-later" src="https://img.shields.io/badge/license-GPL--3.0--or--later-663399"></a>
  <img alt="Platform x86-64 UEFI" src="https://img.shields.io/badge/platform-x86__64%20UEFI-1597a5">
  <img alt="Last public ISO Plasma Beta 3" src="https://img.shields.io/badge/last%20ISO-Beta%203%20(Plasma)-3daee9">
  <img alt="Pre-Alpha Taiga" src="https://img.shields.io/badge/Pre--Alpha-Hyprland%20Taiga-5db89e">
</p>

<p align="center">
  <a href="https://sourceforge.net/projects/ursaos/files/v0.1.0-beta.3/"><strong>Download (Beta 3 · Plasma)</strong></a>
  · <a href="docs/desktop-hyprland.md">Taiga (Pre-Alpha)</a>
  · <a href="docs/install.md">Installation</a>
  · <a href="docs/desktop-plasma.md">Plasma</a>
  · <a href="SUPPORT.md">Support</a>
  · <a href="CONTRIBUTING.md">Contribute</a>
</p>

> [!IMPORTANT]
> **v0.1.0-beta.3 (Plasma)** remains the **last downloadable public Beta ISO**
> on [SourceForge](https://sourceforge.net/projects/ursaos/files/v0.1.0-beta.3/)
> and `repo.ursaos.dev`. There will be no later Beta release with KDE Plasma.
>
> Active development is focused on **UrsaOS `Taiga` (Hyprland + Quickshell)**.
> Taiga is Pre-Alpha with no public ISO yet and is intended to replace Plasma.
> See [`docs/desktop-hyprland.md`](docs/desktop-hyprland.md) for current details.
> UrsaOS is not yet a stable production distribution.

The last public Plasma Beta uses a graphical Try & Install live system and
Calamares. Taiga is being developed with a direct console installer that
starts at ISO boot, uses the ISO payload offline and offers optional LUKS2.

![UrsaOS Taiga Pre-Alpha Desktop](screens/ursaos_taiga_desktop.png)

## Last public Beta and active development

| Track | Status | Desktop | Highlights |
|-------|--------|---------|------------|
| **v0.1.0-beta.3** | **Last public Beta ISO** | Plasma (`ursaos-desktop-plasma`) | SDDM, UrsaOS Aurora, Dolphin, BearHub and BearWave. Maintenance only, no later Plasma Beta |
| **UrsaOS `Taiga`** | **Pre-Alpha, no ISO yet** | Hyprland + Quickshell (`ursaos-desktop-hyprland`) | Active development and intended successor to Plasma, with native `ursaos-files`, Store, Snapshots, Agenten and cross-workspace overview |

## Why UrsaOS?

UrsaOS keeps Arch's rolling package base and familiar tooling while providing
a complete, preconfigured desktop:

- Last public Beta 3 uses **Plasma** and the fixed **UrsaOS Aurora** look
- Taiga is the sole active desktop development line and is intended to replace Plasma
- No later Beta will ship KDE Plasma; Taiga has no public ISO yet
- a direct Taiga console installer prototype with German and English prompts
- an offline-capable ISO payload; Plasma Beta 3 uses Calamares live-copy
  connection
- **Btrfs** with an optimized subvolume layout and optional snapshots
- **BearHub** and **BearWave** as source-built UrsaOS packages for the legacy
  Plasma stack; neither is part of Taiga automatic installation
- Paru/AUR enabled by default on Taiga; AUR packages remain user initiated
- signed UrsaOS package updates through `repo.ursaos.dev`
- carefully selected defaults without hiding the underlying Arch system

UrsaOS is not a fork of the Arch package tree and does not carry a complete
offline Arch mirror. The tested live filesystem itself is the installation
payload.

## Desktop at a glance

| Area | Last public Beta 3 (Plasma) |
|------|-------------------------|
| Base | Arch Linux, rolling release, systemd and Pacman |
| Desktop | Plasma (`ursaos-desktop-plasma`) |
| Login | SDDM with UrsaOS Qt 6 greeter |
| Look | UrsaOS Aurora (theme, decoration, Kvantum, cursors, BeautySolar icons) |
| Terminal | Kitty |
| Shell | Fish with Fastfetch, Starship and `pkgfile` command suggestions |
| Files | Dolphin |
| Software | Arch repositories, Flatpak, **BearHub**; Paru/AUR optional |
| Radio | **BearWave** (Qt 6) |
| Updates | notification-only checks; installation remains user initiated |

Interactive Fish sessions show a branded UrsaOS system overview. The `cat`
abbreviation expands to `bat --style header,snip,changes` without replacing
the system's `/usr/bin/cat`.

## Active development: Taiga

Taiga is UrsaOS's sole active development line, built around Hyprland and
Quickshell. It is intended to replace Plasma. Taiga remains Pre-Alpha and has
no public ISO yet; work continues on its desktop, package set, boot and
installation path. Plasma Beta 3 remains the last public Plasma Beta, with
maintenance builds available for existing users. Niri and DMS sources remain
archival material.

## Screenshots — UrsaOS `Taiga` (Pre-Alpha)

<table>
  <tr>
    <td><img src="screens/ursaos_taiga_files_kitty.png" alt="UrsaOS Files and Kitty side-by-side"></td>
    <td><img src="screens/ursaos_taiga_overview.png" alt="Cross-workspace Super+Tab overview"></td>
  </tr>
  <tr>
    <td align="center"><code>ursaos-files</code> (dual-pane + Netzwerk) &amp; clean Kitty</td>
    <td align="center"><code>Super+Tab</code> cross-workspace overview</td>
  </tr>
  <tr>
    <td><img src="screens/ursaos_taiga_store.png" alt="UrsaOS Store (Pacman, AUR, Flatpak)"></td>
    <td><img src="screens/ursaos_taiga_snapshots.png" alt="UrsaOS Snapshots (Snapper + Limine)"></td>
  </tr>
  <tr>
    <td align="center">Native Store (Pacman · AUR · Flatpak · Installed)</td>
    <td align="center">Snapshots (Snapper + Limine OverlayFS)</td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="screens/ursaos_taiga_agents.png" width="70%" alt="UrsaOS Agents hub (AI CLIs, Desktop apps, Ollama)"></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><code>Agenten</code> — AI CLIs, Desktop/Web apps &amp; local Ollama models</td>
  </tr>
</table>

<details>
<summary><strong>Screenshots — v0.1.0-beta.3 (last public Plasma ISO)</strong></summary>

<br>

<table>
  <tr>
    <td><img src="screens/ursaos_plasma_desktop_greeter.png" alt="UrsaOS SDDM greeter"></td>
    <td><img src="screens/ursaos_plasma_desktop_live.png" alt="UrsaOS Plasma live desktop"></td>
  </tr>
  <tr>
    <td align="center">SDDM login with UrsaOS branding</td>
    <td align="center">Live desktop (Plasma Wayland)</td>
  </tr>
  <tr>
    <td><img src="screens/ursaos_plasma_desktop_kitty.png" alt="Kitty terminal with Fastfetch"></td>
    <td><img src="screens/ursaos_plasma_desktop_info.png" alt="System settings showing UrsaOS"></td>
  </tr>
  <tr>
    <td align="center">Kitty + Fastfetch system overview</td>
    <td align="center">System settings — Über dieses System</td>
  </tr>
</table>

</details>

## System requirements

- x86_64 processor
- **UEFI firmware** and a GPT-capable installation target
- at least **2 GiB RAM**
- at least **12 GiB free storage**
- graphics hardware capable of running a modern Wayland desktop

Legacy BIOS/CSM installation is intentionally not supported. UrsaOS targets
modern Wayland-capable systems and keeps one maintainable boot and install
path.

## Plasma Beta 3: Try and install

Download the current public image and matching checksum from the
**[UrsaOS SourceForge files page](https://sourceforge.net/projects/ursaos/files/v0.1.0-beta.3/)**.
Release notes, tags and the checksum attachment remain available on the
**[GitHub Releases page](https://github.com/spalencsar/ursaos/releases/tag/v0.1.0-beta.3)**.
Verify the download before writing it to a USB drive:

```bash
sha256sum -c ursaos-*.iso.sha256
```

Booting the ISO opens a deliberately text-based, firmware-compatible GRUB
menu with two primary choices:

- **UrsaOS starten — Deutsch**
- **Start UrsaOS — English**

The selected language also configures the live keyboard layout. Console
recovery and hardware utilities remain grouped under **Advanced options /
Erweiterte Optionen**.

The live desktop runs as the temporary user `ursa`. Explore the complete
desktop first, then start **Install UrsaOS**:

```bash
ursaos-install
```

Calamares copies the running Plasma Beta 3 live system to disk, so this
existing image remains installable without an internet connection. Taiga's
planned direct installer is described in [docs/install-taiga.md](docs/install-taiga.md).

### Installer choices

| Choice | Default | Notes |
|--------|---------|-------|
| Filesystem | Btrfs | Creates `@`, `@home`, `@cache` and `@log` subvolumes |
| Snapshots | Snapper | Timeshift or no snapshot manager can be selected instead |
| Kernels | Linux + Linux LTS | LTS is offered as a recommended additional kernel |
| BearHub | Recommended / standard | Graphical package manager on Plasma |
| Paru / AUR | Disabled | Explicit opt-in; retains `base-devel` and enables AUR checks |

For expert users, `ursaos-install-advanced` keeps Archinstall available as an
online fallback. It is not the primary or recommended installation path.

Detailed guides: [installation](docs/install.md),
[Taiga desktop](docs/desktop-hyprland.md),
[legacy Plasma maintenance](docs/desktop-plasma-iso.md) and
[updates](docs/updates.md).

## Included UrsaOS components

- `ursaos-base` — identity, Pacman configuration and shared CLI defaults
- `ursaos-desktop-plasma` — last public Beta 3 desktop, maintenance only
- `ursaos-plasma-theme` — UrsaOS Aurora look (style, decoration, Kvantum, cursors)
- `ursaos-kara` — workspace pager plasmoid
- `ursaos-installer` — legacy Plasma Calamares configuration and target cleanup
- `ursaos-keyring` — package-repository trust
- `ursaos-update` — manual updater and notification-only update checks
- `ursaos-bearhub` — graphical package manager in the Plasma Beta 3 stack (source-built, e.g. 0.10.8)
- `ursaos-bearwave` — internet radio (source-built, 1.3.2)
- `ursaos-desktop-hyprland` — **Taiga Pre-Alpha** Hyprland + Quickshell desktop (`0.1.0-85`)
- `ursaos-taiga-boot` — paketierte Limine-, Snapper- und OverlayFS-Integration
- `ursaos-taiga-installer` — direkter Taiga Konsolen-Installer (ISO- und VM-Test ausstehend)
- `ursaos-files` — **Taiga Pre-Alpha** native 2-column file manager (`0.2.0-3`, dual-pane + Netzwerk)
- `ursaos-icons-beautysolar` — icon theme in the Plasma Beta 3 stack
- `ursaos-paru` — AUR helper installed by default on Taiga; optional on Plasma Beta 3
- `ursaos-desktop-niri` / `ursaos-dms-shell` / DMS integrations — retired archival sources, not built or shipped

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
sudo authentication. Taiga enables AUR checks by default; Plasma Beta 3 enables
them only after Paru/AUR opt-in. A one-shot manual check remains available.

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
sudo ./scripts/build-iso.sh taiga
```

The ISO is written below `out/` together with its `.sha256` file. The
mkarchiso work tree must remain on a local filesystem, not NFS or CIFS. See
[docs/build.md](docs/build.md) for the complete build and validation workflow.
Publish signed packages with `./scripts/publish-repo.sh`.

</details>

## Project status

The current public prerelease ISO is
[v0.1.0-beta.3](https://github.com/spalencsar/ursaos/releases/tag/v0.1.0-beta.3)
(Plasma). Its ISO and matching checksum are hosted in the
[SourceForge Beta 3 folder](https://sourceforge.net/projects/ursaos/files/v0.1.0-beta.3/).

Taiga is the sole active development line. Its Hyprland + Quickshell desktop,
direct installer and ISO profile have in-tree sources; the ISO build and full
installation have not yet passed. The existing Plasma Beta 3 package stack is
maintained for current users. See [docs/roadmap.md](docs/roadmap.md).

Every release candidate must pass the complete
[release checklist](RELEASE_CHECKLIST.md) as one coherent artifact: ISO boot,
the matching edition's installation, reboot, login, desktop startup and
package update. Taiga's direct installation remains untested.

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

Unless stated otherwise, original UrsaOS material is
[GPL-3.0-or-later](LICENSE). Third-party components keep their own licenses;
see [LICENSING.md](LICENSING.md).
