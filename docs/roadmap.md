# Roadmap

## Completed

- [x] Arch-compatible rolling base (`ID=ursaos`), Fish/Starship/Fastfetch,
  `[multilib]`, manual `ursaos-update`
- [x] Signed custom package repository (`repo.ursaos.dev`) and `ursaos-keyring`
- [x] SourceForge hosting for ISOs > 2 GiB
- [x] **UrsaOS Taiga** desktop (`ursaos-desktop-hyprland 0.1.0-114`, Hyprland
  `0.57+` Lua + pure-QML Quickshell shell, strict 2-column §3.14 UX/UI,
  animated screensaver without auto-lock, `Papirus-Dark`, §3.14 SDDM &
  `LockScreen.qml`, floating `NetworkPopup.qml`, responsive `WeatherPopup.qml`
  with bar hint, redesigned `AboutPopup.qml` with live rendered GitHub
  Changelog & clickable Licenses/Credits, keyboard backlight + OSD)
- [x] Native file manager (`ursaos-files 0.3.0-8`, dual-pane, GVfs/network,
  responsive tiling, context menu, multi-select, drag & drop, copy/cut/paste,
  properties, open-with, trash restore/delete/empty)
- [x] Limine bootloader + Snapper (`snap-pac`) + `ursaos-btrfs-overlayfs`
  (`ursaos-taiga-boot 0.1.0-5`), snapshot boot verified on `MacBookAir7,2` (`#82`)
- [x] Direct offline `gum` TUI installer (`ursaos-taiga-installer 0.3.6-1`) with
  `URSAOS` block-art logo, separate keyboard layout, searchable timezones,
  optional LUKS2, animated progress screen, `snapper --no-dbus`, and EFI payload
  verification
- [x] First Taiga ISO built, verified end-to-end offline in UEFI VM (**unencrypted
  Btrfs** and **LUKS2**), published as `v0.2.0-alpha.1` (GitHub Pre-Release +
  SourceForge)
- [x] Second Taiga ISO `v0.2.0-alpha.2` (`ursaos-taiga-2026.12.28-x86_64.iso`,
  `ursaos-desktop-hyprland 0.1.0-114`, `ursaos-files 0.3.0-8`)
- [x] Clean cut on `main` (Plasma Beta 3 archived on `archive/plasma-beta3`)
- [x] `https://ursaos.dev` updated to UrsaOS Taiga palette, screenshots, and `/docs`
- [x] Signed package repo updated 2026-12-28 (`ursaos-desktop-hyprland 0.1.0-114`,
  `ursaos-files 0.3.0-8`)

## Next

- [x] Bare-metal USB install of `v0.2.0-alpha.2` on **AMD Ryzen 7 4700G**
  (unencrypted Btrfs and LUKS2, install + reboot)
- [ ] Interactive checks: `Super+L` PAM unlock, `pkexec` prompt, OpenVPN `.ovpn`
  import, Bluetooth pairing, live OAuth agent usage after login
- [ ] Additional Taiga §3.14 apps as needed (image viewer, notes/editor, archive
  manager, PDF viewer)
- [ ] Move from `v0.2.0-alpha.2` toward first Beta once remaining checks pass
