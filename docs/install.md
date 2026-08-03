# Installing UrsaOS

UrsaOS provides one graphical **Try & Install** image based on Niri and Dank
Material Shell. The primary installer is Calamares. It copies the tested live
squashfs, removes live-only state and configures the installed system without
requiring an Arch mirror during installation.

## Requirements

- x86_64 processor
- UEFI firmware with Secure Boot currently disabled
- GPT-capable target disk
- at least 2 GiB RAM
- at least 12 GiB free storage
- graphics hardware capable of a modern Wayland session

Legacy BIOS/CSM and MBR installation are intentionally unsupported.

## Live system

Choose **UrsaOS starten — Deutsch** or **Start UrsaOS — English** in the native
text GRUB menu. The choice applies the live locale and keyboard layout before
greetd starts the ephemeral user `ursa` directly in Niri+DMS.

Networking is owned by NetworkManager. The DMS network pages handle common
Wi-Fi, Ethernet and VPN tasks; **Advanced Network Settings** opens the full
NetworkManager connection editor.

For recovery, choose **Advanced options → Safe console**. The boot parameter
`ursaos_console=1` deliberately skips greetd and keeps a root console path.

## Guided installation

Open **Install UrsaOS** in the live launcher or run:

```bash
ursaos-install
```

The guided defaults are:

| Area | Default |
|------|---------|
| Desktop | The running UrsaOS Niri+DMS live payload |
| Boot | UEFI + GPT + native text GRUB |
| Filesystem | Btrfs with `@`, `@home`, `@cache`, `@log` and optimized mount options |
| Kernel | `linux` plus recommended optional `linux-lts` |
| Snapshots | Snapper recommended; Timeshift or none are alternatives |
| Login | DankGreeter; `tuigreet`/`agreety` remain recovery fallbacks |
| Shell | Fish for the created user |
| Software manager | BearHub recommended but independently removable |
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
| BearHub | Enabled | Keeps the pinned UrsaOS graphical package manager |
| Paru / AUR | Disabled | Keeps Paru and `base-devel`, creates `/etc/ursaos/aur-enabled` and enables BearHub's AUR backend when BearHub is present |

Yay is not shipped. AUR packages are unsupported user-maintained software;
inspect every PKGBUILD before building it.

## Installation flow

```text
Live Niri+DMS → Calamares
              → locale + keyboard + disk + snapshot policy
              → user and root-password choice
              → copy tested squashfs
              → target initramfs + GRUB + NetworkManager + greetd
              → remove Archiso/live/installer state
              → reboot → DankGreeter → UrsaOS Niri → Niri+DMS
```

Calamares runs `prepare-target` before initcpio and `finalize-target` before
unmounting. This order is essential: the target must not retain Archiso hooks,
the live autologin, passwordless live sudo or installer packages.

## After reboot

```bash
cat /etc/os-release
getent passwd "$USER"
pacman-conf --repo-list
systemctl status NetworkManager greetd
systemctl --user status niri.service dms.service
```

Expected identity and repositories include `ID=ursaos` and
`core`, `extra`, `multilib`, `ursaos`. The created user's login shell is
`/usr/bin/fish`.

Installed custom packages can be inspected with:

```bash
pacman -Q ursaos-base ursaos-keyring ursaos-update \
  ursaos-dms-shell ursaos-dsearch ursaos-dankcalendar \
  ursaos-desktop-niri
```

Depending on installer choices, `linux-lts`, `ursaos-bearhub` and
`ursaos-paru` may also be present.

Use one complete Arch transaction for updates:

```bash
sudo pacman -Syu
```

## Validated Beta 1 path

The UEFI candidate `ursaos-2026.08.02-x86_64.iso`, containing
`ursaos-installer 0.1.0-24`, successfully completed live boot, Calamares
installation, reboot, DankGreeter login and the Niri+DMS session on
2026-08-03.

Verified SHA-256:

```text
491df40ea01cd2a3933e8af026a7e524c8bd9c777529099a16e87433f93bad5f
```

## Advanced online fallback

`ursaos-install-advanced` starts the expert archinstall path. It downloads
packages from Arch mirrors and is not the normal offline-capable installation
workflow.

See also [`desktop-niri.md`](desktop-niri.md) and [`build.md`](build.md).
