# Contributing to UrsaOS

UrsaOS is in early development. Contributions are welcome, but changes to the
installer, boot path and login stack require careful testing because they can
make an ISO or installed target unbootable.

## Before starting

1. Read [`README.md`](README.md), [`docs/build.md`](docs/build.md) and
   [`docs/install-taiga.md`](docs/install-taiga.md). For Plasma maintenance,
   also read [`docs/install.md`](docs/install.md).
2. Check [`docs/roadmap.md`](docs/roadmap.md) and existing issues.
3. Open an issue before large architectural changes, new desktop editions or
   changes that add a full package repository to the ISO.

## Development workflow

1. Create a focused branch.
2. Keep changes small and avoid unrelated formatting or refactors.
3. Update package versions when package payloads change.
4. Update the public architecture, installer and changelog documentation when
   behavior changes.
5. Run the relevant validation:

```bash
./scripts/validate-profile.sh
./scripts/build-package.sh all
sudo ./scripts/build-iso.sh taiga
```

The ISO work directory must be on a local filesystem, not NFS or CIFS. The
default `/var/tmp/ursaos-iso-work` is intentional. The no-argument build now
selects the unverified Taiga installer ISO; use `plasma` explicitly for legacy
Plasma maintenance.

## Required testing

For installer or boot changes, report which paths were tested:

- Taiga: UEFI systemd-boot ISO entries in German and English, direct tty1
  installer, tty2 recovery, whole-disk Btrfs install with and without LUKS2,
  offline payload copy, Limine boot, SDDM login and snapshot recovery
- legacy Plasma: branded UEFI GRUB, German and English live entries, safe
  console (`ursaos_console=1`), Calamares Btrfs installation, reboot, SDDM
  login and Plasma startup
- Taiga session startup and app behavior for active Taiga package changes

UrsaOS development images are UEFI-only. Do not report or add a legacy BIOS /
Syslinux path as supported behavior.

Do not commit `out/*.iso`, package archives, build logs, local command history
or secrets.

## Pull or merge requests

Describe the problem, the chosen solution, validation commands and remaining
risks. Screenshots are useful for boot, installer and desktop changes. By
submitting a contribution, you agree that it may be distributed under the
applicable licenses described in [`LICENSING.md`](LICENSING.md).

Be respectful and follow the [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md).
