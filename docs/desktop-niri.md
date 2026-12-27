# Archive · Retired UrsaOS Niri + DMS

> **Retired source archive.** Niri + Dank Material Shell is not a supported
> UrsaOS edition, is not built by the project workflow and is not shipped.
> Taiga is now the sole active development line. Plasma Beta 3 remains the
> last Plasma Beta; see [`desktop-hyprland.md`](desktop-hyprland.md).

## Stack

| Component | Package / role |
|-----------|----------------|
| Compositor | `niri` |
| Shell | `ursaos-dms-shell` via `dms-shell-niri` (DMS 1.5.3 with UrsaOS distro detection) |
| Login | `greetd` + **DankGreeter** → `ursaos-niri-session`; `tuigreet`/`agreety` recovery |
| Audio | PipeWire + WirePlumber; Pavucontrol for advanced routing and app volumes |
| Terminal | Kitty with UrsaOS defaults and Fish shell integration |
| CLI shell | Fish + Starship + Bat + official `pkgfile` command-not-found hook |
| Browser | Firefox |
| Software | Flatpak; BearHub recommended and Paru/AUR optional in Calamares; BearWave optional (`ursaos-bearwave`) |
| Files | Nautilus (system MIME default, Super+E, tiled) + GVfs MTP/SMB + File Roller |
| Viewers | Loupe, Papers and Celluloid |
| Utilities | GNOME Text Editor and Calculator |
| Bluetooth | BlueZ backend for DMS; Blueman for advanced device management |
| DMS integrations | Qt image formats, DSearch, DankCalendar, Khal and Fprintd |
| Hardware controls | Brightnessctl plus group-scoped keyboard-backlight access |
| Icons | Papirus-Dark default; BeautySolar installed as an optional alternative |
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

Automatic installation uses optimized Btrfs defaults and lets the user select
Snapper/Timeshift/no snapshots, an additional Linux LTS kernel, BearHub and
explicit Paru/AUR access. Snapshot and software-source choices are independent
of the Niri/DMS session.

DMS keeps the common volume, device and Bluetooth controls in its shell. Its
audio settings link directly to **Pavucontrol** for application volumes,
profiles and complete routing; the Bluetooth detail links to **Blueman** for
pairing and advanced device management. Both tools are part of the default
Niri payload and also remain available through their regular application
entries.

The **Install UrsaOS** application is pinned in the live DMS session. It is
live-only and is not pinned on the installed target.

The live desktop does not open a terminal automatically. Use Super+T when a
terminal is wanted; the installed system retains its conditional emergency
fallback for a failed DMS service.

## GTK window controls

UrsaOS hides GTK/libadwaita client-side minimize, maximize and close controls
in the Niri edition because Niri owns window management through shortcuts such
as Super+Q. The shared rule is imported into the user's GTK4 stylesheet at
session start. This migration is idempotent: it preserves existing CSS and
does not replace user-managed symlinks. DMS also preserves the UrsaOS import
when it refreshes its color integration.

The rule is intentionally edition-wide. Nautilus 50 does not expose a stable,
application-specific CSS class for its main window, so scoping it to Nautilus
would require maintaining a downstream Nautilus patch. Users who prefer normal
GTK titlebar controls can opt out without editing package files:

```bash
mkdir -p ~/.config/ursaos
touch ~/.config/ursaos/keep-gtk-window-controls
```

Then remove the UrsaOS import from `~/.config/gtk-4.0/gtk.css` once and log in
again. Removing the marker re-enables the managed Niri integration.

## After first login

1. **DankGreeter** login screen → user + password; graphical launch failure falls back to tuigreet/agreety
2. **Niri** starts; **DMS** as desktop shell (panel/launcher)  
3. The `ursaos-greet-one` aurora wallpaper and dark DMS palette are preselected;
   two additional UrsaOS variants are available in the wallpaper directory
4. Super+Space — app launcher  
5. Super+T — terminal  
6. Kitty opens Fish with Starship; `cat` expands to the styled `bat`
   viewer and unknown commands can be resolved through `pkgfile`
7. Super+Comma — DMS settings (themes, dock, wallpaper; matugen available)

If you only get a black screen: boot with recovery, check `systemctl status greetd` and that `getty@tty1` is disabled.

