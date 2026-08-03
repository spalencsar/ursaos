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
2. **Delivery:** graphical archiso **Try & Install** image with Niri+DMS; Calamares copies the tested live system to disk
3. **Install defaults:** Btrfs, an explicit Snapper / Timeshift / none choice, text-mode GRUB, NetworkManager and greetd+DankGreeter with text recovery
4. **Advanced path:** archinstall remains an online expert fallback, not the primary user experience
5. **Differentiation:** branding, defaults, custom packages and curated configs — not a fork of the Arch package tree
6. **Identity files:** maintain sources under `branding/`, deliver them through the `ursaos-base` package and its branding hook

## Non-goals (for now)

- Full package rebuild of Arch
- A full offline Arch package mirror on the ISO; the live squashfs is the normal installation payload
- Non-systemd init
- Supporting every hardware niche out of the box
