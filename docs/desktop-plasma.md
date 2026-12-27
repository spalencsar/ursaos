# UrsaOS · Plasma

Desktop used by the last public Plasma Beta (Beta 3). Taiga is now the sole
active development line; there will be no later Beta release with KDE Plasma.
This page documents the existing Plasma stack for maintenance.

Build and ISO delta details live in
[`desktop-plasma-iso.md`](desktop-plasma-iso.md). Historical Niri notes remain
in [`desktop-niri.md`](desktop-niri.md).

## Stack

| Component | Package / role |
|-----------|----------------|
| Desktop | `ursaos-desktop-plasma` (depends on `plasma-meta` and curated apps) |
| Display manager | SDDM with the UrsaOS Qt 6 greeter theme (`kwin_wayland`) |
| Look | **UrsaOS Aurora** — `ursaos-plasma-theme` (Sweet-based Plasma style, stock BonaFides-Rounded-Dark-Aurorae-6 decoration, Kvantum, Layan-border cursors), `UrsaOS` color scheme, wallpaper package `UrsaOS` |
| Panel | Kickoff, spacer, **Kara** workspace pager (`ursaos-kara`), icon tasks |
| Icons | BeautySolar (`ursaos-icons-beautysolar`); Papirus as fallback for named icons |
| Terminal | Kitty (not Konsole) |
| Shell | Fish + Starship + Bat + `pkgfile` command-not-found (via `ursaos-base`) |
| Browser | Firefox |
| Files | Dolphin + plugins, KIO admin/extras |
| Media / docs | Elisa, Gwenview, Okular, Spectacle, Ark, Kate |
| Software | Discover, Flatpak; **BearHub** (`ursaos-bearhub`, source-built) |
| Radio | **BearWave** (`ursaos-bearwave`, upstream Qt 6 app, source-built) |
| Network / audio / BT | Plasma NM / PA, PipeWire, BlueZ stack |
| Identity | `ursaos-base`, `ursaos-keyring` |

Hard dependencies of `ursaos-desktop-plasma` include both Bear apps so a
standard Plasma install always has them in the application menu.

## Look and defaults

New users get the fixed **UrsaOS Aurora** look on first login
(`ursaos-apply-plasma-look`, panel via `ursaos-apply-plasma-panel`, wallpaper
via `ursaos-apply-plasma-wallpaper`). Opt out of automatic look application:

```bash
mkdir -p ~/.config/ursaos
touch ~/.config/ursaos/keep-plasma-theme
```

The greeter and desktop use the branded wallpaper
`ursaos_greet_three` / wallpaper package id `UrsaOS`.

## Install

The Plasma live ISO starts Plasma automatically as the temporary user `ursa`
(SDDM autologin on the live medium only). Install the tested live system:

```bash
ursaos-install
```

Calamares copies the running Plasma squashfs. It does not re-download the
desktop from Arch mirrors. After reboot, SDDM presents the created user and
starts a Plasma Wayland session.

Guided defaults (filesystem, kernels, snapshots, Paru) match
[`install.md`](install.md). Keyboard layout from Calamares is written for
Plasma/KWin (`kxkbrc`) as well as the X11 fallback.

Live-only **UrsaOS installieren** launcher is removed from the target user and
`/etc/skel` during finalization.

## Included Bear apps

| Package | Upstream | Role on Plasma |
|---------|----------|----------------|
| `ursaos-bearhub` | [spalencsar/bearhub](https://github.com/spalencsar/bearhub) tag `0.10.8-bearhub.1` | Graphical package hub; AUR backend only with explicit Paru opt-in |
| `ursaos-bearwave` | [spalencsar/bearwave](https://github.com/spalencsar/bearwave) tag `v1.3.0` | Internet radio (Qt 6 multi-desktop UI) |

Both are published on the signed repository
`https://repo.ursaos.dev/x86_64` and staged into the Plasma live image.

## Rebuild

```bash
./scripts/build-package.sh ursaos-plasma-theme ursaos-kara ursaos-desktop-plasma
# or full set:
./scripts/build-package.sh all
sudo ./scripts/build-iso.sh plasma
```

Publish updated packages:

```bash
./scripts/publish-repo.sh
```

## Related docs

- [`install.md`](install.md) — live boot and Calamares
- [`build.md`](build.md) — packages, ISO, repository publish
- [`desktop-plasma-iso.md`](desktop-plasma-iso.md) — Plasma archiso delta and test matrix
- [`updates.md`](updates.md) — system updates via `ursaos-update`