The current product is UEFI-only. The Beta 1 candidate
`ursaos-2026.08.02-x86_64.iso` successfully completed live boot, Calamares
installation, reboot, DankGreeter login and the Niri+DMS session on
2026-08-03. The text path remains a deliberate recovery mechanism; a forced
fallback test and wider bare-metal coverage remain follow-up work.

The Niri edition exposes only **UrsaOS Niri** in DankGreeter. Generic Niri and
Hyprland session files installed as dependency payload are deliberately
filtered because they bypass the UrsaOS session wrapper or do not represent a
supported UrsaOS edition. The text recovery greeter starts the same fixed
`ursaos-niri-session` path and does not offer those unrelated sessions either.

## Config paths

| Path | Purpose |
|------|---------|
| `~/.config/niri/config.kdl` | Niri |
| `~/.config/niri/dms/` | DMS fragments (binds, layout, colors) |
| `~/.config/fish/config.fish` | Fish, Starship and command-not-found initialization |
| `~/.config/starship.toml` | UrsaOS prompt colors, layout and status modules |
| `~/.config/kitty/kitty.conf` | UrsaOS terminal colors, tabs and key bindings |
| `~/.local/state/DankMaterialShell/` | Initial DMS wallpaper/theme state |
| `/usr/share/backgrounds/ursaos/` | Original UrsaOS background plus three 1920×1080 greet variants |
| `/etc/skel/.config/niri/` | Defaults for new users |

Fresh Calamares and advanced installations use Fish as the account login
shell. Existing users upgrading `ursaos-base` are not changed automatically;
they can opt in with:

```bash
chsh -s /usr/bin/fish
```

Flatpak is installed from the official Arch repository. Paru is the sole
offered AUR helper and is installed with the required `base-devel` tools only
when explicitly selected in Calamares; Yay is not shipped. AUR builds are not part of the supported Arch
or UrsaOS repositories, so inspect their PKGBUILDs before installing them.

BearHub is recommended but independently optional in Calamares on the Niri
edition. It comes from the pinned, license-preserving `ursaos-bearhub` package
(currently **0.10.8**) rather than the AUR. Its AUR backend defaults to off and
is enabled only with the separate Paru/AUR choice. New tested BearHub builds
are delivered through the signed UrsaOS repository; they are not silently
replaced by an AUR package.

BearWave (`ursaos-bearwave`, upstream **1.3.0**) is available from the same
repository. On the archived Niri edition it remained optional; it is a hard
dependency of the last Plasma Beta 3 package `ursaos-desktop-plasma`.

UrsaOS also packages the optional DMS integrations as part of the standard
desktop. `kimageformats` adds AVIF/HEIF/JXL support, `khal` supplies the simple
calendar backend, and `ursaos-dankcalendar` supplies the full `dcal`
application. `ursaos-dsearch` installs `dsearch` and enables its systemd user
service globally so launcher file search works after login. `fprintd` provides
the software side of fingerprint support; actual enrollment still requires a
supported fingerprint reader. `ursaos-dms-shell` differs from the matching
upstream DMS release through small, reviewable UrsaOS integration patches. In
addition to registering `ID=ursaos` as an Arch-family system, DMS
**Settings → System → Users** can edit an existing account's display name and
password inline. Display names are changed through AccountsService and Polkit;
passwords use DMS's existing privileged backend. Newly created accounts use
Fish, require passwords with at least eight characters, and the current login
cannot be deleted from the UI.

Keyboard backlights exposed by the kernel as `*kbd_backlight*` are writable by
the `video` group. Calamares-created desktop users already belong to that
group, so DMS or `brightnessctl` can control supported devices such as the
Apple SMC keyboard backlight without a root helper. Niri maps
`XF86KbdBrightnessUp` and `XF86KbdBrightnessDown` to that control.

Papirus-Dark is the default freedesktop icon theme for GTK and Qt
applications, file dialogs, folders and MIME types. BeautySolar is installed
as an alternative and can be selected per user without changing DMS's own
Material interface glyphs:

```bash
gsettings set org.gnome.desktop.interface icon-theme BeautySolar
# restore the UrsaOS default:
gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark
```

## Historical build note

This edition is retired and is no longer a target of the current package or
ISO build scripts. The no-argument ISO command now builds the unverified Taiga
installer image.

## Minimal install (advanced)

Run `ursaos-install-advanced` and choose profile **UrsaOS**
(`ursaos_profile.py`) instead of **UrsaOS Niri**.
