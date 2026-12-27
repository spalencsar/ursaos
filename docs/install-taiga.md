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
2. Select language, timezone, account and target disk. The current prototype
   derives the keyboard layout from the selected language (`de-latin1` or `us`);
   a separate keyboard question is still planned.
3. Offer LUKS2 encryption as a choice. The default installation uses the
   selected whole disk. Existing data on that disk will be erased.
   Paru and AUR are enabled by default; BearHub and BearWave are omitted from
   the automatic installation. AUR packages are never installed automatically.
4. Show the selected disk path, size and model, and require the exact disk path
   as final typed confirmation before changing partitions. A stable device
   identifier in this confirmation is still planned.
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
   mapping. Explicit EFI payload validation before offering a reboot remains
   to be implemented and tested.

The first version supports only installation to an entire selected disk.
Existing partition layouts and dual boot need a separate design and tests.
The installer must never write to its own boot medium.

## Build and verification gates

- [x] Checked-in `archiso/taiga/` profile with an installer start path on tty1.
- [x] Separate Taiga installer sources and package, without changing the legacy
  Plasma Calamares payload.
- [x] Non-destructive profile, package-content and syntax checks.
- [ ] Build the Taiga ISO and verify its UEFI systemd-boot menu, tty1 installer
  and tty2 recovery console in a VM.
- [ ] Add a separate keyboard choice, stable target identifier in the disk
  confirmation and explicit installed EFI payload check.
- [ ] UEFI VM installs for unencrypted and LUKS2 choices, including offline use,
  reboot, SDDM login, snapshot boot and return to normal boot.
- [ ] Hardware installation only after those VM paths pass.

No Taiga installer ISO has been built or tested yet. The Python program is a
line-prompt prototype, not a fully styled TUI. Its disk, LUKS2, offline copy,
cleanup, Snapper and Limine paths are implemented in source only. The current
public Beta 3 Plasma image still uses Calamares.
