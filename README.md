# UrsaOS Taiga

An **Arch Linux–based rolling distribution** featuring the **Taiga** desktop
(Hyprland + Quickshell), native file manager (`ursaos-files`), Limine bootloader
with Snapper/OverlayFS snapshots, and a direct offline `gum`-TUI installer.

> **Status:** `Taiga` is in active development. Offline UEFI VM and bare-metal
> USB installs (**unencrypted Btrfs** and **LUKS2**) have passed on
> **AMD Ryzen 7 4700G**, **MacBookAir7,2** (Apple EFI, LUKS2), and
> **HP Pavilion Desktop TP01-1xxx** (LUKS2). The previous KDE Plasma Beta 3
> line is archived under branch `archive/plasma-beta3` and tag `v0.1.0-beta.3`.
>
> **ISO Download:** [SourceForge (`v0.2.0-alpha.2`)](https://sourceforge.net/projects/ursaos/files/v0.2.0-alpha.2/) · Checksums on [GitHub Releases](https://github.com/spalencsar/ursaos/releases/tag/v0.2.0-alpha.2) · Listed on [DistroWatch](https://distrowatch.com/table.php?distribution=ursaos)

---

## Highlights

- **Desktop:** Hyprland (`0.57+` Lua config) + pure-QML **Quickshell** shell
  with the unified UrsaOS **Taiga** design language (`#101514`, `#5db89e`,
  `#c9a66b`, `Inter` / `Fira Code`), animated screensaver with default
  auto-lock (`5 min`), DPMS screen-off (`7 min`, always locks first), and
  `PrepareForSleep` suspend/hibernate lock.
- **Native Apps:** `ursaos-files 0.3.0-13` (dual-pane, GVfs/network shares,
  context menu incl. extract/compress, multi-select, drag & drop with ghost
  badge, conflict/merge dialog, live progress bar, folder sizes, properties,
  open-with, trash restore/delete/empty + NFS fallback), `ursaos-view`,
  `ursaos-edit 0.1.0-6` (native single-layer editor, live Markdown preview,
  native file browser, Wayland clipboard, font size controls),
  `ursaos-archive 0.1.0-7`, `ursaos-pdf`, `ursaos-media`,
  `ursaos-deskify`, `ursaos-webapps`, `ursaos-netmount`, `ursaos-pinentry 0.1.0-4`,
  `ursaos-keepwell 0.1.0-4` (security/privacy/care dashboard),
  `ursaos-backup 0.2.0-11` (generic encrypted Borg backup CLI/timer + §3.14
  GUI with 4-step wizard, NFS/SMB detection & log tab),
  `ursaos-greeter 0.1.0-4` (Wayland-native `greetd` + `cage` + Quickshell
  §3.14 login screen — replaces SDDM / `xorg-server`),
  native `PolkitDialog.qml`, `KeybindingsPopup.qml` (`Super + /`), System
  Settings (exact scale precision, `8-Bit sRGB` / `10-Bit sRGB` / `HDR` color
  modes, DDC/CI brightness, `hyprsunset` night light), Capture (`Bereich`,
  `Fenster`, `Bildschirm`, `Text (OCR)`, `QR-Scan`, MP4 recording + top bar
  `REC` stop pill), tabbed `MullvadPopup.qml` (IPv4/IPv6 copy, relays,
  favorites, LAN/kill-switch/DAITA/Multihop/DNS/split-tunneling/key rotation),
  Wi-Fi password & QR code in `NetworkPopup.qml`, compact logo & unified
  workspace capsule (double-click per-workspace mode), Task Manager, Snapshots
  manager, Packages/Store (`pacman` / `AUR` / `Flatpak`), Agents usage/install
  center, Launcher, Overview switcher (`Super+Tab`).
- **Shell:** Fish with Starship prompt, `bat` abbreviation, and `pkgfile`
  command-not-found hook.
- **Boot & Recovery:** UEFI-only **Limine** bootloader (`ursaos-taiga-boot`)
  with automatic **Snapper** snapshots (`snap-pac` + `ursaos-btrfs-overlayfs`).
- **Installer:** Direct offline console installer (`ursaos-taiga-installer`)
  with Taiga-styled `gum` TUI, separate keyboard layout selection, searchable
  timezones, optional **LUKS2**, and explicit EFI payload verification.
- **Updates:** Manual, user-initiated `ursaos-update` (`pacman -Syu`) with
  notification-only checks. **Paru** and AUR support are enabled by default;
  AUR packages remain strictly user-invoked.
- **Package Repository:** Signed custom packages at
  `https://repo.ursaos.dev` (current: `ursaos-desktop-hyprland 0.1.0-196`,
  `ursaos-greeter 0.1.0-4`, `ursaos-backup 0.2.0-11`,
  `ursaos-keepwell 0.1.0-4`, `hyprland-plugin-hyprbars 0.57.2-4.1`,
  `ursaos-files 0.3.0-13`, `ursaos-edit 0.1.0-6`, `ursaos-archive 0.1.0-7`,
  `ursaos-pinentry 0.1.0-4`, `ursaos-taiga-installer 0.3.6-5`).

---

## Screenshots

| Desktop & Overview | File Manager & Terminal |
|--------------------|-------------------------|
| ![UrsaOS Taiga Desktop](screens/ursaos_taiga_desktop.png) | ![UrsaOS Files and Kitty](screens/ursaos_taiga_files_kitty.png) |

| Snapshots (Limine + Snapper) | Store (Pacman / AUR / Flatpak) |
|------------------------------|--------------------------------|
| ![UrsaOS Taiga Snapshots](screens/ursaos_taiga_snapshots.png) | ![UrsaOS Taiga Store](screens/ursaos_taiga_store.png) |

| Agents | Workspace Overview |
|--------|--------------------|
| ![UrsaOS Taiga Agents](screens/ursaos_taiga_agents.png) | ![UrsaOS Taiga Overview](screens/ursaos_taiga_overview.png) |

---

## Build & Test

```bash
# 1. Validate the Taiga ISO profile
./scripts/validate-profile.sh

# 2. Build custom UrsaOS Taiga packages (local repo in packages/repo/)
./scripts/build-package.sh all

# 3. Build the UEFI Taiga installer ISO (local work dir: /var/tmp/ursaos-iso-work)
sudo ./scripts/build-iso.sh

# 4. Test offline installation in a disposable UEFI QEMU/KVM VM
./scripts/test-taiga-vm.sh
# After install, boot the installed disk without the ISO:
./scripts/test-taiga-vm.sh boot
```

---

## Repository Structure

| Path | Description |
|------|-------------|
| `archiso/profile/` | Base Archiso profile |
| `archiso/taiga/` | Taiga installer ISO delta (`uefi.systemd-boot` → `tty1`) |
| `packages/pkgbuilds/` | `ursaos-*` package sources (`base`, `keyring`, `update`, `paru`, `taiga-boot`, `taiga-installer`, `desktop-hyprland`, `greeter`, `backup`, `files`, `view`, `edit`, `archive`, `pdf`, `media`, `deskify`, `webapps`, `netmount`, `pinentry`, `keepwell`, `opnsense`, `bearwave`) |
| `branding/` | `os-release`, `lsb-release`, `issue` |
| `scripts/` | Build, validation, publish and VM test scripts |
| `docs/` | Architecture, build, installer, roadmap and desktop documentation |

---

## Documentation

- [Desktop (Taiga / Hyprland + Quickshell)](docs/desktop-hyprland.md)
- [Taiga Installer](docs/install-taiga.md)
- [Build Guide](docs/build.md)
- [Updates](docs/updates.md)
- [Roadmap](docs/roadmap.md)
- [Vision](docs/vision.md)

## Licensing

Original UrsaOS repository material is licensed under **`GPL-3.0-or-later`**
unless stated otherwise. See [LICENSING.md](LICENSING.md) for upstream and
package license details.
