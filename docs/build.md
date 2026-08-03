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

UrsaOS has one supported edition: **Niri + Dank Material Shell**. Arch packages
are installed into the live squashfs at ISO build time. Calamares later copies
that tested filesystem to disk and removes live-only state.

`/srv/ursaos/repo/` on the ISO contains only custom `ursaos-*` packages. It is
not a complete Arch mirror, and the normal Calamares installation therefore
works offline without duplicating all Arch packages.

## Build packages

Run package builds as the normal user:

```bash
./scripts/build-package.sh all
```

The supported custom package set is:

- `ursaos-keyring`
- `ursaos-base`
- `ursaos-paru`
- `ursaos-bearhub`
- `ursaos-bearwave`
- `ursaos-icons-beautysolar`
- `ursaos-dms-shell`
- `ursaos-dsearch`
- `ursaos-dankcalendar`
- `ursaos-update`
- `ursaos-desktop-niri`
- `ursaos-installer`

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
resolved.

## Build the ISO

```bash
sudo ./scripts/build-iso.sh
```

The default local work tree is `/var/tmp/ursaos-iso-work`. It can be overridden
with another local filesystem path:

```bash
sudo URSAOS_WORK_DIR=/var/tmp/ursaos-iso-work ./scripts/build-iso.sh
```

Force all custom packages to be rebuilt before Archiso starts:

```bash
sudo URSAOS_REBUILD_PKG=1 ./scripts/build-iso.sh
```

Output is written as `out/ursaos-YYYY.MM.DD-x86_64.iso`. The build script also
creates the matching `.iso.sha256` file and replaces an older checksum beside
the same filename.

## Publish the signed package repository

Build changed packages first, then publish as the user who owns the protected
repository signing key:

```bash
./scripts/publish-repo.sh
```

The script stages the newest supported packages, signs packages and repository
metadata, and uploads them through the configured `hosting` SSH alias. Never
export or upload the private key.

Public endpoints:

- `https://repo.ursaos.dev/ursaos-repo-key.asc`
- `https://repo.ursaos.dev/x86_64/ursaos.db`

Primary signing-key fingerprint:
`5058 5A5A 4E4C D873 CA50 82E8 9B68 D258 BDA3 9AB3`.

## Test a release candidate

Use an x86_64 VM configured with UEFI and a suitable Wayland-capable virtual
GPU, for example `virtio-vga-gl` with virgl:

```bash
run_archiso -u -i out/ursaos-*.iso
```

Required core path:

```text
UEFI GRUB → choose Deutsch or English → live user `ursa`
          → Niri + DMS → Calamares
          → Btrfs installation → reboot without ISO
          → text GRUB → DankGreeter → UrsaOS Niri → Niri + DMS
```

Also test **Advanced options → Safe console** (`ursaos_console=1`) and retain
the `tuigreet`/`agreety` login fallback. Legacy BIOS/CSM is intentionally not
supported.

When installer code affecting `/boot` changes, verify the installed Btrfs
kernel with `grub-fstest`. Its size and checksum must match
`/boot/vmlinuz-linux`; both the regular and optional LTS kernels must remain
non-sparse.

The Beta 1 candidate `ursaos-2026.08.02-x86_64.iso` completed the core path on
2026-08-03. Its verified SHA-256 is:

```text
491df40ea01cd2a3933e8af026a7e524c8bd9c777529099a16e87433f93bad5f
```

Any package or ISO change after that build requires a new candidate and a new
end-to-end test.

## Troubleshooting

| Problem | Check |
|---------|-------|
| `mkarchiso: command not found` | Install `archiso` |
| Mirror 404 | Complete `sudo pacman -Syu` and refresh mirrors |
| Branding file conflict during pacstrap | Keep package-owned branding out of `airootfs/` |
| Calamares cannot find `airootfs.sfs` | Verify `install_dir=ursaos` and the configured squashfs path |
| Installer reports an old `libpython3.x` | Bump `ursaos-installer` `pkgrel`, rebuild it, then rebuild the ISO |
| GRUB reports an unexpected kernel EOF | Preserve the block-wise `dd` kernel write in `prepare-target` |
| Live desktop stays black | Use Safe console and inspect greetd, Niri/DMS and the virtual GPU model |
| DMS has no Wi-Fi | Ensure NetworkManager is the only network owner; do not enable standalone networkd/iwd |
| Installed Broadcom device is missing | Ensure Calamares removed the live-only Broadcom override before initramfs generation |
