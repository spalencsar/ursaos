# Building UrsaOS

## Host requirements

- Arch Linux (or Arch-based) host
- Packages: `archiso`, `git`, `base-devel`, `pacman-contrib`, `cargo`, `go`
  plus the Calamares build dependencies below
- Root for `mkarchiso`
- Network (to download packages while building the ISO)

```bash
sudo pacman -Syu --needed archiso git base-devel pacman-contrib cargo go \
  extra-cmake-modules libglvnd ninja python python-build python-installer \
  python-setuptools python-wheel qt6-tools qt6-translations \
  kcoreaddons kcrash kpmcore libpwquality qt6-declarative qt6-svg yaml-cpp
```

## Live and install models

| What | Source |
|------|--------|
| Running live desktop | Arch packages installed into squashfs at **ISO build time** |
| Installed target system | Calamares unpacks the tested live squashfs |
| UrsaOS packages | Small custom-only repo on the ISO (`/srv/ursaos/repo`) |

There is **no** full offline package mirror on the ISO. The graphical live
filesystem is itself the installation payload, while `/srv/ursaos/repo` still
contains only custom `ursaos-*` package archives. Internet is needed while
building the ISO and later for normal system updates, not for copying the
finished live system to disk.

## Build packages

```bash
./scripts/build-package.sh all
# → packages/repo/ursaos-keyring-*.pkg.tar.zst
# → packages/repo/ursaos-base-*.pkg.tar.zst
# → packages/repo/ursaos-yay-*.pkg.tar.zst
# → packages/repo/ursaos-paru-*.pkg.tar.zst
# → packages/repo/ursaos-bearhub-*.pkg.tar.zst
# → packages/repo/ursaos-update-*.pkg.tar.zst
# → packages/repo/ursaos-desktop-niri-*.pkg.tar.zst
# → packages/repo/ursaos-installer-*.pkg.tar.zst
```

## Publish the signed package repository

The newest build of each supported `ursaos-*` package is staged, signed and
uploaded to `repo.ursaos.dev` with:

```bash
./scripts/publish-repo.sh
```

This requires the protected UrsaOS repository signing key in the local GPG
keyring and SFTP access through the SSH host alias `hosting`. Packages and the
repository database are signed before upload. The public key is published as
`https://repo.ursaos.dev/ursaos-repo-key.asc`; its primary fingerprint is
`5058 5A5A 4E4C D873 CA50 82E8 9B68 D258 BDA3 9AB3`.

## Build ISO

```bash
sudo ./scripts/build-iso.sh
```

This will:

1. Build missing or stale custom packages in `packages/repo/` (`ursaos-*` only)
2. Refresh the local repo in version order so two-digit package releases such as `-10` remain newest
3. Reject the selected Calamares package if any runtime library is unresolved
4. Inject the host `[ursaos]` repo for mkarchiso
5. Stage only the newest UrsaOS package files into `/srv/ursaos/repo/`
6. Install Niri+DMS, Calamares and dependencies into the live squashfs
7. Run `mkarchiso`
8. Clean staged files and the temporary pacman host path from the git tree

Work directory (local disk, not NFS):

```bash
sudo URSAOS_WORK_DIR=/var/tmp/ursaos-iso-work ./scripts/build-iso.sh
```

Force metapackage rebuild:

```bash
sudo URSAOS_REBUILD_PKG=1 ./scripts/build-iso.sh
```

Output: `out/ursaos-*.iso`, log under `out/build-*.log`.

## Test

```bash
run_archiso -i out/ursaos-*.iso
# UEFI:
run_archiso -u -i out/ursaos-*.iso
```

Expected default path:

```text
boot → choose Deutsch or English → greetd initial_session
     → user ursa → selected locale + keyboard → Niri + DMS
     → Install UrsaOS (optional, from launcher)
```

Test both Syslinux/BIOS and branded GRUB/UEFI, including both languages. Also
test **Erweiterte Optionen → Sichere Konsole**, which boots with
`ursaos_console=1` and must not start greetd. For virt-manager use
`virtio-vga-gl` with virgl; the 3D checkbox alone may still result in the wrong
virtual GPU model.

For each release candidate, complete at least the default UEFI installation:

```text
Calamares → erase disk as Btrfs → Snapper → finish → eject ISO
          → GRUB → tuigreet → login → Niri + DMS
```

Repeat the install with Timeshift and no snapshot manager when those paths
change. The BIOS/MBR path has completed an end-to-end development test, but it
must still be repeated for each release candidate. To catch the kernel
regression that once appeared only after reboot, verify the installed Btrfs
kernel from a live session with `grub-fstest`: it must return the full file
size and the same checksum as `/boot/vmlinuz-linux`.

## Troubleshooting

| Problem | What to try |
|---------|-------------|
| `mkarchiso: command not found` | `sudo pacman -S archiso` |
| Mirror 404 during ISO build | `sudo pacman -Syu`, refresh mirrors |
| `conflicting files` under branding paths | Do not put package-owned files in airootfs; clean `work/` |
| Calamares cannot find `airootfs.sfs` | Verify `install_dir=ursaos` and `/run/archiso/bootmnt/ursaos/x86_64/airootfs.sfs` |
| Installed system boots with Archiso hooks | Verify `prepare-target` ran before the `initcpio` module |
| GRUB reports `Unerwartetes Ende der Datei /@/boot/vmlinuz-linux` | The kernel was copied with a trailing sparse hole. Keep the block-wise `dd` write in `prepare-target`, rebuild `ursaos-installer`, then rebuild the ISO |
| New installer `pkgrel` exists but the repo selects an older one | Refresh package lists with version sorting (`sort -V`); both build scripts enforce this |
| Installer launcher exits immediately with a missing `libpython` | After an Arch Python ABI update, bump the installer `pkgrel` and rebuild `ursaos-installer`; the ISO build checks PKGBUILD versions and Calamares runtime links before `mkarchiso` |
| Live boot loops or stays black | Use safe console; inspect `ursaos-live-setup`, `greetd`, and the virtual GPU model |
| DMS reports no Wi-Fi device | Ensure NetworkManager is active and networkd/iwd are not independently enabled |
