# Release Checklist — UrsaOS Taiga

## 1. Sources & Validation

- [ ] Bump `pkgver`/`pkgrel` for every modified `ursaos-*` package.
- [ ] Run `bash -n scripts/*.sh`, `python3 -m py_compile packages/pkgbuilds/ursaos-taiga-installer/ursaos-taiga-install`, `./scripts/validate-profile.sh`, and `git diff --check`.
- [ ] Verify no secrets, private keys, ISOs, or package archives are staged.

## 2. Packages & ISO Build

- [ ] Build affected packages: `./scripts/build-package.sh all`.
- [ ] Confirm `packages/repo/ursaos.db.tar.zst` selects the latest versions.
- [ ] Build the UEFI Taiga ISO locally: `sudo ./scripts/build-iso.sh`.
- [ ] Verify `.iso` and `.iso.sha256` exist in `out/`.

## 3. End-to-End Verification

- [ ] Offline UEFI VM install (**unencrypted Btrfs**) → Limine → SDDM → Taiga desktop (`./scripts/test-taiga-vm.sh`).
- [ ] Offline UEFI VM install (**LUKS2 + Btrfs**) → Limine → unlock → SDDM → Taiga desktop.
- [ ] Snapshot boot via Limine `/Snapshots` (OverlayFS `/`) and return to normal boot.
- [ ] Check `/var/log/ursaos-taiga-install.log` and `quickshell` runtime logs for errors.
- [x] Fresh bare-metal USB install on AMD Ryzen 7 4700G (unencrypted Btrfs and LUKS2, including reboot).

## 4. Publish

- [ ] Publish signed custom packages: `./scripts/publish-repo.sh` (`repo.ursaos.dev`).
- [ ] Upload `ursaos-taiga-*.iso` and `.sha256` to SourceForge (`ursas@frs.sourceforge.net:/home/frs/project/ursaos/<tag>/`).
- [ ] Update `CHANGELOG.md`, `README.md`, and push `main` + release tag.
- [ ] Create/update the GitHub release with notes, SourceForge download link, and attached `.sha256`.
- [ ] Update `ursaos.dev` (`config/app.php`, DE/EN content, screenshots, `data/CHANGELOG.md`), run `npm run build`, and deploy via `./scripts/deploy.sh`.
