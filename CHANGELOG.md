# Changelog

All notable project changes will be documented in this file. UrsaOS has not
made a stable release yet; published builds are development previews.

## Unreleased — Taiga Pre-Alpha

- Taiga (Hyprland + Quickshell) is the sole active development line and will
  replace Plasma. Beta 3 remains the last KDE Plasma Beta. Niri/DMS is retired.
- Added source for a direct console installer ISO and whole-disk installer
  prototype with optional LUKS2, offline filesystem copy and installed Limine.
  Its ISO build and full installation have not yet been verified.
- Taiga defaults to Paru/AUR; BearHub and BearWave are excluded from its
  automatic installation. AUR packages remain user initiated.

## v0.1.0-beta.3 — 2026-08-18

### Changed

- Updated `ursaos-bearwave` to upstream GitHub release **v1.3.0** (was local
  1.2.0 edition under `upstream/`). PKGBUILD now fetches the release tarball
  like BearHub; multi-desktop UI (Now Playing stage, My stations, responsive
  transport).
- Made `ursaos-bearwave` (and `ursaos-bearhub`) hard dependencies of
  `ursaos-desktop-plasma` so both ship with the Plasma standard stack (ISO
  package list, live repo staging, and Calamares copy-install).
- `scripts/publish-repo.sh` now also publishes the Plasma stack packages
  (`ursaos-desktop-plasma`, `ursaos-plasma-theme`, `ursaos-kara`) to
  `repo.ursaos.dev`.
- Updated `ursaos-bearhub` to upstream GitHub release **0.10.8-bearhub.1**
  (was 0.10.7-bearhub.7).
- Refreshed public and internal documentation for **Plasma as the standard
  desktop** (Beta 3+): new `docs/desktop-plasma.md`, install/build/roadmap/
  vision/README/release checklist/archiso README aligned; Niri docs marked
  final Beta 2.
- Successfully validated the complete Plasma E2E path on bare metal hardware:
  live boot → Calamares installation → reboot → SDDM login → Plasma Wayland
  session with UrsaOS Aurora look, Kara pager and all curated applications.
  The HP Pavilion Desktop TP01-1xxx with LTS kernel 6.18.44-1-lts was used
  for validation.

### Fixed

- Keyboard layout: German (or other) selection no longer stuck on English.
  Live Plasma now gets system XKB + `kxkbrc` from the boot language (not only
  greetd env). Install `finalize-target` re-asserts X11, vconsole, Plasma
  `kxkbrc`, environment.d, and SDDM greeter XKB from Calamares output.
- Plasma live/first login could show wallpaper only (no panel). Autostart now
  waits for plasmashell, applies look + panel, creates a panel if none exist,
  and restarts plasmashell once (`ursaos-apply-plasma-first-login`). Manual
  `plasmashell --replace` confirmed the shell restore path on the live ISO.
- Fixed a blank post-install screen (blinking cursor) on Plasma: the UrsaOS
  SDDM theme lacked `QtVersion=6`, so SDDM launched the Qt5 greeter without
  Qt5 libraries. Also set the greeter compositor to `kwin_wayland` instead of
  the unavailable default `weston`, and depend on `qt6-wayland`.
- Redesigned the UrsaOS SDDM greeter: load the branded wallpaper via
  `Qt.resolvedUrl`, replace the plain white SddmComponents fields with a dark
  glass login card, and keep session/power actions readable over the aurora
  background.
- Added the single fixed Plasma look **UrsaOS Aurora**: wallpaper-matched
  `UrsaOS` color scheme (deep navy + cyan accent), `org.ursaos.desktop`
  look-and-feel defaults, BeautySolar as the default icon theme, and a
  one-shot first-login apply (`ursaos-apply-plasma-look`). Opt-out:
  `~/.config/ursaos/keep-plasma-theme`.
- Fixed Global Theme applying the stock KDE wallpaper: Plasma only accepts
  wallpaper package ids under `/usr/share/wallpapers/`. Ship `UrsaOS` as a
  proper wallpaper package and set `Image=UrsaOS` in look-and-feel defaults.
- Added `ursaos-plasma-theme` with the full fixed Aurora stack: Sweet-based
  Plasma style, unmodified BonaFides-Rounded-Dark-Aurorae-6 window decoration,
  Kvantum Dark with cyan accent (no window translucency), and Layan-border-based
  cursors — wired through look-and-feel defaults and `ursaos-apply-plasma-look`.
- Preinstall the Kara workspace pager plasmoid (`ursaos-kara`, upstream
  `org.dhruv8sh.kara` v1.0.0) with the Plasma desktop stack, and place it on
  the default panel left of the task manager: Kickoff → 5px spacer → Kara
  (replacing the stock pager). Fixed UrsaOS appearance defaults: Pills 30×30,
  spacing 5, pill radius 3, Full-with-Line highlight, content colors
  `#4b3d8e` / `#04415e`, inactive pills keep full opacity.
