# UrsaOS Roadmap

**Taiga is the sole active desktop development line.** It is a Hyprland +
Quickshell Pre-Alpha and has no public ISO yet. Taiga is intended to replace
Plasma. The published Plasma Beta 3 remains the last Plasma Beta. There will
be no later Beta release with KDE Plasma.

## Completed foundation (legacy Plasma unless marked Taiga)

- [x] Archiso graphical Try & Install image with Calamares live-copy install
- [x] UrsaOS identity, branding and package naming
- [x] German and English live boot choices
- [x] UEFI-only UrsaOS GRUB theme with safe console recovery
- [x] Plasma Beta 3 desktop package and installer path, retained for maintenance
- [x] Btrfs defaults with Snapper, Timeshift or no snapshot manager
- [x] Regular Linux kernel plus optional Linux LTS
- [x] Signed UrsaOS package repository and dedicated keyring
- [x] Manual full-system updater with notification-only checks
- [x] Source-built BearHub and BearWave
- [x] Taiga Hyprland + Quickshell desktop package and native `ursaos-files`

## Taiga development

- [x] Taiga desktop shell and native file manager source
- [ ] Complete interactive desktop, recovery and snapshot boot testing
- [x] Package the Limine/Snapper/OverlayFS integration from the MacBook source
- [x] Boot the existing Taiga system through Limine on the MacBook
- [x] Boot a Snapper snapshot with the packaged hook, then return to the normal Limine login screen on the MacBook
- [x] Add source for a Taiga installer ISO and console installer on tty1
- [x] Set Taiga package defaults: Paru/AUR enabled; BearHub/BearWave omitted
- [ ] Add separate keyboard selection, stable disk identity in the destructive
  confirmation and explicit installed EFI payload validation
- [ ] Build the Taiga installer ISO and verify its boot in a UEFI VM
- [ ] Install to a selected whole disk with optional LUKS2 using the ISO payload
- [ ] Test installer boot, disk confirmation, offline install, reboot and Taiga login in a VM and on hardware
- [ ] Define and publish a Taiga release only after its complete install path passes

Taiga remains Pre-Alpha until those checks are complete. No Taiga ISO is
currently available.

## Plasma maintenance

- [x] Beta 3 is the last planned Plasma Beta and the current downloadable public ISO
- [ ] Fix critical regressions that affect existing Plasma Beta 3 users
- [ ] Do not prepare or announce a later Beta with KDE Plasma

The legacy Plasma ISO build is retained for maintenance and technical checks.
It does not represent a new product release.

## Infrastructure

- [x] Custom-only local package repository
- [x] Signed public repository at `repo.ursaos.dev`
- [x] Version-aware repository staging
- [x] GitHub prereleases with ISO checksums
- [x] SourceForge hosting for ISO files that exceed GitHub's asset limit
- [ ] Evaluate CI for validation and package metadata
- [ ] Add mirrors only when project demand justifies their maintenance cost
