# Building UrsaOS

## Host requirements

- Arch Linux or an Arch-based host
- network access while resolving and building packages
- root access for `mkarchiso`
- a local ISO work directory; do not build the Archiso work tree on NFS/CIFS

```bash
sudo pacman -Syu --needed archiso git base-devel pacman-contrib cargo go \
  extra-cmake-modules libglvnd ninja python python-build python-installer \
  python-setuptools python-wheel qt6-tools qt6-translations \
  kcoreaddons kcrash kpmcore libpwquality qt6-declarative qt6-svg yaml-cpp
```

## Build model

**Plasma is the permanent product line** (Beta 3+). Arch packages are installed
into the live squashfs at ISO build time; Calamares later copies that tested
filesystem to disk and removes live-only state.

```bash
sudo ./scripts/build-iso.sh plasma
```

The checked-in `archiso/plasma/` directory is the permanent Plasma edition
delta. The build composes it with the shared profile in a local temporary
working copy; it does not change the Niri source profile. Design and test
details are documented in [`desktop-plasma-iso.md`](desktop-plasma-iso.md) and
the product desktop page [`desktop-plasma.md`](desktop-plasma.md).

The no-argument command still builds the **final Beta 2 Niri+DMS** ISO for
maintenance and historical comparison:

```bash
sudo ./scripts/build-iso.sh
```

The Plasma live desktop includes a visible **Install UrsaOS** launcher. It is
provided by the Plasma archiso overlay only, so it is not carried onto the
installed user's desktop.

`/srv/ursaos/repo/` on the ISO contains only custom `ursaos-*` packages. It is
not a complete Arch mirror, and the normal Calamares installation therefore
works offline without duplicating all Arch packages.

## Build packages

Run package builds as the normal user:

```bash
./scripts/build-package.sh all
```

Or a single package, for example:

```bash
./scripts/build-package.sh ursaos-bearwave
./scripts/build-package.sh ursaos-desktop-plasma
```

The supported custom package set includes:

| Package | Role |
|---------|------|
| `ursaos-keyring` | Repository trust |
| `ursaos-base` | Identity, Pacman, CLI defaults |
| `ursaos-paru` | Optional AUR helper |
| `ursaos-bearhub` | Graphical package hub (GitHub source; e.g. **0.10.8**) |
| `ursaos-bearwave` | Internet radio (GitHub source; e.g. **1.3.0**) |
| `ursaos-icons-beautysolar` | Icon theme used on Plasma |
| `ursaos-plasma-theme` | UrsaOS Aurora look (style, deco, Kvantum, cursors) |
| `ursaos-kara` | Workspace pager plasmoid |
| `ursaos-desktop-plasma` | **Standard** Plasma metapackage |
| `ursaos-installer` | Calamares config and target scripts |
| `ursaos-update` | Manual updater |
| `ursaos-dms-shell` | DMS (Niri Beta 2 only) |
| `ursaos-dsearch` / `ursaos-dankcalendar` | DMS integrations (Niri) |
| `ursaos-desktop-niri` | Final Niri metapackage |

Built archives and the local repository database are written below
`packages/repo/`. Version sorting is significant: a two-digit `pkgrel` such as
`-24` must remain newer than `-9`.

## Validate the profile

```bash
./scripts/validate-profile.sh
```

Validation checks the UEFI-only profile, package ownership boundaries,
Calamares configuration, login/session chain and selected package archives.
The ISO build additionally rejects Calamares when a runtime library cannot be
resolved or when a configured native module such as `partition` is absent.
The archive check deliberately accepts `libcalamares*`: those libraries are
provided by Arch's separate `calamares` runtime package when pacman creates the
live root.
`kpmcore` is required both at build time and runtime; without it Calamares can
compile but omits its partition module.

## Build the ISO

**Plasma (standard product):**

```bash
./scripts/build-package.sh ursaos-plasma-theme ursaos-kara ursaos-desktop-plasma
sudo ./scripts/build-iso.sh plasma
```

**Niri (final Beta 2 maintenance):**

```bash
sudo ./scripts/build-iso.sh
```

The `plasma` command derives a local profile under `/var/tmp`, removes the
Niri/DMS payload, adds SDDM autologin for the ephemeral live user, and stages
the Plasma UrsaOS packages (including BearWave and BearHub). The temporary
directory is build state, not the product definition.