- Persist the keyboard layout selected in Calamares into the installed system
  for Plasma Wayland: write `kxkbrc` (user, skel, `/etc/xdg`),
  `/etc/environment.d/90-ursaos-keyboard.conf`, and SDDM greeter
  `XKB_DEFAULT_*` variables. Calamares `configure.kwin` only affects the live
  installer session and does not create target Plasma layout config.
- Use the package-owned UrsaOS GRUB theme as the sole branded boot stage.
  Plymouth, its initramfs hook and `quiet splash` parameters are removed, so
  kernel and systemd text output remains visible after GRUB for transparent
  startup and recovery.
- Fixed installation from USB media on systems where Archiso automatically
  copies `airootfs.sfs` to RAM and unmounts `/run/archiso/bootmnt`. The
  installer now resolves both USB `copytoram` and optical/VM `bootmnt` layouts
  before Calamares starts.
- Removed the obsolete `memdisk` initramfs hook from the UEFI-only live profile;
  it required the legacy Syslinux `memdiskfind` binary and could leave the
  generated initramfs incomplete.

### Changed

- Defined the permanent Beta-3 Plasma-only edition in `archiso/plasma/`.
  Beta 2 remains the final Niri + DMS release; the Plasma ISO is selected
  explicitly with `sudo ./scripts/build-iso.sh plasma` and is composed from a
  local build copy without mutating the Beta-2 profile.

### Fixed

- Keyboard layout: German (or other) selection no longer stuck on English.
  Live Plasma now gets system XKB + `kxkbrc` from the boot language (not only
  greetd env). Install `finalize-target` re-asserts X11, vconsole, Plasma
  `kxkbrc`, environment.d, and SDDM greeter XKB from Calamares output.
- Plasma live/first login could show wallpaper only (no panel). Autostart now
  waits for plasmashell, applies look + panel, creates a panel if none exist,
  and restarts plasmashell once (`ursaos-apply-plasma-first-login`). Manual
  `plasmashell --replace` confirmed the shell restore path on the live ISO.
- Fixed a blank post-install screen (blinking cursor) on Plasma: the UrsaOS
  SDDM theme lacked `QtVersion=6`, so SDDM launched the Qt5 greeter without
  Qt5 libraries. Also set the greeter compositor to `kwin_wayland` instead of
  the unavailable default `weston`, and depend on `qt6-wayland`.
- Redesigned the UrsaOS SDDM greeter: load the branded wallpaper via
  `Qt.resolvedUrl`, replace the plain white SddmComponents fields with a dark
  glass login card, and keep session/power actions readable over the aurora
  background.
- Added the single fixed Plasma look **UrsaOS Aurora**: wallpaper-matched
  `UrsaOS` color scheme (deep navy + cyan accent), `org.ursaos.desktop`
  look-and-feel defaults, BeautySolar as the default icon theme, and a
  one-shot first-login apply (`ursaos-apply-plasma-look`). Opt-out:
  `~/.config/ursaos/keep-plasma-theme`.
- Fixed Global Theme applying the stock KDE wallpaper: Plasma only accepts
  wallpaper package ids under `/usr/share/wallpapers/`. Ship `UrsaOS` as a
  proper wallpaper package and set `Image=UrsaOS` in look-and-feel defaults.
- Added `ursaos-plasma-theme` with the full fixed Aurora stack: Sweet-based
  Plasma style, unmodified BonaFides-Rounded-Dark-Aurorae-6 window decoration,
  Kvantum Dark with cyan accent (no window translucency), and Layan-border-based
  cursors — wired through look-and-feel defaults and `ursaos-apply-plasma-look`.
- Preinstall the Kara workspace pager plasmoid (`ursaos-kara`, upstream
  `org.dhruv8sh.kara` v1.0.0) with the Plasma desktop stack, and place it on
  the default panel left of the task manager: Kickoff → 5px spacer → Kara
  (replacing the stock pager). Fixed UrsaOS appearance defaults: Pills 30×30,
  spacing 5, pill radius 3, Full-with-Line highlight, content colors
  `#4b3d8e` / `#04415e`, inactive pills keep full opacity.
- Persist the keyboard layout selected in Calamares into the installed system
  for Plasma Wayland: write `kxkbrc` (user, skel, `/etc/xdg`),
  `/etc/environment.d/90-ursaos-keyboard.conf`, and SDDM greeter
  `XKB_DEFAULT_*` variables. Calamares `configure.kwin` only affects the live
  installer session and does not create target Plasma layout config.
