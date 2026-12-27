# Building UrsaOS Taiga

UrsaOS Taiga is an **Arch Linux–based rolling distribution** built with
`archiso` (`uefi.systemd-boot` installer ISO → installed **Limine** system).

## Host prerequisites

```bash
sudo pacman -Syu --needed \
  archiso git base-devel pacman-contrib cargo qemu-desktop edk2-ovmf
```

> **Note:** The workspace may live on NFS, but `mkarchiso` work directories must
> stay on a local filesystem (default: `/var/tmp/ursaos-iso-work`).
> `scripts/build-package.sh` builds in `/tmp/` automatically.

## Package overview (`packages/pkgbuilds/`)

| Package | Role |
|---------|------|
| `ursaos-keyring` | Repository signing key and trust setup |
| `ursaos-base` | Branding (`os-release`, `lsb-release`, `issue`), Fish/Starship/Fastfetch defaults, `[multilib]` hook, `ursaos-logo.png` |
| `ursaos-update` | User-initiated updater (`pacman -Syu`) + notification-only user timer |
| `ursaos-paru` | Source-built AUR helper (`AUR` enabled by default on Taiga; packages remain user-invoked) |
| `ursaos-taiga-boot` | Limine sync (`ursaos-limine-sync`), `ursaos-btrfs-overlayfs` mkinitcpio hook, Pacman hook & systemd path |
| `ursaos-taiga-installer` | Direct offline `gum` TUI installer on `tty1` (`ursaos-taiga-install`) |
| `ursaos-desktop-hyprland` | Hyprland (`0.57+` Lua) + Quickshell Taiga shell (incl. animated screensaver + idle lock), SDDM theme, `/etc/skel/.config/hypr/hyprland.lua` |
| `ursaos-files` | Native dual-pane Taiga file manager with GVfs/network support, context menu, multi-select, drag & drop, properties, open-with and trash management |
| `ursaos-bearwave` | Source-built BearWave internet radio player (not auto-installed on Taiga) |

## Build workflow

```bash
# 1. Validate composed Taiga profile and required packages
./scripts/validate-profile.sh

# 2. Build all custom Taiga packages (or a single package)
./scripts/build-package.sh all
./scripts/build-package.sh ursaos-taiga-installer

# 3. Build the UEFI Taiga installer ISO
sudo ./scripts/build-iso.sh
```

Output is written to `out/`:
- `out/ursaos-taiga-YYYY.MM.DD-x86_64.iso`
- `out/ursaos-taiga-YYYY.MM.DD-x86_64.iso.sha256`
- `out/build-YYYYMMDD-HHMMSS.log`

## Test in a disposable UEFI VM

```bash
# Fresh offline installer VM (25G qcow2, OVMF, -nic none)
./scripts/test-taiga-vm.sh

# After installation, boot the installed disk without the ISO
./scripts/test-taiga-vm.sh boot

# Clean up /tmp/ursaos-taiga-vm
./scripts/test-taiga-vm.sh clean
```

## Publish packages & ISO

- **Packages:** `./scripts/publish-repo.sh` signs and uploads the latest Taiga
  packages to `https://repo.ursaos.dev/x86_64`.
- **ISO:** Upload `out/ursaos-taiga-*.iso` and `.sha256` to SourceForge
  (`ursas@frs.sourceforge.net:/home/frs/project/ursaos/<version>/`).
- **GitHub Release:** Create/update the release tag and attach the `.sha256`
  checksum file (ISOs > 2 GiB exceed GitHub's single-asset limit).

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `mkarchiso` fails with missing package | Check `comm -23` against `pacman -Ssq`; remove/replace dropped Arch packages |
| `mkarchiso` work dir error on NFS | Keep `URSAOS_WORK_DIR` on local disk (default `/var/tmp/ursaos-iso-work`) |
| Installer stops or shows error | Inspect `/var/log/ursaos-taiga-install.log` on `tty1` or `tty2` (`Ctrl+Alt+F2`) |
| Previous build residue | `sudo rm -rf /var/tmp/ursaos-iso-work` |
