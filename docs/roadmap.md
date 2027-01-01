# Roadmap

## Completed

- [x] Arch-compatible rolling base (`ID=ursaos`), Fish/Starship/Fastfetch,
  `[multilib]`, manual `ursaos-update`
- [x] Signed custom package repository (`repo.ursaos.dev`) and `ursaos-keyring`
- [x] SourceForge hosting for ISOs > 2 GiB
- [x] **UrsaOS Taiga** desktop (`ursaos-desktop-hyprland 0.1.0-189`, Hyprland
  `0.57+` Lua + pure-QML Quickshell shell, strict 2-column §3.14 UX/UI,
  `hyprland-plugin-hyprbars 0.57.2-4.1` Floating titlebars,
  `bluez`/`bluez-utils`/`pipewire-pulse`/`gnome-keyring`/`ddcutil`/`hyprsunset`/
  `tesseract`/`zbar`/`wf-recorder`/`qrencode` defaults, `/etc/xdg/mimeapps.list`,
  `ursaos-bt-pair` BlueZ bonding + BT battery badges, `ursaos-audio-default`,
  `ursaos-brightness` (backlight + DDC/CI), `ursaos-nightlight`,
  `ursaos-clamshell` + `ursaos-monitor-watch` hotplug, `ursaos-hibernation`,
  `ursaos-screenshot` (OCR, QR, MP4 recording + topbar `REC` pill),
  `KeybindingsPopup.qml` (`Super + /`), native `PolkitDialog.qml`,
  `ursaos-pinentry 0.1.0-4`, animated screensaver with default auto-lock
  (`5 min`), DPMS screen-off (`7 min`, always locks first), and
  `PrepareForSleep` suspend/hibernate lock,
  `Papirus-Dark`, §3.14 SDDM & `LockScreen.qml`, floating `NetworkPopup.qml`
  with Wi-Fi QR/password, responsive `WeatherPopup.qml` with bar hint,
  redesigned `AboutPopup.qml`, full `MullvadPopup.qml`, compact logo pill &
  unified workspace capsule with per-workspace mode OSD, keyboard backlight)
- [x] Taiga §3.14 security/privacy/care dashboard (`ursaos-keepwell 0.1.0-4`,
  15 read-only checks, command-confirm bar, 1-click service restart helpers,
  `pulse` icon in `Bar.qml`)
- [x] Native file manager (`ursaos-files 0.3.0-13`, dual-pane, GVfs/network,
  responsive tiling, context menu incl. extract/compress, multi-select, drag
  & drop with ghost badge, conflict/merge dialog, live progress bar, folder
  sizes, properties, open-with, trash restore/delete/empty + NFS fallback)
- [x] Native Taiga §3.14 apps: `ursaos-view`, `ursaos-edit 0.1.0-6`
  (single-layer cursor fix, native file browser, Wayland clipboard, font size),
  `ursaos-archive 0.1.0-7`, `ursaos-pdf`, `ursaos-media`, `ursaos-deskify`,
  `ursaos-webapps`, `ursaos-netmount`, `ursaos-pinentry 0.1.0-4`
- [x] Limine bootloader + Snapper (`snap-pac`) + `ursaos-btrfs-overlayfs`
  (`ursaos-taiga-boot 0.1.0-5`), snapshot boot verified on `MacBookAir7,2` (`#82`)
- [x] Direct offline `gum` TUI installer (`ursaos-taiga-installer 0.3.6-4`) with
  `URSAOS` block-art logo, separate keyboard layout, searchable timezones,
  optional LUKS2, animated progress screen, `snapper --no-dbus`, archiso
  `do-not-suspend.conf` cleanup, and EFI payload verification
- [x] First Taiga ISO built, verified end-to-end offline in UEFI VM (**unencrypted
  Btrfs** and **LUKS2**), published as `v0.2.0-alpha.1` (GitHub Pre-Release +
  SourceForge)
- [x] Second Taiga ISO `v0.2.0-alpha.2` (`ursaos-taiga-2026.12.28-x86_64.iso`,
  `ursaos-desktop-hyprland 0.1.0-114`, `ursaos-files 0.3.0-8`)
- [x] Clean cut on `main` (Plasma Beta 3 archived on `archive/plasma-beta3`)
- [x] `https://ursaos.dev` updated to UrsaOS Taiga palette, screenshots, and `/docs`
- [x] Signed package repo updated 2027-01-01 (`ursaos-desktop-hyprland 0.1.0-189`,
  `ursaos-keepwell 0.1.0-4`, `hyprland-plugin-hyprbars 0.57.2-4.1`,
  `ursaos-files 0.3.0-13`, `ursaos-edit 0.1.0-6`, `ursaos-archive 0.1.0-7`,
  `ursaos-pinentry 0.1.0-4`, `ursaos-taiga-installer 0.3.6-4`)

## Next

- [x] Bare-metal USB install of `v0.2.0-alpha.2` on **AMD Ryzen 7 4700G**
  (unencrypted Btrfs and LUKS2, install + reboot)
- [x] Bare-metal USB install on **MacBookAir7,2** (Apple EFI, LUKS2) and
  **HP Pavilion Desktop TP01-1xxx** (LUKS2)
- [ ] Interactive checks: `Super+L` PAM unlock, OpenVPN `.ovpn` import,
  live OAuth agent usage after login
- [ ] Move from `v0.2.0-alpha.2` toward first Beta once remaining checks pass