- Use the package-owned UrsaOS GRUB theme as the sole branded boot stage.
  Plymouth, its initramfs hook and `quiet splash` parameters are removed, so
  kernel and systemd text output remains visible after GRUB for transparent
  startup and recovery.
- Fixed installation from USB media on systems where Archiso automatically
  copies `airootfs.sfs` to RAM and unmounts `/run/archiso/bootmnt`. The
  installer now resolves both USB `copytoram` and optical/VM `bootmnt` layouts
  before Calamares starts.
- Removed the obsolete `memdisk` initramfs hook from the UEFI-only live profile;
  it required the legacy Syslinux `memdiskfind` binary and could leave the
  generated initramfs incomplete.

### Changed

- Defined the permanent Beta-3 Plasma-only edition in `archiso/plasma/`.
  Beta 2 remains the final Niri + DMS release; the Plasma ISO is selected
  explicitly with `sudo ./scripts/build-iso.sh plasma` and is composed from a
  local build copy without mutating the Beta-2 profile.

## 0.1.0-beta.1 — 2026-08-03

### Added

- Added the dedicated `ursaos-keyring` package and signed public package
  repository at `repo.ursaos.dev` for UrsaOS-owned package updates.
- Added `ursaos-update`, a manually started system updater plus a user timer
  that only checks for updates and displays desktop notifications.
- Added Fish as the default shell for new UrsaOS users with the official
  `pkgfile` command-not-found integration and database update timer.
- Added Fastfetch with the real UrsaOS PNG through Kitty's direct graphics
  protocol and a detailed hardware, desktop, storage and network overview
  and Starship with a distinctive three-line UrsaOS prompt as the default Fish
  startup; Flatpak remains an installed software source.
- Added source-built `ursaos-paru` as an explicit Calamares option while
  preserving its upstream GPL license notice.
- Added Bat with an interactive Fish abbreviation that visibly expands `cat`
  to `bat --style header,snip,changes` without replacing `/usr/bin/cat`.
- Replaced Alacritty with a branded Kitty configuration across Niri, DMS, the
  emergency fallback and the advanced archinstall profile.
- Added a compact everyday desktop set: Nautilus with MTP support, File Roller,
  Loupe, Papers, Celluloid, GNOME Text Editor and Calculator, plus common free
  archive tools.
- Polished the Nautilus file-manager integration: system MIME defaults, Super+E
  to open Files, tiled Niri window rules, dock pins for new users, and SMB
  support via `gvfs-smb`.
- Hid libadwaita/GTK CSD min/max/close under Niri via gschema,
  `gtk-decoration-layout`, and shared CSS
  (`/usr/share/ursaos/gtk-4.0/tiling-csd.css` imported from skel `gtk.css`);
  Super+Q closes windows instead of a titlebar X. The Niri session now repairs
  this import idempotently, and the packaged DMS GTK integration preserves it
  alongside user-authored CSS. Users can restore GTK window controls by
  creating `~/.config/ursaos/keep-gtk-window-controls`.
- Added BlueZ and its command-line utilities and enabled the Bluetooth service
  for the DMS Bluetooth controls.
- Added Pavucontrol and Blueman as the advanced audio and Bluetooth tools, with
  direct launch actions in DMS Audio settings and the Bluetooth detail.
- Added BearHub as the source-built `ursaos-bearhub` package and a recommended
  but removable Calamares option, including its upstream icon and XWayland
  launch integration.
- Added the optional `ursaos-bearwave` edition for Niri+DMS with native MPRIS
  integration and UrsaOS-specific non-Plasma presentation; updates are
  delivered through the signed UrsaOS repository.
- Added Linux LTS as a recommended additional-kernel installer choice.
- Added DMS optional features to the default desktop: Qt image-format plugins,
  Khal, Fprintd, the enabled DSearch user indexer and DankCalendar.
- Added pinned, MIT-license-preserving `ursaos-dsearch` and
  `ursaos-dankcalendar` packages.
- Added DankGreeter from the pinned DMS source as the installed graphical
  greetd frontend, while retaining tuigreet and agreety as recovery paths.
- Added three 1920×1080 UrsaOS wallpaper variants and selected the first
  aurora design for new DMS desktop and DankGreeter profiles.
- Added the pinned GPLv3 `ursaos-icons-beautysolar` package as an optional
  application, file and folder icon alternative.
- Extended DMS System → Users with an inline editor for existing accounts:
  display names use AccountsService/Polkit and passwords reuse the upstream
  DMS privileged backend. New accounts use Fish and require passwords with at
  least eight characters.

### Changed

- Integrated NetworkManager's advanced connection editor into every DMS
  network settings tab through one shared UrsaOS card. The status page no
  longer shows the action twice.
- Changed current development images to **UEFI-only**. Removed the
  `bios.syslinux` build mode, Syslinux menu/artwork/package and legacy Memtest
  payload; Calamares now refuses target preparation without UEFI firmware.
