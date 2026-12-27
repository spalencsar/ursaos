# Installing UrsaOS

The last public UrsaOS Beta image uses Plasma (Beta 3). There will be no later
Beta release with KDE Plasma. Taiga is the sole active development line and
has no ISO yet. This guide describes the existing Plasma image and its
Calamares install path for maintenance and existing users.

The Taiga installer prototype boots directly into a guided console flow. Its
whole-disk path and optional LUKS2 choice are described in
[`install-taiga.md`](install-taiga.md); no Taiga installer ISO has been built yet.

Niri + Dank Material Shell is retired. The old documentation remains in
[`desktop-niri.md`](desktop-niri.md) as an archive reference only.

## Requirements

- x86_64 processor
- UEFI firmware with Secure Boot currently disabled
- GPT-capable target disk
- at least 2 GiB RAM
- at least 12 GiB free storage
- graphics hardware capable of a modern Wayland session

Legacy BIOS/CSM and MBR installation are intentionally unsupported.

## Live system (last public Plasma Beta)

Choose **UrsaOS starten — Deutsch** or **Start UrsaOS — English** in the
UrsaOS GRUB menu. The choice applies the live locale and keyboard layout before
SDDM starts the ephemeral user `ursa` in Plasma. GRUB uses the package-owned
UrsaOS artwork and keeps a native console fallback for firmware or display
modes where graphics fail.

Networking is owned by NetworkManager (Plasma Network applet).

For recovery, choose **Advanced options → Safe console**. The boot parameter
`ursaos_console=1` deliberately skips the graphical greeter and keeps a root
console path.

## Guided installation (last public Plasma Beta)

Open **UrsaOS installieren** / **Install UrsaOS** on the live desktop or run:

```bash
ursaos-install
```

The guided defaults are:

| Area | Default |
|------|---------|
| Desktop | The running UrsaOS Plasma live payload |
| Boot | UEFI + GPT + UrsaOS GRUB theme with console fallback |
| Filesystem | Btrfs with `@`, `@home`, `@cache`, `@log` and optimized mount options |
| Kernel | `linux` plus recommended optional `linux-lts` |
| Snapshots | Snapper recommended; Timeshift or none are alternatives |
| Login | SDDM with UrsaOS greeter theme |
| Shell | Fish for the created user |
| Software manager | BearHub (part of the Plasma stack; Calamares may still offer related choices) |
| Radio | BearWave (part of the Plasma stack) |
| AUR | Disabled by default; optional Paru plus `base-devel` |
| Network during install | Optional |

Automatic Btrfs mounts use
`defaults,noatime,compress=zstd:3,discard=async,space_cache=v2`.

### Snapshot choices

| Choice | Result |
|--------|--------|
| Snapper | Root configuration, user access, cleanup/timeline timers, `grub-btrfsd` and Btrfs Assistant |
| Timeshift | Snapper integration is removed; Timeshift and `cronie` remain |
| None | Both snapshot managers and their integration are removed |

Do not select Snapper for a manually partitioned non-Btrfs root filesystem.

### Optional components

| Choice | Default | Result |
|--------|---------|--------|
| Linux LTS | Enabled | Keeps `linux-lts` beside `linux` and builds both initramfs presets |
| BearHub | Enabled | Keeps the pinned UrsaOS graphical package manager (`ursaos-bearhub`) |
| Paru / AUR | Disabled | Keeps Paru and `base-devel`, creates `/etc/ursaos/aur-enabled` and enables BearHub's AUR backend when BearHub is present |

Yay is not shipped. AUR packages are unsupported user-maintained software;
inspect every PKGBUILD before building it.

## Installation flow (Plasma)

```text
Live Plasma → Calamares
            → locale + keyboard + disk + snapshot policy
            → user and root-password choice
            → copy tested squashfs
            → target initramfs + GRUB + NetworkManager + SDDM
            → remove Archiso/live/installer state
            → reboot → SDDM → Plasma Wayland
```

Calamares runs `prepare-target` before initcpio and `finalize-target` before
unmounting. This order is essential: the target must not retain Archiso hooks,
live autologin, passwordless live sudo or installer packages.

The **UrsaOS installieren** desktop shortcut is live-only and is removed from
both the target user and `/etc/skel` during finalization. The keyboard layout
selected in Calamares is written for the installed Plasma/KWin session as well
as the X11 fallback.

## After reboot

```bash
cat /etc/os-release
getent passwd "$USER"
pacman-conf --repo-list
systemctl status NetworkManager sddm
```

Expected identity and repositories include `ID=ursaos` and
`core`, `extra`, `multilib`, `ursaos`. The created user's login shell is
`/usr/bin/fish`.

Installed custom packages can be inspected with:

```bash
pacman -Q ursaos-base ursaos-keyring ursaos-update \
  ursaos-desktop-plasma ursaos-plasma-theme ursaos-kara \
  ursaos-bearhub ursaos-bearwave
```

Depending on installer choices, `linux-lts` and `ursaos-paru` may also be
present.

Use one complete Arch transaction for updates:

```bash
sudo pacman -Syu
```

Signed UrsaOS packages come from `https://repo.ursaos.dev/$arch`.

## Historical Beta 1 artifact

The recorded candidate `ursaos-2026.08.02-x86_64.iso` was a Niri+DMS Beta 1
image (`ursaos-installer 0.1.0-24` on that media). It successfully
completed live boot, Calamares installation, reboot, DankGreeter login and the
Niri+DMS session on 2026-08-03.

Verified SHA-256:

```text
491df40ea01cd2a3933e8af026a7e524c8bd9c777529099a16e87433f93bad5f
```

Plasma Beta 3 images are built with `sudo ./scripts/build-iso.sh plasma` and
use a separate ISO name/checksum when published.

## Advanced online fallback

`ursaos-install-advanced` starts the expert archinstall path. It downloads
packages from Arch mirrors and is not the normal offline-capable installation
workflow.

See also [`desktop-plasma.md`](desktop-plasma.md),
[`desktop-plasma-iso.md`](desktop-plasma-iso.md) and [`build.md`](build.md).
