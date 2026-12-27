# Contributing to UrsaOS Taiga

Thanks for helping improve **UrsaOS Taiga**.

## Before you open a PR

1. Read [`README.md`](README.md), [`docs/build.md`](docs/build.md), and
   [`docs/install-taiga.md`](docs/install-taiga.md).
2. Keep changes small, focused, and Arch-compatible.
3. Preserve upstream licenses and notices. Original UrsaOS material uses
   `GPL-3.0-or-later`.
4. Never commit credentials, private keys, ISOs, or package archives.

## Validation

Run locally before submitting changes:

```bash
bash -n scripts/*.sh
python3 -m py_compile packages/pkgbuilds/ursaos-taiga-installer/ursaos-taiga-install
./scripts/validate-profile.sh
git diff --check
```

For installer or ISO changes, build and test offline in a disposable UEFI VM:

```bash
./scripts/build-package.sh all
sudo ./scripts/build-iso.sh
./scripts/test-taiga-vm.sh        # unencrypted Btrfs and LUKS2
./scripts/test-taiga-vm.sh boot   # Limine -> SDDM -> Taiga desktop
```

For visual changes to Taiga QML apps, verify the rendered layout with a real
screenshot (`grim`) and follow the 2-column Taiga design tokens (`Theme.*`).
