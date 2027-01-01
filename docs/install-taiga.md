# Taiga installer

**Status: offline UEFI VM and bare-metal USB end-to-end passed (unencrypted Btrfs & LUKS2).**
Taiga boots its ISO directly into a guided **`gum` TUI installer** on `tty1`
(`ursaos-taiga-installer 0.3.6-4`). It does not start a graphical live desktop
and does not use GRUB or Calamares.

## Installation flow

1. Boot the UEFI ISO via `systemd-boot` (`timeout 0`,
   `quiet systemd.show_status=false`). Hold `Space` during boot if you need
   the menu or the verbose `Safe Console` entry (`ursaos_console=1`).
   A recovery console is always available on `tty2` (`Ctrl+Alt+F2`).
2. Select **language** (`Deutsch` / `English`).
3. Select **keyboard layout** separately via a searchable `gum filter`
   (`localectl list-keymaps`, pre-ordered from language without pre-filtering),
   applied live with `loadkeys` and persisted in `/etc/vconsole.conf`.
4. Select **timezone** via searchable `gum filter` (`timedatectl list-timezones`).
5. Configure **username**, **hostname**, and masked **user password** (min. 8 chars).
6. Select a **whole target disk** (with internal boot-medium refusal, mounted
   filesystem refusal, and persistent `/dev/disk/by-id` / `by-path` symlink check).
7. Choose optional **LUKS2** encryption.
8. Review the compact **`Field | Value`** summary table and confirm with the
   native aligned two-button toggle (`←`/`→`, `Tab`, `Enter`; defaults safely to
   **Cancel**).
9. During installation an animated screen displays the **URSAOS** block-art logo
   with a shimmer wave, progress bar, elapsed timer, and live stage checklist:
   - GPT partitioning (`1G` EFI + Btrfs root), optional LUKS2
   - Btrfs subvolumes (`@`, `@home`, `@cache`, `@log`) with explicit `mount -t btrfs`
   - Offline copy of `airootfs.sfs` (`unsquashfs` streamed directly to
     `/var/log/ursaos-taiga-install.log`) and kernel restoration
   - Target user (`fish`, `wheel`), locale, timezone, keymap, AUR marker
     (`/etc/ursaos/aur-enabled`)
   - Removal of live/installer state, including `systemd-time-wait-sync.service`
   - Pacman keyring initialization, `mkinitcpio -P`, `snapper --no-dbus -c root create-config /`
   - Limine + `ursaos-taiga-boot` sync and `efibootmgr` entry (`UrsaOS Taiga`)
   - **Explicit EFI payload verification (`verify_efi_payload`)** checking
     `limine_x64.efi`, `limine.conf`, at least one kernel/initramfs pair under
     `/boot/efi/ursaos/`, and the `UrsaOS Taiga` UEFI boot entry
10. Remove installation media and reboot via the final toggle.

The first version supports installation to an entire selected disk only.
Existing partition layouts and dual boot require separate design and tests.
The installer never writes to its own boot medium.

## Verification status

- [x] `archiso/taiga/` profile (`uefi.systemd-boot`, `timeout 0`, no GRUB)
- [x] `ursaos-taiga-installer 0.3.6-4` (Omarchy-style `URSAOS` `gum` TUI,
  separate keyboard selection, searchable timezones, native unbuffered
  arrow-key toggle, animated install screen, `snapper --no-dbus`,
  `verify_efi_payload`, visible error pause on `tty1`, `setterm --blank 0`)
- [x] First Taiga ISO built (`ursaos-taiga-2026.12.27-x86_64.iso`, 2.8 GiB,
  SHA-256 `357800d9801e11511eccfd3dd009d3c53a30e80eacfdc4f2fbccdf7f0f10b403`)
  and uploaded to SourceForge (`v0.2.0-alpha.1`)
- [x] Second Taiga ISO `v0.2.0-alpha.2` (`ursaos-taiga-2026.12.28-x86_64.iso`,
  2.8 GiB, SHA-256 `6922a7465abad012eff140e81e7068838c5c32c2d5bc29a3ad4c6d60ab1553b2`)
  ships `ursaos-desktop-hyprland 0.1.0-114` and `ursaos-files 0.3.0-8`
- [x] Offline UEFI VM end-to-end install — **unencrypted Btrfs** → Limine →
  SDDM → full Taiga desktop
- [x] Offline UEFI VM end-to-end install — **LUKS2 + Btrfs** → Limine → unlock →
  SDDM → full Taiga desktop
- [x] Limine `/Snapshots` OverlayFS boot and return to normal boot on
  `MacBookAir7,2` (snapshot `#82`)
- [x] Signed package repo `repo.ursaos.dev` (`2026-12-30`:
  `ursaos-desktop-hyprland 0.1.0-164`, `hyprland-plugin-hyprbars 0.57.2-4.1`,
  `ursaos-files 0.3.0-13`, `ursaos-archive 0.1.0-7`, `ursaos-pinentry 0.1.0-4`,
  `ursaos-taiga-installer 0.3.6-4`)
- [x] Fresh bare-metal USB ISO install on **AMD Ryzen 7 4700G** (Renoir APU /
  Vega iGPU) — **unencrypted Btrfs** and **LUKS2**, install + reboot both
  passed (`v0.2.0-alpha.2`, 2026-12-28)
- [x] Fresh bare-metal USB ISO install on **MacBookAir7,2** (Apple EFI,
  **LUKS2**, 2026-12-29) and **HP Pavilion Desktop TP01-1xxx** (**LUKS2**,
  `IMAGE_VERSION=2026.12.30`, 2026-12-30)
