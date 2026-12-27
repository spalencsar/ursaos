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

The legacy Plasma UEFI-GRUB ISO additionally requires `grub` on the build
host. Taiga's installer ISO uses Archiso's UEFI systemd-boot mode; the
installed Taiga system uses Limine.

## Build model

**Taiga is the sole active development line.** Plasma Beta 3 is the last
published Plasma Beta, and there will be no later Beta release with KDE
Plasma. The existing Plasma ISO build remains available for maintenance and
technical checks. The Taiga installer profile is checked in but has not yet
passed an ISO build or VM install.

```bash
sudo ./scripts/build-iso.sh taiga
```

The checked-in `archiso/taiga/` delta boots directly into the console installer.
The checked-in `archiso/plasma/` directory is the legacy Plasma edition delta.
The build composes it with the base profile in a local temporary working copy.
Details are documented in [`desktop-plasma-iso.md`](desktop-plasma-iso.md).

The no-argument command selects Taiga. Use `sudo ./scripts/build-iso.sh plasma`
for the legacy Plasma maintenance ISO. Retired Niri/DMS sources are not build targets.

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
./scripts/build-package.sh ursaos-desktop-hyprland
```

The supported custom package set includes:

| Package | Role |
|---------|------|
| `ursaos-keyring` | Repository trust |
| `ursaos-base` | Identity, Pacman, CLI defaults |
| `ursaos-paru` | Default on Taiga; optional on legacy Plasma |
| `ursaos-bearhub` | Graphical package hub (GitHub source; e.g. **0.10.8**) |
| `ursaos-bearwave` | Internet radio (GitHub source; e.g. **1.3.2**) |
| `ursaos-icons-beautysolar` | Icon theme used by the legacy Plasma stack |
| `ursaos-plasma-theme` | UrsaOS Aurora look for the legacy Plasma stack |
| `ursaos-kara` | Workspace pager plasmoid for legacy Plasma |
| `ursaos-desktop-plasma` | Last public Beta desktop, maintenance only |
| `ursaos-installer` | Calamares config and target scripts |
| `ursaos-update` | Manual updater |
| `ursaos-desktop-hyprland` | Active Taiga Hyprland + Quickshell desktop |
| `ursaos-files` | Native Taiga file manager |
| `ursaos-taiga-boot` | Limine, Snapper and Btrfs snapshot boot integration |
| `ursaos-taiga-installer` | Direct console installer on Taiga media |

Built archives and the local repository database are written below
`packages/repo/`. Version sorting is significant: a two-digit `pkgrel` such as
`-24` must remain newer than `-9`.

## Validate the profile

```bash
./scripts/validate-profile.sh
```

Validation checks the UEFI-only profiles, package ownership boundaries,
Taiga console installer wiring, legacy Plasma Calamares configuration,
login/session chains and selected package archives. It is not an ISO boot or
installation test.
The legacy Plasma ISO build additionally rejects Calamares when a runtime library cannot be
resolved or when a configured native module such as `partition` is absent.
The archive check deliberately accepts `libcalamares*`: those libraries are
provided by Arch's separate `calamares` runtime package when pacman creates the
live root.
`kpmcore` is required both at build time and runtime; without it Calamares can
compile but omits its partition module.

## Build and test the Taiga installer ISO

Build the active Taiga image as root after package and profile validation:

```bash
./scripts/build-package.sh all
./scripts/validate-profile.sh
sudo ./scripts/build-iso.sh taiga
```

As of 2026-12-27 the packages and profile checks passed, but the ISO build is
still pending: this agent's root execution is blocked by the environment's
`no new privileges` flag. The maintainer installed `archiso`, QEMU and OVMF;
no GRUB installation is needed for Taiga. The next agent should inspect the
maintainer's build output or artifact, then test UEFI boot and separate whole
disk installs without encryption and with LUKS2 in isolated VMs. Follow
[`install-taiga.md`](install-taiga.md); do not infer installer success from the
MacBook's already installed Limine and snapshot tests.

## Build the legacy Plasma ISO

**Legacy Plasma maintenance build:**

```bash
./scripts/build-package.sh ursaos-plasma-theme ursaos-kara ursaos-desktop-plasma
sudo ./scripts/build-iso.sh plasma
```

The build derives a local profile under `/var/tmp`, removes the retired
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

Output is written as `out/ursaos-plasma-YYYY.MM.DD-x86_64.iso`. The build
script creates the matching `.iso.sha256` file and replaces an older checksum
beside the same filename.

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

Required core path (**legacy Plasma maintenance only**):

```text
UEFI GRUB → choose Deutsch or English → live user `ursa`
          → SDDM / Plasma → Calamares
          → Btrfs installation → reboot without ISO
          → UrsaOS GRUB theme → SDDM → Plasma Wayland
```

Also test **Advanced options → Safe console** (`ursaos_console=1`). Legacy
BIOS/CSM is intentionally not supported.

For legacy Plasma installer code affecting `/boot`, verify the installed Btrfs
kernel with `grub-fstest`. Its size and checksum must match
`/boot/vmlinuz-linux`; both the regular and optional LTS kernels must remain
non-sparse.

The historical Beta 1 Niri candidate `ursaos-2026.08.02-x86_64.iso` completed
its core path on 2026-08-03. It is not a supported product image. Its recorded
SHA-256 is:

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
| Live desktop stays black | Use Safe console and inspect SDDM/Plasma and the virtual GPU model |
| Installed Broadcom device is missing | Ensure Calamares removed the live-only Broadcom override before initramfs generation |
