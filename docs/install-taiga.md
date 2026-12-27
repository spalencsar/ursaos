# Taiga installer direction

**Status: prototype sources implemented; ISO build and VM installation pending.**
Taiga boots its ISO directly into a guided text installer. It does not start a graphical live
desktop or Calamares. The [Omarchy installer](https://github.com/omacom/omarchy-iso#how-the-install-works)
is a workflow reference: present the setup questions first, then perform the
disk operation and prepare the installed system before reboot.

## First supported installation path

1. Boot the UEFI ISO through systemd-boot into a German or English console
   installer. The installed target uses Limine. No GRUB package is required
   for either Taiga stage.
2. Select language, keyboard layout, timezone, account and target disk using
   the `gum`-based TUI (`ursaos-taiga-installer 0.2.0-1`). The keyboard layout
   is chosen separately via a searchable list (`localectl list-keymaps`),
   preselected from the chosen language (`de-latin1` or `us`), applied live
   with `loadkeys` and persisted in `/etc/vconsole.conf`.
3. Offer LUKS2 encryption as a choice. The default installation uses the
   selected whole disk. Existing data on that disk will be erased.
   Paru and AUR are enabled by default; BearHub and BearWave are omitted from
   the automatic installation. AUR packages are never installed automatically.
4. Show the selected disk path, size, model, transport and stable identifier
   (`/dev/disk/by-id/...`, falling back to `MODEL-SERIAL`/`WWN`/`by-path`), and
   require an explicit confirmation (`Ja, installieren` / `Abbrechen`,
   defaulting to cancel) before changing partitions. The stable identifier is
   also re-verified internally immediately before partitioning.
5. Create a GPT, EFI system partition and Btrfs root with the UrsaOS
   subvolumes. If selected, put Btrfs inside LUKS2.
6. Copy the tested Taiga system payload from the ISO. Keep installation
   possible without internet and without a full Arch package mirror on the
   medium.
7. Remove live-only services, user, sudo rules, Archiso hooks and installer
   files. Create the chosen user with Fish, persist locale and keyboard,
   configure SDDM and generate installed initramfs images.
8. Install and configure Limine, `ursaos-taiga-boot` and Snapper. Kernel
   command lines must use the installed root and, when selected, the LUKS2
   mapping. Before unmounting or offering a reboot, explicitly validate
   `/boot/efi/EFI/limine/limine_x64.efi`, `limine.conf`, at least one complete
   kernel/initramfs pair under `/boot/efi/ursaos/` and the `UrsaOS Taiga` UEFI
   boot entry.

The first version supports only installation to an entire selected disk.
Existing partition layouts and dual boot need a separate design and tests.
The installer must never write to its own boot medium.

## Build and verification gates

- [x] Checked-in `archiso/taiga/` profile with an installer start path on tty1.
- [x] Separate Taiga installer sources and package, without changing the legacy
  Plasma Calamares payload.
- [x] Omarchy-style `gum` TUI (`ursaos-taiga-installer 0.2.0-1`) with separate
  keyboard selection, stable disk identifier confirmation, installation log
  (`/var/log/ursaos-taiga-install.log`) and explicit EFI payload verification.
- [x] Non-destructive profile, package-content and syntax checks.
- [x] Build the Taiga ISO (`out/ursaos-taiga-2026.12.27-x86_64.iso`, 2.8 GiB,
  SHA-256 `672b14b7f4d6b7d755977cd58b1c2dde1640d7835ffa2a4ed681587d5151ddd5`).
- [x] Verify the UEFI installer (`ursaos-taiga-installer 0.3.6-1`), offline
  unencrypted Btrfs and LUKS2 installs, Limine boot without ISO, SDDM login and
  full UrsaOS Taiga desktop (`ursaos-desktop-hyprland 0.1.0-86`,
  `/etc/skel/.config/hypr/hyprland.lua`, Quickshell) in a VM.
- [x] Verify Limine `/Snapshots` boot (OverlayFS root) and return to normal
  boot on existing Taiga hardware (`MacBookAir7,2`, snapshot `#82`).
- [ ] Fresh ISO installation test on real hardware.

The first Taiga installer ISO has been built locally, but its UEFI boot,
`gum` TUI, disk, LUKS2, offline copy, cleanup, Snapper, Limine and EFI
verification paths have not yet passed a real VM run. The current public
Beta 3 Plasma image still uses Calamares.
