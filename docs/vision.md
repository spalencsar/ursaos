# Vision

UrsaOS Taiga is an **Arch Linux–based rolling distribution** built by one
maintainer with focus, restraint, and visual consistency.

## Principles

1. **Arch-compatible** — standard `pacman`, rolling packages, no unnecessary
   forks.
2. **One cohesive desktop** — every Taiga surface (topbar, Settings, Task
   Manager, Snapshots, Store, Agents, Launcher, Overview, `ursaos-files`) follows
   the exact same calm 2-column design language (`#101514` / `#5db89e` /
   `#c9a66b`).
3. **Offline-capable installation** — the ISO installs the tested Taiga system
   directly to disk with optional **LUKS2**, without requiring internet or a
   full offline Arch mirror.
4. **Recoverable by default** — UEFI-only **Limine** + **Snapper** (`snap-pac`)
   + OverlayFS snapshot booting.
5. **User-controlled updates** — never silent or forced; `ursaos-paru` is
   available by default, AUR packages stay strictly user-invoked.
6. **Minimal custom surface** — prefer clean packaging and small scripts over
   heavy custom frameworks.

The previous KDE Plasma Beta 3 line is archived on branch
[`archive/plasma-beta3`](https://github.com/spalencsar/ursaos/tree/archive/plasma-beta3).
