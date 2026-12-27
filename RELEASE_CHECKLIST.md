# Release Checklist

Taiga is the sole active development line. It remains Pre-Alpha until its
desktop, live image, installer and installed boot path are tested end to end.
Plasma Beta 3 is the last public Plasma Beta; do not prepare a later KDE Plasma
Beta release. The legacy Plasma build is for maintenance only.

## Repository

- [ ] Working tree contains only intentional source changes.
- [ ] `CHANGELOG.md`, `README.md` and roadmap status are current.
- [ ] Docs describe Taiga as active and Plasma Beta 3 as the last Plasma Beta.
- [ ] No credentials, command histories, local paths or private data are staged.
- [ ] Package versions were bumped for changed payloads.
- [ ] The local repo database selects the newest package versions.

## Taiga release readiness

- [ ] `./scripts/validate-profile.sh` passes for the Taiga profile.
- [ ] `./scripts/build-package.sh all` builds the active Taiga packages.
- [ ] Taiga installer ISO builds from its checked-in profile.
- [ ] UEFI boot, safe console and German/English live choices work.
- [ ] Taiga session, shell, native apps and recovery path work on VM and hardware.
- [ ] The direct Taiga installer uses the tested ISO payload offline and cleans installer-only state.
- [ ] Whole-disk installation works both without encryption and with LUKS2.
- [ ] Destructive confirmation shows stable disk identity, size and model;
  keyboard can be selected independently of language; installed EFI payload is
  checked before reboot.
- [ ] Installed bootloader, kernel, snapshots and Taiga login work after reboot.
- [ ] Package ownership and service logs are checked on the packaged install.
- [ ] Known limitations and untested paths are recorded in `Memory.md` and notes.

## Legacy Plasma maintenance

- [ ] Run `./scripts/validate-profile.sh` for changes to the legacy profile.
- [ ] Use `sudo ./scripts/build-iso.sh plasma` only for requested maintenance.
- [ ] Confirm Plasma packages and the existing SDDM/Calamares path when affected.
- [ ] Do not label or publish a maintenance image as a new Beta release.

## Publication

- [ ] Tag matches the documented Taiga milestone and release readiness evidence.
- [ ] Release notes describe known limitations and untested paths.
- [ ] License, source revision and checksum files are included or linked.
- [ ] Publish only the package set intended for the release.
- [ ] Security and support policies are visible from the repository front page.
