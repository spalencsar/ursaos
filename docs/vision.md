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
2. **Desktop:** **Plasma** as the permanent standard from Beta 3; curated
   everyday apps, one fixed look (**UrsaOS Aurora**), SDDM greeter
3. **Delivery:** graphical archiso **Try & Install** image; Calamares copies
   the tested live system to disk (Plasma ISO:
   `sudo ./scripts/build-iso.sh plasma`)
4. **Install defaults:** Btrfs, an explicit Snapper / Timeshift / none choice,
   a package-owned UrsaOS GRUB theme with text fallback, NetworkManager and
   SDDM (Plasma) — Niri Beta 2 used greetd + DankGreeter
5. **Apps:** BearHub and BearWave ship as source-built UrsaOS packages on the
   Plasma stack and on `repo.ursaos.dev`
6. **Advanced path:** archinstall remains an online expert fallback, not the
   primary user experience
7. **Differentiation:** branding, defaults, custom packages and curated
   configs — not a fork of the Arch package tree
8. **Identity files:** maintain sources under `branding/`, deliver them through
   the `ursaos-base` package and its branding hook

## Edition history

| Edition | Desktop | Status |
|---------|---------|--------|
| Beta 1 / 2 | Niri + Dank Material Shell | Final Niri line; maintenance only |
| Beta 3+ | Plasma | **Active product line** |

## Non-goals (for now)

- Full package rebuild of Arch
- A full offline Arch package mirror on the ISO; the live squashfs is the normal installation payload
- Non-systemd init
- Supporting every hardware niche out of the box
- Parallel active development of Niri/DMS or COSMIC as equal product lines
