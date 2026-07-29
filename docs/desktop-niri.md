# UrsaOS · Niri (Niri + DMS)

Default desktop edition for UrsaOS.

## Stack

| Component | Package / role |
|-----------|----------------|
| Compositor | `niri` |
| Shell | `dms-shell` via `dms-shell-niri` (Dank Material Shell) |
| Login | `greetd` + **tuigreet** → `ursaos-niri-session` |
| Audio | PipeWire + WirePlumber |
| Terminal | Kitty with UrsaOS defaults and Fish shell integration |
| CLI shell | Fish + Starship + Bat + official `pkgfile` command-not-found hook |
| Browser | Firefox |
| Software | BearHub, Flatpak, Yay and Paru |
| Files | Nautilus + GVfs/MTP + File Roller |
| Viewers | Loupe, Papers and Celluloid |
| Utilities | GNOME Text Editor and Calculator |
| Bluetooth | BlueZ backend enabled for DMS |
| Identity | `ursaos-base` |

## Install

The live ISO starts this complete desktop automatically as user `ursa`. To
install the tested live system:

```bash
ursaos-install
```

Calamares installs the same **UrsaOS Niri** payload that is running in the live
session. It does not download the desktop again from Arch mirrors. The
`ursaos-install-advanced` archinstall path remains available as an expert
fallback and does require network access.

Automatic installation uses Btrfs and lets the user select Snapper,
Timeshift, or no snapshot manager before account creation. Snapshot management
is independent of the Niri/DMS session.

The **Install UrsaOS** application is pinned in the live DMS session. It is
live-only and is not pinned on the installed target.

The live desktop does not open a terminal automatically. Use Super+T when a
terminal is wanted; the installed system retains its conditional emergency
fallback for a failed DMS service.

## After first login

1. **tuigreet** login screen (TUI) → user + password  
2. **Niri** starts; **DMS** as desktop shell (panel/launcher)  
3. UrsaOS wallpaper and dark DMS palette are preselected  
4. Super+Space — app launcher  
5. Super+T — terminal  
6. Kitty opens Fish with Starship; `cat` expands to the styled `bat`
   viewer and unknown commands can be resolved through `pkgfile`
7. Super+Comma — DMS settings (themes, dock, wallpaper; matugen available)

If you only get a black screen: boot with recovery, check `systemctl status greetd` and that `getty@tty1` is disabled.

The Calamares UEFI path and the BIOS/MBR install path have both been verified
through tuigreet, user login and the complete branded Niri+DMS desktop on the
installed system. The published alpha.2 ISO boots through both UEFI GRUB and
BIOS Syslinux.

## Config paths

| Path | Purpose |
|------|---------|
| `~/.config/niri/config.kdl` | Niri |
| `~/.config/niri/dms/` | DMS fragments (binds, layout, colors) |
| `~/.config/fish/config.fish` | Fish, Starship and command-not-found initialization |
| `~/.config/starship.toml` | UrsaOS prompt colors, layout and status modules |
| `~/.config/kitty/kitty.conf` | UrsaOS terminal colors, tabs and key bindings |
| `~/.local/state/DankMaterialShell/` | Initial DMS wallpaper/theme state |
| `/usr/share/backgrounds/ursaos/` | UrsaOS wallpapers |
| `/etc/skel/.config/niri/` | Defaults for new users |

Fresh Calamares and advanced installations use Fish as the account login
shell. Existing users upgrading `ursaos-base` are not changed automatically;
they can opt in with:

```bash
chsh -s /usr/bin/fish
```

Flatpak and both common AUR helpers (`yay`, `paru`) are installed as optional
user-facing software sources. AUR builds are not part of the supported Arch or
UrsaOS repositories; inspect their PKGBUILDs before installing them.

BearHub is installed from the pinned, license-preserving `ursaos-bearhub`
package rather than automatically from the AUR. Until UrsaOS has a public
signed package repository, a newer BearHub build is delivered with a new
UrsaOS package/ISO release; it is not silently replaced by an AUR package.

## Rebuild

```bash
./scripts/build-package.sh all
sudo ./scripts/build-iso.sh
```

## Minimal install (advanced)

Run `ursaos-install-advanced` and choose profile **UrsaOS**
(`ursaos_profile.py`) instead of **UrsaOS Niri**.
