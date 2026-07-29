# Installing UrsaOS

The ISO boots into a complete graphical UrsaOS desktop without installing it.
The normal installer is Calamares. It copies the tested live squashfs to the
target, then removes all live-only state and configures the new user,
initramfs, NetworkManager, greetd and GRUB. An Arch mirror is not required.
Automatic partitioning uses Btrfs. The installer offers exactly one snapshot
policy: Snapper (recommended), Timeshift, or no snapshot manager.

## Overview

```text
Live ISO boot
  → choose Deutsch or English
  → automatic login as `ursa`
  → try Niri + DMS, browser, audio and networking
  → optional: open "Install UrsaOS"
  → ursaos-install (Calamares)
  → language + keyboard + disk + snapshot policy + user/root passwords
  → reboot → greeter → Niri + DMS  (ID=ursaos)
```

| Command / path | Role |
|----------------|------|
| `ursaos-install` | Primary graphical Calamares installer |
| `Install UrsaOS` | Live desktop launcher |
| `ursaos-install-advanced` | Online archinstall fallback for experts |
| `ursaos-install-base` | Only install `ursaos-base` into `/mnt` (manual path) |
| `/srv/ursaos/repo/` | Custom `ursaos-*` packages only; not an Arch mirror |

## Try the live desktop

Choose **UrsaOS starten — Deutsch** or **Start UrsaOS — English** in the
branded boot menu. The choice sets the locale, messages and keyboard layout
before greetd starts Niri+DMS as the ephemeral user `ursa`; no login is
required. Networking is managed through NetworkManager and can be configured
from DMS.

For recovery or unsupported graphics, open **Erweiterte Optionen** and choose
the safe console. It adds `ursaos_console=1` and intentionally skips the
graphical session. Speech output, memory testing and firmware tools are kept in
the same submenu so the normal boot path stays short.

## Guided install

Open **Install UrsaOS** in DMS, or run `ursaos-install` in a terminal.

### Defaults

- Payload: the running **UrsaOS Niri** live system (Niri + DMS)
- Greeter: greetd + tuigreet → ursaos-niri-session
- Kernel: **linux** with a fresh target initramfs
- Network: NetworkManager
- Bootloader: GRUB (UEFI and BIOS)
- Filesystem: Btrfs with `@`, `@home`, `@cache` and `@log` subvolumes
- Swap: a dedicated swap partition plus optional `@swap` support in the mount configuration
- Snapshots: Snapper (recommended), Timeshift, or none; never both managers
- Accounts: normal wheel user plus an explicit root-password choice
- Internet: optional for the normal installation

### Snapshot choices

| Choice | Installer result |
|--------|------------------|
| Snapper (default) | Requires Btrfs; creates the root configuration, grants the new user access, enables timeline/cleanup timers and `grub-btrfsd`, and keeps Btrfs Assistant |
| Timeshift | Removes Snapper, Btrfs Assistant and `grub-btrfs`; enables `cronie`; schedule and retention are configured on first launch |
| None | Removes both snapshot managers and their UrsaOS snapshot integration |

Manual partitioning may use another filesystem, but Snapper must not be
selected unless the root filesystem is Btrfs.

### Tips

- Create a normal user; `/etc/skel` supplies the Niri+DMS defaults.
- Review the disk summary carefully before confirming the destructive step.
- For the online expert flow, use `ursaos-install-advanced`; it runs archinstall
  and does not copy the live squashfs.

More: [`desktop-niri.md`](desktop-niri.md)

## Manual path

```bash
pacstrap -K /mnt base linux linux-firmware networkmanager sudo
genfstab -U /mnt >> /mnt/etc/fstab
ursaos-install-base /mnt
# then also: pacman -U /srv/ursaos/repo/ursaos-desktop-niri-*.pkg.tar.zst inside chroot if wanted
# bootloader, locale, users — Arch wiki
```

## After reboot

```bash
cat /etc/os-release    # ID=ursaos
pacman -Q ursaos-base ursaos-keyring ursaos-update ursaos-yay ursaos-paru ursaos-bearhub \
  flatpak starship ursaos-desktop-niri niri dms-shell-niri kitty
getent passwd "$USER"  # login shell: /usr/bin/fish
pacman-conf --repo-list # core, extra, multilib, ursaos
sudo pacman -Syu       # must verify official Arch package signatures normally
```

The UEFI default path through Calamares, Btrfs + Snapper, GRUB, tuigreet, user
login and the branded Niri+DMS desktop has been validated repeatedly. The
first public alpha used `ursaos-installer 0.1.0-10`; `0.1.0-11` added a
persistent target Pacman keyring. Version `0.1.0-12` also declares the Python
runtime directly, while the ISO build rejects stale or ABI-incomplete
Calamares packages. The BIOS path through MBR GRUB, reboot, login and Niri+DMS
has been validated after upgrading the running live environment from installer
`0.1.0-10` to `0.1.0-11`. The published alpha.2 ISO contains `0.1.0-12`, boots
through both BIOS Syslinux and UEFI GRUB, and completed a clean installation
through reboot, tuigreet login and Niri+DMS. The installed BIOS target also
completed `sudo pacman -Syu` successfully, confirming that the persistent
Arch keyring works. The next ISO rebuild includes `ursaos-installer 0.1.0-15`,
the dedicated `ursaos-keyring` and the persistent signed public repository;
that exact new ISO still requires its normal release-candidate installation
test.

## Build (developers)

```bash
./scripts/build-package.sh all
sudo ./scripts/build-iso.sh
```

See [`build.md`](build.md).
