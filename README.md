# UrsaOS Taiga

An **Arch Linux–based rolling distribution** featuring the **Taiga** desktop
(Hyprland + Quickshell), native file manager (`ursaos-files`), Limine bootloader
with Snapper/OverlayFS snapshots, and a direct offline `gum`-TUI installer.

> **Status:** `Taiga` is in active development. Offline UEFI VM and bare-metal
> USB install (**unencrypted Btrfs** and **LUKS2**) have passed, including
> reboot on **AMD Ryzen 7 4700G**. The previous KDE Plasma Beta 3 line is
> archived under branch `archive/plasma-beta3` and tag `v0.1.0-beta.3`.
>
> **ISO Download:** [SourceForge (`v0.2.0-alpha.2`)](https://sourceforge.net/projects/ursaos/files/v0.2.0-alpha.2/) · Checksums on [GitHub Releases](https://github.com/spalencsar/ursaos/releases/tag/v0.2.0-alpha.2) · Listed on [DistroWatch](https://distrowatch.com/table.php?distribution=ursaos)

---

## Highlights

- **Desktop:** Hyprland (`0.57+` Lua config) + pure-QML **Quickshell** shell
  with the unified UrsaOS **Taiga** design language (`#101514`, `#5db89e`,
  `#c9a66b`, `Inter` / `Fira Code`), animated screensaver with idle lock.
- **Native Apps:** `ursaos-files 0.3.0-8` (dual-pane, GVfs/network shares,
  context menu, multi-select, drag & drop, properties, open-with, trash
  restore/delete/empty), System Settings, Task Manager, Snapshots manager,
  Packages/Store (`pacman` / `AUR` / `Flatpak`), Agents usage/install center,
  Launcher, Overview switcher (`Super+Tab`).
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
  `https://repo.ursaos.dev` (current: `ursaos-desktop-hyprland 0.1.0-114`,
  `ursaos-files 0.3.0-8`).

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
| `packages/pkgbuilds/` | `ursaos-*` package sources (`base`, `keyring`, `update`, `paru`, `taiga-boot`, `taiga-installer`, `desktop-hyprland`, `files`, `bearwave`) |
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
