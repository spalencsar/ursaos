# UrsaOS — Vision

## Naming

- **UrsaOS** — public / pretty name  
- **`ursaos`** — technical ID (`os-release`, package prefixes, hostnames)  
- **Ursa** (Latin: bear) — ties into the Bear brand family without reusing app names such as **BearWave** (radio) or **BearHub**

Suggested release codenames (optional, constellation / bear-themed):

| Codename   | Notes                          |
|------------|--------------------------------|
| Ursa Major | First public milestone         |
| Bootes     | Neighbor of Ursa Major         |
| Arcturus   | Bright star in Bootes          |
| Kodiak     | Avoid “Polar” (other distro)   |

## Product family (context)

| Product   | Role              |
|-----------|-------------------|
| BearWave  | Radio app         |
| BearHub   | Software manager  |
| **UrsaOS**| Operating system  |

## Technical direction

1. **Base:** Arch Linux (pacman, rolling, AUR-compatible mindset)
2. **Desktop direction:** **Taiga** (Hyprland + Quickshell) is the sole active
   desktop development line and is intended to replace Plasma. Taiga is
   Pre-Alpha and has no public ISO yet.
3. **Current delivery:** the published Plasma Beta 3 remains the last Plasma
   Beta. No later Beta will ship KDE Plasma. Its existing installer and build
   sources remain available for maintenance.
4. **Install defaults:** Btrfs, an explicit Snapper / Timeshift / none choice,
   Limine for installed Taiga, UEFI systemd-boot for its installer ISO, and
   NetworkManager. Plasma Beta 3 retains its GRUB theme for maintenance.
5. **Apps:** BearHub and BearWave are source-built UrsaOS packages published
   on `repo.ursaos.dev`, but excluded from Taiga automatic installation.
   Taiga installs Paru and enables AUR by default; AUR packages are installed
   only when users request them.
6. **Advanced path (legacy Plasma):** archinstall remains an online expert
   fallback, not the primary user experience
7. **Differentiation:** branding, defaults, custom packages and curated
   configs — not a fork of the Arch package tree
8. **Identity files:** maintain sources under `branding/`, deliver them through
   the `ursaos-base` package and its branding hook

## Edition history

| Edition | Desktop | Status |
|---------|---------|--------|
| Beta 1 / 2 | Niri + Dank Material Shell | Retired historical editions |
| Beta 3 | Plasma | Last Plasma Beta; current public ISO, maintenance only |
| Taiga | Hyprland + Quickshell | Active Pre-Alpha development; ISO and release work remain |

## Non-goals (for now)

- Full package rebuild of Arch
- A full offline Arch package mirror on the ISO; the live squashfs is the normal installation payload
- Non-systemd init
- Supporting every hardware niche out of the box
- Shipping the retired Niri/DMS desktop or the stopped COSMIC experiment
- Publishing a new Beta with KDE Plasma