- Installed systems now persist the official `[ursaos]` Pacman repository;
  package signatures are mandatory and Calamares populates both Arch and
  UrsaOS keyrings in the target.
- Enabled Arch Linux's `[multilib]` repository in both the ISO build profile
  and the Pacman configuration used by the live and installed systems.
- Replaced the generic DMS package with `ursaos-dms-shell`, built from the same
  DMS 1.5.3 source with a minimal Arch-family registration for `ID=ursaos`.
- Changed both the UEFI live menu and Calamares-installed GRUB configuration
  from the previous plain text menu to a full UrsaOS graphical theme with
  composed artwork, bundled menu/font assets and fallback to GRUB's native
  console output.
- Set Papirus-Dark from the official Arch repository as the default GTK/Qt
  application and file icon theme without replacing DMS's internal glyphs.
- Changed automatic Btrfs mounts to
  `noatime,compress=zstd:3,discard=async,space_cache=v2`.
- Removed Yay and made AUR access opt-in. Paru, its required `base-devel`
  tools and BearHub's AUR backend are retained only when the user explicitly
  selects Paru/AUR in Calamares.

### Fixed

- Rebuilt `ursaos-installer` as `0.1.0-24` against Python 3.14 after the ISO
  preflight correctly rejected the previous archive's stale
  `libpython3.11.so.1.0` dependency.
- Ensured the DMS About page can always display the UrsaOS logo by requiring
  `ursaos-base>=0.1.1-12`, the first base package that owns the referenced
  branding PNG. This prevents upgraded desktops from retaining an older base
  package and showing an empty logo area.
- Prevented the currently logged-in DMS account from being deleted and avoided
  a separate modal user editor that could leave the control center blocking the
  Niri session.
- Restricted DankGreeter and its text fallback to the supported `UrsaOS Niri`
  session, preventing generic Niri and Hyprland entries from becoming the
  default and causing a failed or incomplete login.
- Calamares now removes the live-only Broadcom module override before building
  the target initramfs, allowing the packaged `wl` driver to claim devices such
  as the BCM4360 after installation.
- Desktop users in the `video` group can now control kernel-exposed keyboard
  backlights without root through a narrowly scoped udev rule and dedicated
  Niri key bindings.
- Rebuilt `ursaos-installer` as `0.1.0-13` against the current Arch Python ABI
  after the previous Calamares binary still required `libpython3.11.so.1.0`.
- ISO builds now create or replace the matching `.sha256` file, preventing an
  older release checksum from remaining next to a newly rebuilt ISO.
- Calamares removes copied Archiso systemd-networkd activation links and keeps
  NetworkManager plus its wait-online service as the sole installed network
  owner.

### Validation

- The current UEFI-only beta candidate completed the full core path: live boot,
  Calamares installation, reboot, DankGreeter login and a working Niri+DMS
  session.

## 0.1.0-alpha.2 — 2026-07-29

### Fixed

- ISO builds now rebuild stale UrsaOS packages and reject a Calamares binary
  with unresolved runtime libraries, preventing Python ABI mismatches.
- Calamares now replaces the temporary live Pacman keyring with a persistent
  target keyring, preventing `unknown trust` failures after installation; an
  installed BIOS target completed a full `pacman -Syu` successfully.

### Validation

- The release ISO boots through both UEFI GRUB and BIOS Syslinux.
- The BIOS/MBR installation path completed installation, reboot, login and the
  branded Niri+DMS desktop during development testing.

## 0.1.0-alpha.1 — 2026-07-28

### Added

- Graphical Niri + Dank Material Shell Try & Install live environment.
- Branded German/English GRUB and Syslinux boot paths with safe-console
  recovery.
- Calamares live-squashfs installer as the primary installation path.
- Btrfs automatic layout with Snapper, Timeshift or no snapshot manager.
- UrsaOS installer, desktop and base packages in a custom-only local repo.

### Changed

- Original UrsaOS project material is licensed under `GPL-3.0-or-later`.
- Archinstall is now an advanced online fallback instead of the normal user
  path.
- Package repository refresh and ISO staging are version-aware.
- DMS and installer branding use the UrsaOS identity and artwork.

### Fixed

- Calamares startup under Niri/Wayland and missing KDE runtime libraries.
- Target initramfs generation and required chroot virtual filesystems.
- Snapper configuration without a running target D-Bus.
- GRUB Btrfs boot failure caused by a sparse trailing kernel block.

### Validation

- A newly built ISO with `ursaos-installer 0.1.0-10` completed a clean UEFI
  installation without a live hotfix, through Btrfs + Snapper, GRUB, tuigreet
  and the branded Niri+DMS desktop.
- BIOS end-to-end installation remains pending.