The default local work tree is `/var/tmp/ursaos-iso-work`. It can be overridden
with another local filesystem path:

```bash
sudo URSAOS_WORK_DIR=/var/tmp/ursaos-iso-work ./scripts/build-iso.sh plasma
```

Force all custom packages to be rebuilt before Archiso starts:

```bash
sudo URSAOS_REBUILD_PKG=1 ./scripts/build-iso.sh plasma
```

Output is written as `out/ursaos-YYYY.MM.DD-x86_64.iso` (or the plasma-named
variant when the build script emits one). The build script also creates the
matching `.iso.sha256` file and replaces an older checksum beside the same
filename.

## Publish the signed package repository

Build changed packages first, then publish as the user who owns the protected
repository signing key:

```bash
./scripts/publish-repo.sh
```

The script stages the newest supported packages (including the Plasma stack:
`ursaos-desktop-plasma`, `ursaos-plasma-theme`, `ursaos-kara`, plus BearHub and
BearWave), signs packages and repository metadata, and uploads them through the
configured `hosting` SSH alias. Never export or upload the private key.

Public endpoints:

- `https://repo.ursaos.dev/ursaos-repo-key.asc`
- `https://repo.ursaos.dev/x86_64/ursaos.db`
- package listing under `https://repo.ursaos.dev/x86_64/`

Primary signing-key fingerprint:
`5058 5A5A 4E4C D873 CA50 82E8 9B68 D258 BDA3 9AB3`.

## Test a release candidate

Use an x86_64 VM configured with UEFI and a suitable Wayland-capable virtual
GPU, for example `virtio-vga-gl` with virgl:

```bash
run_archiso -u -i out/ursaos-*.iso
```

Required core path (**Plasma**):

```text
UEFI GRUB → choose Deutsch or English → live user `ursa`
          → SDDM / Plasma → Calamares
          → Btrfs installation → reboot without ISO
          → UrsaOS GRUB theme → SDDM → Plasma Wayland
```

Also test **Advanced options → Safe console** (`ursaos_console=1`). Legacy
BIOS/CSM is intentionally not supported.

When installer code affecting `/boot` changes, verify the installed Btrfs
kernel with `grub-fstest`. Its size and checksum must match
`/boot/vmlinuz-linux`; both the regular and optional LTS kernels must remain
non-sparse.

The Beta 1 Niri candidate `ursaos-2026.08.02-x86_64.iso` completed its core
path on 2026-08-03. Its verified SHA-256 is:

```text
491df40ea01cd2a3933e8af026a7e524c8bd9c777529099a16e87433f93bad5f
```

Any package or ISO change after a published candidate requires a new artifact
and a new end-to-end test.

## Troubleshooting

| Problem | Check |
|---------|-------|
| `mkarchiso: command not found` | Install `archiso` |
| Mirror 404 | Complete `sudo pacman -Syu` and refresh mirrors |
| Branding file conflict during pacstrap | Keep package-owned branding out of `airootfs/` |
| Calamares cannot find `airootfs.sfs` | Rebuild `ursaos-installer`; its launcher resolves both USB `copytoram` and optical `bootmnt` locations to the stable Calamares source path |
| Installer reports `libpython3.x.so.1.0` missing | The installer archive was built against a stale Python ABI. Rebuild `ursaos-installer` (its package build verifies the active ABI), confirm the new archive with `readelf -d .../libcalamares.so.3.4`, then rebuild the ISO. |
| Calamares cannot load `partition@partition` | Install `kpmcore` on the build host, rebuild `ursaos-installer`, then rebuild the ISO; do not use the affected ISO |
| GRUB reports an unexpected kernel EOF | Preserve the block-wise `dd` kernel write in `prepare-target` |
| Blank cursor after Plasma install | SDDM greeter needs `QtVersion=6` and `kwin_wayland`; rebuild `ursaos-desktop-plasma` / ISO |
| Plasma keyboard layout wrong after install | `finalize-target` must write `kxkbrc` / SDDM keyboard config for the target user |
| Live desktop stays black | Use Safe console and inspect SDDM/Plasma (or greetd/Niri on Beta 2) and the virtual GPU model |
| Installed Broadcom device is missing | Ensure Calamares removed the live-only Broadcom override before initramfs generation |
