# Changelog

All notable changes to **UrsaOS Taiga** are documented in this file.

> Previous releases (KDE Plasma `v0.1.0-beta.3` and earlier) are archived on
> branch [`archive/plasma-beta3`](https://github.com/spalencsar/ursaos/tree/archive/plasma-beta3).

## Unreleased — 2027-01-02

### Fixed

- **`ursaos-desktop-hyprland 0.1.0-197` (shell SDDM labels):**
  replaced the remaining `SDDM` references in `AboutPopup.qml`
  (`greetd & cage`), `Monitor.qml` (`greetd.service`), and `LockScreen.qml`
  comment.

## [v0.2.0-alpha.3] — 2027-01-02 (Greeter, Backup, Keepwell, Mullvad, Capture, DDC/Nightlight, BT bonding, Bar UX, Idle/DPMS, Editor)

### Verified

- **`ursaos-taiga-2027.01.02-x86_64.iso`** (2.9 GiB,
  SHA-256 `4dd35a5a40a9767c21fda0451dfa726b9aec8410d219987578a83b56aa2d027b`):
  clean blank-disk UEFI QEMU VM install + boot + `greetd` / `ursaos-greeter`
  login verified end-to-end (no SDDM, no `xorg-server`). Fixed prebuilt AUR
  staging for `hyprland-plugin-hyprbars` in `scripts/build-iso.sh`.

### Added

- **`ursaos-desktop-hyprland 0.1.0-196` (full SDDM removal):**
  removed the remaining `sddm` dependency and `/etc/sddm.conf.d/` +
  `/usr/share/sddm/themes/` install lines from `PKGBUILD`, and dropped legacy
  SDDM references from `ursaos-live-setup.service` and `prepare-live-user`.
  `xorg-server` is no longer pulled in for login; only `xorg-xwayland` remains
  for X11 apps inside Hyprland.

- **`ursaos-desktop-hyprland 0.1.0-195` (quiet `vt1` session handoff):**
  redirected `start-hyprland` stdout/stderr in `ursaos-hyprland-session` to
  `${XDG_RUNTIME_DIR:-/tmp}/ursaos-hyprland.log` so `vt1` stays clean black
  during the `greetd` → Hyprland handoff while keeping startup logs accessible.

- **`ursaos-greeter 0.1.0-4` (frameless fullscreen on all displays):**
  switched `app/shell.qml` from `FloatingWindow` to `Window`
  (`visibility: Window.FullScreen`, `flags: Qt.FramelessWindowHint | Qt.Window`)
  and exported `QT_WAYLAND_DISABLE_WINDOWDECORATION=1` in
  `ursaos-greeter-run` so Qt6 Wayland never draws a client-side titlebar or
  frame inside `cage`. Verified live on `macbook` (`MacBookAir7,2`, `1440×900`).

- **`ursaos-greeter 0.1.0-3` & SDDM replacement (`ursaos-taiga-installer 0.3.6-5`, Taiga ISO profile):**
  silenced `cage`/`quickshell` stdout/stderr on `vt1` in `ursaos-greeter-run`,
  filtered the session list in `greeter-ctl.py` to show only
  *UrsaOS Hyprland (Taiga)* (falling back to others if none exists), and
  replaced `sddm` with **`greetd` + `cage` + `ursaos-greeter`** in
  `archiso/taiga/packages.add`, `scripts/build-iso.sh`,
  `scripts/validate-profile.sh`, and `ursaos-taiga-install` (copies
  `/usr/share/ursaos/greeter/greetd.config.toml` → `/etc/greetd/config.toml`
  and enables `greetd.service`). Also added `ursaos-backup` to the default
  Taiga package list.

- **`ursaos-greeter 0.1.0-2` (`greetd` env, locale & visible error box):**
  passed `XDG_SESSION_TYPE=wayland`, `XDG_CURRENT_DESKTOP=Hyprland`, and
  `XDG_SESSION_DESKTOP=Hyprland` to `greetd` `start_session` via
  `shlex.split(exec_cmd)`, inherited `LANG` from `/etc/locale.conf`
  (`Sa · 2. Jan`), and rendered errors in a visible `Theme.dangerSoft` banner
  with dynamic card height. Verified live in UEFI QEMU VM (boot → login →
  `Super + Shift + E` → re-login).

- **`ursaos-greeter 0.1.0-1` (Wayland-native `greetd` + `cage` + Quickshell greeter):**
  new standalone package (`packages/pkgbuilds/ursaos-greeter`, registered in
  `scripts/build-package.sh` and `scripts/publish-repo.sh`) providing a
  100% Wayland-native login screen matching the Taiga §3.14 2-column card
  (`LockScreen.qml` / `sddm/theme/Main.qml`), a dependency-free Python
  `greetd` IPC helper (`greeter-ctl.py`), automatic `XKB_DEFAULT_LAYOUT`
  derivation from `/etc/vconsole.conf` (`ursaos-greeter-run`), empty-password
  submit guard, user/session cycling, and power buttons. SDDM stays active in
  the ISO profile until `ursaos-greeter` is verified in a VM.

- **`ursaos-desktop-hyprland 0.1.0-194` (`PolkitDialog` empty-submit guard):**
  blocked submitting empty passwords in `PolkitDialog.qml` and disabled the
  *Authentifizieren* button while the field is empty so accidental Return
  presses no longer burn a `pam_faillock` attempt.

- **`ursaos-backup 0.2.0-11` (Archive restore tip):**
  added a calm hint in the **Archive** tab recommending Vorta or `borg mount`
  for browsing or restoring individual files without staging a full archive.

- **`ursaos-backup 0.2.0-10` (built-in backup log tab):**
  added `ursaos-backup log [--lines N]` and a calm **Protokoll** tab in
  `ursaos-backup-gui` showing the latest 200 log entries (newest first) with
  `ERROR` (`Theme.danger`), `WARN` (`Theme.gold`), and `INFO`
  (`Theme.textMuted`) highlighting.

- **`ursaos-backup 0.2.0-9` (live progress for interactive runs):**
  added `--progress` to `borg create` when `sys.stdout.isatty()` is true so
  interactive terminal runs started from the GUI show live size, file count,
  and active path while `systemd` timer logs stay clean.

- **`ursaos-backup 0.2.0-8` (automatic network-mount detection):**
  `status --json` now inspects `/etc/fstab` and `/proc/mounts` (plus symlink
  target strings, never blocking on offline mounts) and reports
  `user_network_mounts` (`NFS`, `SMB`, `SSHFS`, `Rclone`, `WebDAV`). In both
  the setup wizard and **Was sichern**, network-backed folders are disabled
  and clearly labeled (*„Netzwerk-Mount (NFS) erkannt — wird nicht
  mitgesichert“*). Replaced the hardcoded NAS hint on *Dokumente* / *Projekte*
  with neutral local descriptions.

- **`ursaos-backup 0.2.0-2..7` (§3.14 alignment, target removal & 4-step setup wizard):**
  aligned `ursaos-backup-gui` pixel-for-pixel to `Settings.qml` (`radius: 0` +
  `Theme.bgGlass` on `FloatingWindow`, `anchors.margins: root.hideInnerClose ? 0 : 1`
  to eliminate the double border in Hyprland tiling, `Theme.bg` sidebar with
  `Layout.fillWidth: true` nav labels, borderless `Theme.surfaceActive`, flat
  header buttons, calm `Theme.accentSoft` primary buttons, fixed `18×18`
  checkbox `Layout.preferred*` sizes + `Layout.fillWidth: true` left-aligned
  card labels without noisy accent borders on checked cards, and muted section
  captions). Added
  2-click `Entfernen` / `Ziel entfernen` (`remove-config`) which removes local
  config/passphrase, disables the timer, and cleans stale `last-backup.json` /
  `last-backup.txt` without touching repository data. Replaced the unconfigured
  disabled buttons on **Übersicht** with a guided empty-state card and a
  4-step **Einrichtungs-Assistent** (`1 Ziel · 2 Inhalt · 3 Zeitplan · 4 Passphrase`).

- **`ursaos-backup 0.2.0-1` (Taiga §3.14 GUI & slim CLI backend):**
  removed the cramped `gum` setup wizard from `/usr/bin/ursaos-backup` (now a
  clean headless backend with `run`, `dry-run`, `status`, `list`, `check`,
  `extract`, `delete`, `init-repo`, and privileged `apply-json` stdin helper).
  Added native Taiga §3.14 2-column Desktop App **`ursaos-backup-gui`**
  (`FloatingWindow`, `Datensicherung` desktop entry) with 5 tabs:
  **Übersicht**, **Ziel** (local/USB, detected mounts, or `ssh://`, passphrase
  `0600`, safe repo detection before `init`), **Was sichern** (visual checkbox
  cards with descriptions & paths + extra paths), **Zeitplan** (schedule,
  retention, compression & timer toggle), and **Archive** (staging extract &
  confirm-first delete).

- **`ursaos-backup 0.1.0-2` (`gum`-TUI setup wizard):**
  added interactive `sudo ursaos-backup setup` using `gum` (Taiga palette)
  to pick the destination (existing `/mnt/*` mount, local folder/SSD, or
  `ssh://` URL), archive prefix, compression, securely set `BORG_PASSPHRASE`
  (`0600`), safely detect existing repos before ever offering `borg init`,
  and optionally run a dry-run and enable `ursaos-backup.timer`.

- **`ursaos-backup 0.1.0-1` (generic encrypted Borg backup CLI & systemd timer):**
  new package (`packages/pkgbuilds/ursaos-backup`) providing `/usr/bin/ursaos-backup`
  (`run`, `dry-run`, `status`, `list`, `check`, `extract`, `config`, `init-repo`),
  `ursaos-backup.service`, `ursaos-backup.timer` (daily `21:30`, `Persistent=true`,
  `RandomizedDelaySec=15m`), and `logrotate` rule. Zero hardcoded destination
  IPs, usernames, or paths — configured per machine via
  `/etc/ursaos-backup/config.json` (`0644`) and separate
  `/etc/ursaos-backup/borg.env` (`0600`). Atomic JSON status output, safe
  staging-only `extract`, auto-generated `pacman` package lists, and
  `--one-file-system`. Registered in `scripts/build-package.sh` and
  `scripts/publish-repo.sh`.

- **Per-workspace mode OSD fix (`ursaos-desktop-hyprland 0.1.0-185`) & `qmldir` fix (`0.1.0-183`):**
  registered `KeybindingsPopup` in `shell/qmldir` and switched
  `cycleWorkspaceMode()` to `triggerOsd("mode", ...)` so double-clicking a
  workspace shows the same mode overlay as `Super + M`
  (`Workspace N: Floating / Scrolling / Tiling`).

- **Compact logo pill, unified workspace capsule & per-workspace mode (`ursaos-desktop-hyprland 0.1.0-184`):**
  replaced the `● UrsaOS` text pill with a compact `28×28` `ursaos-logo.png`
  button in `Bar.qml`; grouped workspaces `1–5` into one calm Taiga capsule
  (subtle dot under occupied spaces instead of heavy gold rings); double-click
  any workspace to cycle `tiling` → `scrolling` → `floating` per workspace
  (persisted in `workspaceModes` in `~/.config/ursaos/hypr-settings.json`).
- **Keybindings cheat-sheet, Wi-Fi QR/password & service restart helpers (`ursaos-desktop-hyprland 0.1.0-182`, `ursaos-keepwell 0.1.0-4`):**
  added searchable `KeybindingsPopup.qml` (`Super + /`), Wi-Fi password
  reveal/copy + `qrencode` QR code in `NetworkPopup.qml` (`qrencode` added to
  `PKGBUILD` and `archiso/taiga/packages.add`), and 1-click confirm-first
  restart buttons (`Audio`, `Bluetooth`, `WLAN`, `Shell`) in `KeepwellPopup.qml`.
- **Monitor hotplug watcher & Btrfs hibernation helper (`ursaos-desktop-hyprland 0.1.0-181`):**
  added `/usr/bin/ursaos-monitor-watch` (listens on Hyprland `.socket2.sock`
  for `monitoradded`/`monitorremoved` and triggers `ursaos-clamshell sync`,
  autostarted via `hyprland.lua`) and `/usr/bin/ursaos-hibernation`
  (`status`/`setup`/`remove` for Btrfs/LUKS2 swapfile + exact Limine
  `resume=`/`resume_offset=` hints).
- **`ursaos-keepwell 0.1.0-1` & bar hook (`ursaos-desktop-hyprland 0.1.0-180`):**
  Taiga §3.14 security, privacy & system-care dashboard inspired by
  `keasbeexd.keepwell` (initially optional; now shipped by default via
  `archiso/taiga/packages.add` and `scripts/build-iso.sh`; 15 read-only checks across `Sicherheit`, `Datenschutz`,
  `Systempflege` with transparent command confirmation before opening a
  terminal), `pulse` icon pill in `Bar.qml` (distinct from Mullvad's shield).
- **Bluetooth battery badges & laptop clamshell (`ursaos-desktop-hyprland 0.1.0-179`):**
  parsed BlueZ `Battery Percentage` in `ControlCenter.qml` and `Settings.qml`
  to show color-coded battery pills on connected Bluetooth devices; added
  `/usr/bin/ursaos-clamshell` and `Lid Switch` bindings in `hyprland.lua`
  (disables internal panel when closed with an external monitor attached; safe
  no-op on desktops).
- **Top bar recording stop pill (`ursaos-desktop-hyprland 0.1.0-178`):**
  added a live pulsing `● REC MM:SS` pill in `Bar.qml` synced with
  `wf-recorder`; clicking it immediately stops the recording and saves the MP4.
- **Capture upgrade: OCR, QR scan & screen recording (`ursaos-desktop-hyprland 0.1.0-177`):**
  extended `/usr/bin/ursaos-screenshot` and `Screenshot.qml` with `Text (OCR)`
  (`tesseract deu+eng`), `QR-Scan` (`zbarimg`), and MP4 screen recording
  (`wf-recorder`, live elapsed timer & stop button, saved under
  `~/Videos/Aufnahmen`). Added dependencies to `PKGBUILD` and
  `archiso/taiga/packages.add`.
- **External monitor brightness (`ddcutil`) & night light (`hyprsunset`) (`ursaos-desktop-hyprland 0.1.0-176`):**
  added `ddcutil` and `hyprsunset` dependencies (plus `archiso/taiga/packages.add`
  and `/usr/lib/modules-load.d/i2c-dev.conf`); new `/usr/bin/ursaos-brightness`
  (`brightnessctl` on laptops, cached DDC/CI fallback on desktop monitors) and
  `/usr/bin/ursaos-nightlight` (`~/.config/ursaos/plugins/nightlight/config.json`).
  Wired into `ControlCenter.qml` and `Settings.qml` (`Displays` page).
- **Three display color modes (`ursaos-desktop-hyprland 0.1.0-175`):**
  replaced the binary HDR toggle with `8-Bit sRGB`, `10-Bit sRGB`
  (`bitdepth = 10` without HDR tone mapping, matching Omarchy's reference),
  and `HDR (10-Bit)` (`cm = 'hdredid'`, `sdr_max_luminance = 200`,
  `sdr_min_luminance = 0.005`).
- **HDR EDID colorimetry & brightness percentage labels (`ursaos-desktop-hyprland 0.1.0-174`):**
  switched HDR mode from raw `cm = 'hdr'` to `cm = 'hdredid'` with proper
  `sdr_max_luminance = 200` and `sdr_min_luminance = 0.005` (fixes blown-out
  SDR whites over HDMI); formatted `SDR-Helligkeit` chips as `50 %`–`120 %`.
- **HDR safe defaults & Hyprland 0.57+ Lua reload (`ursaos-desktop-hyprland 0.1.0-173`):**
  changed default HDR `sdrBrightness` from `1.2` to `1.0` with chips
  `0.5×–1.2×` to avoid washed-out whites on office/HDMI panels; removed the
  legacy `hyprctl keyword monitor` call (`unknown request` on Hyprland 0.57+
  Lua) and rely cleanly on `ursaos-user.lua` + `hyprctl reload`.
- **HDR toggle & exact scale precision (`ursaos-desktop-hyprland 0.1.0-172`):**
  stopped rounding `validScales()` with `.toFixed(6)` in `Settings.qml` so
  fractional divisors like `128/120` (`1.0666666666666667`) pass Hyprland's
  integer check on boot without warnings; added a per-monitor **HDR (10-Bit)**
  toggle and **SDR-Helligkeit** selector (shown when `hardwareDetails.hdr`
  is `true`) persisted in `ursaos-user.lua` (`bitdepth = 10`, `cm = 'hdr'`,
  `sdrbrightness`).
- **Mullvad popup full feature set (`ursaos-desktop-hyprland 0.1.0-169`):**
  - Fixed `mullvad tunnel set quantum-resistant` CLI syntax (Mullvad 2026.6).
  - Removed the 40-city cap in `Standorte`; added favorites (`★`), recents
    (`~/.local/state/ursaos/plugins/mullvad/state.json`), and inline
    WireGuard relay hostname expansion per city.
  - Added live auto-refresh while open (`1.2s` during transitions, `3s` idle),
    account expiry warning banner (`≤ 3` days), and world map hover tooltip.
  - Added clickable copy pills for IPv6, relay name, and endpoint, plus
    `DAITA` and `MH` protocol badges.
  - Extended `Optionen` with `DAITA`, `IPv6 im Tunnel`, `Multihop`, all 6 DNS
    content blockers (`3×2` grid), `Custom DNS` input, and `Split-Tunneling`
    count/clear.
  - Added WireGuard key fingerprint/creation date and `Rotieren` button in `Konto`.
- **Mullvad popup badge sizing & disconnected location label (`ursaos-desktop-hyprland 0.1.0-168`):**
  fixed `RowLayout` sizing (`Layout.preferredWidth`/`Layout.preferredHeight`) on
  the IPv4, `PQ`, and `LAN` badges so the IP never overflows its container;
  when disconnected, the exit selector now reads `VPN-STANDORT` /
  `Standort wählen …` instead of displaying the unprotected ISP location.
- **Mullvad popup upgrade (`ursaos-desktop-hyprland 0.1.0-167`):**
  extended `mullvad-ctl.py` and `MullvadPopup.qml` with live IPv4/IPv6
  (click-to-copy via `wl-copy`), relay/server name pill over the world map,
  endpoint & WireGuard/PQ protocol details, device name in `Konto`, and a
  new `Optionen` tab with toggles for LAN sharing (`lan allow/block`),
  kill-switch (`lockdown-mode`), auto-connect, quantum resistance, and DNS
  content blockers (`Werbung`, `Tracker`, `Malware`).
- **Agents app fixes (`ursaos-desktop-hyprland 0.1.0-166`):**
  fixed Hermes AUR package names (`hermes-agent`,
  `hermes-agent-desktop-bin` / `hermes-agent-desktop` instead of nonexistent
  `hermes-cli`/`hermes-desktop`/`hermes-app`) in `Agents.qml`, and updated
  `collect-agents-usage.py` to detect `antigravity-ide`/`antigravity` and
  count real Antigravity session activity under `~/.gemini/antigravity/conversations/`.
- **Prevent spurious `shell.qml not found` reload popup on updates (`ursaos-desktop-hyprland 0.1.0-165`):**
  set `Quickshell.watchFiles = false` on `ShellRoot` so `pacman` replacing
  `/usr/share/ursaos/shell/shell.qml` during upgrades no longer triggers a
  transient failed hot-reload dialog.
- **`noto-fonts-emoji` included in `archiso/taiga/packages.add`:**
  added emoji font support so Brave/Chromium and desktop apps render emojis
  out of the box.
- **`gnome-keyring` included by default (`ursaos-desktop-hyprland 0.1.0-164`):**
  added `gnome-keyring` to `depends` and `archiso/taiga/packages.add` so
  browsers (Brave/Chromium) and desktop apps can store and decrypt cookies,
  tokens, and passwords via Secret Service out of the box.
- **`PolkitDialog.qml` polish (`ursaos-desktop-hyprland 0.1.0-163`) & `ursaos-pinentry 0.1.0-2`:**
  fixed word-wrapping (`Text.WordWrap` instead of `WrapAnywhere`), width
  (`500px`), and German `Passwort` prompt translation in `PolkitDialog.qml`;
  converted `ursaos-pinentry` to a centered `PanelWindow` overlay (never
  tiled full-screen) and fixed UTF-8 umlaut decoding in `assuan_unescape()`.
- **`PolkitDialog.qml` (`ursaos-desktop-hyprland 0.1.0-162`):**
  added a native Quickshell `Quickshell.Services.Polkit` §3.14 authentication
  dialog matching `ursaos-pinentry` (`hyprpolkitagent` remains in `depends` as
  `actionId` details, `Theme.accent` focus ring, password visibility
  toggle, and live palette/font sync).
- **`ursaos-pinentry 0.1.0-1` (Taiga §3.14 GPG password dialog):**
  new Assuan `pinentry` backend + pure-QML Quickshell dialog
  (`/usr/bin/ursaos-pinentry`) matching the live Taiga palette, fonts,
  radii, and password visibility toggle (`0600` temp file exchange, never
  passing passphrases via argv/env). Registered in `scripts/build-package.sh`
  and `scripts/publish-repo.sh`.
- **Fix `region` screenshot capture (`ursaos-desktop-hyprland 0.1.0-161`):**
  passed `stdin=subprocess.DEVNULL` to `slurp -d` in `ursaos-screenshot`
  so Quickshell's inherited stdin pipe never causes `slurp` to exit
  prematurely in region-selection mode.
- **Standalone `ursaos-screenshot` helper (`ursaos-desktop-hyprland 0.1.0-160`):**
  moved capture logic out of inline `python3 -c` in `Screenshot.qml` into
  `/usr/bin/ursaos-screenshot` (`grim` + `slurp` + `wl-copy` + `notify-send`),
  explicitly resets `captureProc.command` before launching, and logs any
  `stderr` output.
- **Screenshot overlay fixes & `Print` binding (`ursaos-desktop-hyprland 0.1.0-159`):**
  bound the `Print` (`Druck`) key in `hyprland.lua`, filtered window
  capture candidates to the active workspace, surfaced `slurp`/`grim`
  errors via `notify-send` instead of failing silently, and replaced the
  legacy `omarchy-files` folder button with `ursaos-files`.
- **Floating mode window sizing & cascading (`ursaos-desktop-hyprland 0.1.0-158`):**
  switching to `Floating` via `Super+M` or Settings now resizes oversized
  tiled windows down to at most `1160×740` (or `72%×74%` of the monitor's
  logical size) and places them centered with a slight cascade offset.
- **`ursaos-audio-default` (`ursaos-desktop-hyprland 0.1.0-157`):**
  switching audio output in `ControlCenter.qml` and `Settings.qml` now
  unmutes the target sink and moves active PulseAudio/PipeWire streams via
  `pactl move-sink-input` instead of only calling `wpctl set-default`.
- **`hyprland-plugin-hyprbars 0.57.2-4.1` staged in `packages/repo/`:**
  built and added `hyprland-plugin-hyprbars` to the local `[ursaos]` repo
  and `archiso/taiga/packages.add` so Floating-mode draggable titlebars
  (`◫ / □ / ✕`, drag without holding `Super`) are included on fresh Taiga
  installs without requiring a manual AUR build.
- **`pipewire-pulse` included by default (`ursaos-desktop-hyprland 0.1.0-156`):**
  added `pipewire-pulse` to `depends` and `archiso/taiga/packages.add` so
  PulseAudio-based apps, browsers, and tools work out of the box alongside
  native PipeWire.
- **System-wide Taiga `mimeapps.list` (`ursaos-desktop-hyprland 0.1.0-155`):**
  staged `/etc/xdg/mimeapps.list` mapping `application/pdf` → `ursaos-pdf`,
  `inode/directory` → `ursaos-files`, `image/*` → `ursaos-view`, archives →
  `ursaos-archive`, `audio/*` & `video/*` → `ursaos-media`, and text/code →
  `ursaos-edit` so PDFs and media open in Taiga apps instead of alphabetically
  falling back to `chromium.desktop`.

### Changed

- **`ursaos-edit` font size control (`0.1.0-6`):** added compact
  **`−` / `12px` / `+`** controls in the header bar plus `Strg++`/`Strg+=`,
  `Strg+-`, and `Strg+0` shortcuts scaling the editor, line-number gutter, and
  Markdown preview together.

- **`ursaos-edit` native file browser (`0.1.0-4`):** replaced the bare path
  input modal for **`Datei öffnen`** (`Strg+O`) and **`Speichern unter`**
  (`Strg+Shift+S`) with a Taiga §3.14 2-column file browser (`Home`,
  `Dokumente`, `Projekte`, `Downloads`, `Schreibtisch`, hidden-file toggle,
  parent navigation, clickable folders/files, and filename bar).

- **`ursaos-keepwell` shipped by default:** added `ursaos-keepwell` to
  `archiso/taiga/packages.add` and `scripts/build-iso.sh` (`TAIGA_PACKAGES`) so
  it is pre-installed on every fresh UrsaOS Taiga ISO/system instead of
  requiring manual installation.

### Fixed

- **Kitty unreadable solid-block folders (`ursaos-desktop-hyprland 0.1.0-193`):**
  gave `color2`/`color10` (green), `color4`/`color12` (blue), and
  `color5`/`color13` (magenta) distinct calm ANSI colors in
  `~/.config/kitty/ursaos-colors.conf` instead of aliasing green, blue, and
  cyan all to `p.accent` (which turned `ls` `ow=34;42` on `drwxrwxrwx` / NFS
  folders into unreadable solid blocks). Also added clean `LS_COLORS`
  (`ow=01;34:tw=01;34:st=01;34`) and `~/.local/bin` `PATH` to `config.fish`.

- **Agents `runInTerminal` `PATH` fix (`ursaos-desktop-hyprland 0.1.0-192`):**
  prepended `"$HOME/.local/bin"` to `PATH` inside `Agents.qml`'s
  `runInTerminal()` wrapper so `~/.local/bin` agents (`freebuff`, `gemini`,
  `claude`, `codex`, `opencode`, `copilot`) launch immediately without needing
  a session re-login.

- **Agents `~/.local/bin` detection & session `PATH` (`ursaos-desktop-hyprland 0.1.0-191`):**
  included `~/.local/bin` in `Agents.qml` `probeProc` (`shutil.which(..., path=...)`)
  and in `ursaos-hyprland-session`'s `PATH` so user-installed `npm` agents
  (`freebuff`, `gemini`, `claude`, `codex`, `opencode`, `copilot`) are detected
  and runnable immediately.

- **Agents `npm install -g` `EACCES` fix (`ursaos-desktop-hyprland 0.1.0-190`):**
  updated all 6 `npm` agent installers (`gemini`, `claude`, `codex`,
  `opencode`, `copilot`, `freebuff`) in `Agents.qml` to install into
  `--prefix "$HOME/.local"` instead of root-owned `/usr/lib/node_modules`.

- **Installer inherits archiso `do-not-suspend.conf` (`ursaos-taiga-installer 0.3.6-4`):**
  added `etc/systemd/logind.conf.d/do-not-suspend.conf` to the post-extract
  cleanup list in `ursaos-taiga-install` so fresh UrsaOS Taiga installs no
  longer inherit `HandleLidSwitch=ignore` / `HandleSuspendKey=ignore` from the
  live ISO. Also removed it live on `macbook` (`MacBookAir7,2`) and enabled
  `mbpfan.service` (`applesmc` + `coretemp`).

- **`ursaos-edit` native single-layer `TextEdit` cursor fix (`0.1.0-5`):**
  removed the dual-layer `RichText` syntax overlay and custom `cursorDelegate`
  in favor of a single native `PlainText` `TextEdit` with Qt's built-in
  blinking cursor and focus-guarded auto-scroll, permanently eliminating cursor
  drift, jitter, and disappearing cursor. Live side-by-side Markdown preview
  remains active.

- **`ursaos-edit` cursor alignment & Wayland clipboard (`0.1.0-3`):**
  (overlay alignment later superseded by `0.1.0-5` single-layer `TextEdit`)
  removed `<pre>`, `font-weight:bold`, and `font-style:italic` from
  `SyntaxHighlighter.js` (while preserving leading/consecutive spaces with
  `&nbsp;`) so the syntax-highlight overlay matches the plain-text `TextEdit`
  character-for-character with zero cursor drift. Added `wl-copy`/`wl-paste`
  clipboard helpers for `Strg+C`/`Strg+X`/`Strg+V` (plus `Strg+A`/`Z`/`Y`)
  and a Taiga §3.14 right-click context menu on the editor.

- **DPMS screen-off settings chips (`ursaos-desktop-hyprland 0.1.0-189`):**
  moved the **`Bildschirm aus`** chips in `Settings.qml` from a `Flow` (which
  ignored `Layout.preferredWidth`/`Height` and hid the chips) into the same
  card + `RowLayout` as **`Sperren nach`**.

- **DPMS screen-off after lock (`ursaos-desktop-hyprland 0.1.0-188`):**
  fixed a bug where locking the session (`root.locked = true`) disabled
  `IdleMonitor`, triggering `isIdle = false` → `endIdleCycle()` and cancelling
  the pending `idleScreenOffTimer`. `idleTimersActive` now stays enabled while
  locked (with a `lockGraceTimer` so showing `LockScreen.qml` does not cancel
  the timer), and manual locks (`Super + L`) also schedule DPMS screen-off
  after idle.

- **Security hardening (`ursaos-desktop-hyprland 0.1.0-187`):**
  added a `gdbus monitor` watcher for `org.freedesktop.login1.Manager.PrepareForSleep(true)`
  in `shell.qml` and lock-before-suspend in `Launcher.qml` so standby/hibernate
  always locks the session. Moved Wi-Fi QR output in `NetworkPopup.qml` from
  `/tmp/ursaos-wifi-qr.png` into `$XDG_RUNTIME_DIR` with `umask(0o077)` (plus
  symlink guard and `mkstemp` fallback). Replaced shell string concatenation in
  `Monitor.qml` (`restartService`) and `Snapshots.qml` (`delete`) with direct
  argument arrays.

- **Idle auto-lock & DPMS screen-off security (`ursaos-desktop-hyprland 0.1.0-186`):**
  enabled automatic locking by default (`lockTimeout: 300`, 5 min after idle /
  2 min after screensaver) and added a DPMS screen-off timer
  (`screenOffTimeout: 420`, 7 min) that **always locks the session before
  turning off the display** and wakes straight to `LockScreen.qml` on input.
  Added **`Bildschirm aus`** selector in `Settings.qml`.

- **Bluetooth pairing persistence (`ursaos-desktop-hyprland 0.1.0-170`):**
  added `/usr/bin/ursaos-bt-pair` keeping an active `NoInputNoOutput` BlueZ
  agent alive across `pair` → `trust` → `connect` and verifying `Bonded: yes`
  (removing stale `Paired: yes / Bonded: no` session entries automatically).
  Wired into `ControlCenter.qml` and `Settings.qml` so Bluetooth devices stay
  remembered across reboots and power-offs.

- **`ursaos-files 0.3.0-13` (mkdir focus, NFS delete fallback & sidebar trash menu):**
  fixed inline `Neuer Ordner` focus via `Qt.callLater` (and prevented
  `rootCard` from catching `Enter` while inline inputs are open), added
  `stderr` reporting to `opProc`, normalized `mkdir` target paths, added
  automatic `Endgültig löschen` fallback when `gio trash` is unsupported
  (e.g. NFS/SMB) plus `Shift+Entf` / context menu `Endgültig löschen`, and
  added right-click `Papierkorb leeren` on the sidebar `Papierkorb` entry.
- **`ursaos-files 0.3.0-12` (working mouse drag & drop + ghost badge):**
  fixed internal drag & drop to sidebar `Orte`, subfolders, and across
  split-view panes by calling `Drag.drop()` on release with a direct
  `dropPathsOnFolder()` fallback (previously `Drag.drop()` was never called,
  so drops silently did nothing), plus a floating Taiga drag ghost badge
  tracking the cursor across the entire window.
- **`ursaos-archive 0.1.0-7` (UTF-8 filename support for `bsdtar`):**
  switched `LC_ALL` from `C` (ASCII-only) to `C.UTF-8` across all
  `bsdtar` invocations in `archive_helper.py`, fixing
  `Pathname can't be converted from UTF-8 to current locale` on archives
  containing umlauts or non-ASCII filenames.
- **`ursaos-archive 0.1.0-6` (persistent loading & error views):**
  added visible loading and persistent wrapped error states in the main
  view (plus a 6s toast duration) so large archives show progress and
  `bsdtar` errors remain readable.
- **`ursaos-archive 0.1.0-5` (false-positive password prompt fix):**
  narrowed `is_pw_error()` to real passphrase/password error phrases and
  stopped scanning `bsdtar` `stdout` (which caused false password prompts
  whenever any archive member filename contained `password`/`encrypted` on
  a non-zero exit).
- **`ursaos-archive 0.1.0-4` (large archive timeouts):** raised
  `list_archive` timeout from 25s to 600s with proper `TimeoutExpired`
  handling and removed the 180s timeout cap for `extract`/`create` so
  multi-gigabyte archives (e.g. 15 GB `.tar.gz`) no longer abort silently.
- **`ursaos-archive 0.1.0-3` (URI decoding & reliable archive loading):**
  URL-decoded `file://` arguments in both the `ursaos-archive` launcher
  wrapper (`urllib.parse.unquote`) and `shell.qml` (fixing `%20`/umlauts
  from `%U`), added a `bsdtar -tf` fallback when verbose regex matching
  returns empty, moved `initFile` launch outside the theme `try/catch`,
  switched `helperProc` to `python3 -u` with `stderr` error surfacing and
  `Qt.callLater` restart safety.
- **`ursaos-files 0.3.0-11` (archive context menu, folder sizes & progress bar):**
  added `Hier entpacken`, `Im Archivmanager öffnen` (`ursaos-archive`),
  `Als ZIP komprimieren`, and `Als TAR.ZST komprimieren` to the context menu
  (`bsdtar` + optional `7z`/`unrar`), recursive folder size + file/folder
  counts to `Eigenschaften` (4s safety deadline, human-readable + exact
  bytes), and a live §3.14 floating progress bar for copy/move (chunked
  1 MiB copy with byte/percent readout) and extract/compress (indeterminate).
- **`ursaos-files 0.3.0-10` (multi-select drag & conflict/merge dialog):**
  fixed `Strg+A` + drag-and-drop collapsing the selection back to a single
  item on `onPressed` (now deferred to `onReleased` when no drag occurred,
  with `rootCard.forceActiveFocus()` and drag proxy position reset in both
  list and grid views), and added a §3.14 conflict dialog
  (*Abbrechen / Überspringen / Überschreiben*) with recursive folder merge
  (`_copy_merge` / `_move_merge`) instead of aborting on existing targets.
- **Dynamic valid display scale presets (`ursaos-desktop-hyprland 0.1.0-154`):**
  replaced the static scale list in `Settings.qml` with `validScales(res)`,
  computing only exact Hyprland `1/120` fractional scales for the active
  monitor resolution (e.g. `1.0×`, `1.07×`, `1.25×`, `1.33×`, `1.6×`,
  `1.67×`, `2.0×` on `2560×1440`), rendered in a wrapping `Flow` with
  compact rounded labels while applying the exact 6-decimal factor.
- **Bluetooth out of the box (`ursaos-desktop-hyprland 0.1.0-154`,
  `ursaos-taiga-installer 0.3.6-3`):** added `bluez` and `bluez-utils` to
  `ursaos-desktop-hyprland`'s `depends` and `archiso/taiga/packages.add`, and
  enabled `bluetooth.service` in `ursaos-taiga-install` (previously only
  `bluez-libs` was installed, so `bluetoothctl` and `bluetooth.service` were
  missing on both HP Pavilion Desktop TP01-1xxx and MacBookAir7,2).

### Removed

- **`xdg-desktop-portal-gnome` from `archiso/profile/packages.x86_64`:**
  removed the leftover GNOME portal backend that pulled in `nautilus`
  (GNOME Files) and its dependency tree on fresh Taiga installs.
  Taiga already ships `xdg-desktop-portal-hyprland` and
  `xdg-desktop-portal-gtk`. Explicitly added `gvfs` (used by
  `ursaos-files` via `gio mount` / `$XDG_RUNTIME_DIR/gvfs`, pulls in
  `udisks2`), `upower`, and `xdg-user-dirs` to `packages.x86_64` so they
  stay installed without `nautilus`.

### Added

- **`ursaos-netmount 0.1.0-2` (Taiga Netzwerk-Laufwerke):** packaged
  `netmount` CLI/`gum`-TUI (unmodified from `nfsmount`) together with a
  native Taiga §3.14 2-column Quickshell `FloatingWindow` frontend
  (`ursaos-netmount` + `ursaos-netmount.desktop`). Lists `/etc/fstab`
  `netmount` entries with live `findmnt` status without root, creates/removes
  NFS & SMB systemd-automount shares via `pkexec` and a stdin-JSON helper
  (`netmount_helper.py`, SMB passwords written atomically as root-owned
  `0600` files under `/etc/netmount/credentials` without touching argv/env),
  offers one-click *„In Dateien öffnen“* (`ursaos-files`), manual
  mount/unmount, delete confirmation modal, Systemcheck, and terminal TUI
  shortcut. Registered in `scripts/build-package.sh`, `scripts/publish-repo.sh`,
  and `archiso/taiga/packages.add`.
- **`ursaos-deskify 0.1.1alpha4-1` + `ursaos-webapps 0.1.0-1` (Web-App Generator):**
  packaged Deskify CLI/TUI (`ursaos-deskify`, provides `deskify`) and added a
  thin native Taiga §3.14 2-column Quickshell `FloatingWindow` frontend
  (`ursaos-webapps`). Reads `~/.local/share/deskify/apps/*.json` directly and
  wraps `deskify build / update / remove / doctor` via stdin-JSON helper
  (`webapps_helper.py`). Supports Chromium/Tauri backend toggle, isolated/shared
  profile scope, dark mode, fullscreen, frameless mode, app launching, editing,
  deletion, and live sync with `~/.config/ursaos/theme.json` + `hyprbars`.
- **`ursaos-media 0.1.0-2` (Taiga media player):** lightweight `mpv`-based
  audio & video player (`ursaos-media` + `ursaos-media.desktop` for
  `video/*`/`audio/*`). Reads live palette & font from
  `~/.config/ursaos/theme.json`, builds sibling folder playlists
  automatically, uses isolated `--config-dir=/usr/share/ursaos/media`, slim
  `osc` (`slimbox`), `hwdec=auto-safe`, `keep-open=yes`, German shortcuts, and
  `taiga-ui.lua` playlist/loop OSD helper.
- **`ursaos-pdf 0.1.0-2` (Taiga PDF viewer):** new lightweight native
  Quickshell `FloatingWindow` PDF reader (`ursaos-pdf` + `ursaos-pdf.desktop`
  for `application/pdf`). Uses `poppler` (`pdfinfo`, `pdftoppm`, `pdftotext`
  via `pdf_helper.py` with `/tmp/ursaos-pdf-cache` caching). Features
  fit-to-window default (`Passend`), manual zoom (`+`/`-`/`0`), page navigation
  (`←`/`→`/`PgUp`/`PgDown`), collapsible page sidebar, full-text search
  (`Ctrl+F`) with highlighted hit pages, 90° rotation (`R`), fullscreen (`F`),
  inline open modal (`Ctrl+O`), hover tooltips on all toolbar icons, status
  bar metadata, and live sync with `~/.config/ursaos/theme.json` + `hyprbars`.
- **`ursaos-archive 0.1.0-2` (Taiga archive manager):** new lightweight native
  Quickshell `FloatingWindow` archive manager (`ursaos-archive` +
  `ursaos-archive.desktop` for `.zip`, `.tar.*`, `.tar.zst`, `.7z`, `.rar`,
  `.iso`). Uses `bsdtar` (`libarchive`) with optional `7z`/`unrar` fallback
  (`archive_helper.py` reading JSON requests via stdin so passwords never
  appear in argv/ps/logs). Features folder navigation, search filter, checkbox
  multi-select, extract all/selected, create `.tar.zst`/`.zip`, double-click
  preview via `xdg-open`, path-traversal protection, masked in-memory password
  modal, hover tooltips on all toolbar icons, and live sync with
  `~/.config/ursaos/theme.json` + `hyprbars` floating mode.
- **`ursaos-edit 0.1.0-2` (Taiga text & Markdown editor):** new lightweight
  native Quickshell `FloatingWindow` editor (`ursaos-edit` +
  `ursaos-edit.desktop` for `text/plain`, `text/markdown`, Lua, JSON, TOML,
  YAML, Shell, Python). Features multi-tabs with unsaved dots, synchronized
  line-number gutter, monospace editing, pure-JS Taiga-palette **syntax
  highlighting** (`SyntaxHighlighter.js`: Config/INI/TOML, JSON/JSONC, YAML,
  Lua, Shell, Python, QML, Markdown, Markup), word-wrap toggle, find & replace
  (`Ctrl+F`/`Ctrl+H`), live split Markdown preview (`Ctrl+P`), inline
  open/save-as path modal, bottom status bar (`Z/S`, lines/chars, mode,
  `UTF-8`), hover tooltips on all toolbar icons, and live sync with
  `~/.config/ursaos/theme.json` + `hyprbars` floating mode.
- **`ursaos-view 0.1.0-2` (Taiga image viewer):** new lightweight native
  Quickshell `FloatingWindow` image viewer (`ursaos-view` +
  `ursaos-view.desktop` for `image/*` MIME types). Features zoom/pan,
  fit ↔ 100 % toggle, `←`/`→` folder navigation, 90° view rotation,
  transparency checkerboard toggle, collapsible info/EXIF sidebar (`I`),
  fullscreen (`F`), clipboard copy (`Ctrl+C` via `wl-copy`), live *„Als
  Wallpaper setzen“* (`W` via Quickshell IPC), trash (`Del` via `gio trash`),
  and live sync with `~/.config/ursaos/theme.json` + `hyprbars` floating mode.
  Registered in `scripts/build-package.sh` and `scripts/publish-repo.sh`.

### Changed

- **Launcher upgrade & icon theme fix (`ursaos-desktop-hyprland 0.1.0-149..152`):**
  - Added `QS_ICON_THEME=Papirus-Dark` and `QT_ICON_THEME=Papirus-Dark` to
    `hypr/hyprland.lua` so every `.desktop` app renders real Papirus-Dark icons
    on normal logins instead of falling back to 1-letter monograms.
  - Added configurable launcher state (`~/.config/ursaos/plugins/launcher/config.json`:
    search engine, web fallback toggle, `maxResults`, `emptyCmdCount`, custom
    `favorites` & `hidden`) and frecency history
    (`~/.local/state/ursaos/launcher-history.json`).
  - Added lightweight subsequence fuzzy matching, `Keywords=` / `id` search,
    quick prefixes (`>` commands, `?` web search, `=` calculator, `~`/`/` file
    browsing, `cb` clipboard history search via `cliphist`), and 10 new
    commands (window modes, theme switches, screensaver, suspend, Web-Apps).
  - Added **`Strg+K` action menu** (pin/unpin favorite, hide from default list,
    copy name/ID/path/command via `wl-copy`), hid noisy default entries
    (`software token`, `mpv media player`, `timeshift`), promoted `chromium` in
    default suggestions, fixed row alignment for apps without subtitles (e.g.
    `Threads`, `lftp`), fixed right-aligned tag column width (`66px`), and
    fixed a `MouseArea` layout-anchor warning in the footer.
  - Added `Einstellungen → Launcher` settings page (`Settings.qml`).
  - Removed redundant `timeshift` from future Taiga ISOs via
    `archiso/taiga/packages.remove` (Taiga uses Snapper + `snap-pac` + Limine).
- **`ursaos-webapps 0.1.0-10`:** added Browser/OS User-Agent presets,
  `TogglePill` sizing fix inside `Flow`, Chromium availability check +
  one-click install banner, `.desktop` `Exec=` launcher support, delete
  confirmation modal, hover tooltips, optional window width/height fields, and
  structured System-Check (`deskify doctor`) cards with German fix hints.
  Added `chromium`, `ursaos-view`, `ursaos-edit`, `ursaos-archive`,
  `ursaos-pdf`, `ursaos-media`, `ursaos-deskify`, and `ursaos-webapps` to
  `archiso/taiga/packages.add` so future USB ISOs include them out of the box.
- **Fresh-install polish (`ursaos-taiga-installer 0.3.6-2`, `ursaos-base 0.1.1-32`, `ursaos-desktop-hyprland 0.1.0-147`):**
  - Remove live-ISO `/etc/motd` („UrsaOS Taiga Installer“) during target cleanup so installed systems no longer show the installer banner on SSH/console login.
  - Rebuild `ursaos-base` (`0.1.1-32`) so `/etc/skel/.config/fish/config.fish` drops the `fastfetch` autostart (source was already updated, repo package was stale).
  - Stage Taiga `kitty.conf` to `/etc/skel/.config/kitty/kitty.conf` and run `ursaos-apply-taiga-terminal` once on first `hyprland.start` (marker `~/.local/state/ursaos/taiga-terminal.done`) so fresh installs immediately get Taiga Kitty, Starship & Fastfetch styling.
- **Bar updater auto-refresh (`ursaos-desktop-hyprland 0.1.0-153`):**
  watches `/var/log/pacman.log` via `FileView` (`watchChanges: true`, 4 s
  debounce timer) in `shell.qml` so the bar update indicator clears
  immediately after `pacman -Syu` / `ursaos-update` finishes instead of
  waiting up to 30 minutes for the next poll.
- **Bar updater / Store `Updates` sync fix (`ursaos-desktop-hyprland 0.1.0-146`):**
  unified pending update checks into a single shared state in `shell.qml`
  (`pendingUpdates`, `updatesUrsaCount`, `updatesOfficialCount`,
  `updatesAurCount`, `updatesFlatpakCount`, `updatesLoading`, `updatesRev`)
  using `StdioCollector` instead of `SplitParser` and checking `checkupdates`
  exit codes (`0`/`2`) so lock/timeout errors never overwrite known updates.
  `Packages.qml` now binds directly to `shellRoot.pendingUpdates` so clicking
  the bar pill shows the exact updates immediately without running a duplicate
  `checkupdates` process or flashing „Alles aktuell“.
- **Tileable & floating UrsaOS app windows (`ursaos-desktop-hyprland 0.1.0-135`):**
  converted `Settings.qml` (`Einstellungen`), `Packages.qml` (`Pakete`),
  `Monitor.qml` (`Systemmonitor`), `Snapshots.qml` (`Snapshots`),
  `AboutPopup.qml` (`Über UrsaOS`), and `Calculator.qml` (`Taschenrechner`) from
  fullscreen `PanelWindow` overlays into real Wayland `FloatingWindow` XDG
  toplevels (single instance outside `Variants`, independent `*Open` state in
  `shell.qml`). Added Hyprland `hl.window_rule` (`ursaos-float-utilities`) so
  `Über UrsaOS` and `Taschenrechner` open compact/floating/centered while
  `Settings`, `Packages`, `Monitor`, and `Snapshots` tile naturally side by
  side (still movable/resizable via `Super + LMB/RMB`). Also fixed a null-guard
  warning in `Packages.qml` update badge rendering. Verified live on `macbook`
  (`10.10.10.161`) via `hyprctl clients -j` (`0` QML warnings).
- **Unified XDG config layout (`ursaos-desktop-hyprland 0.1.0-126`, `ursaos-files 0.3.0-9`):**
  moved user configs out of `~/.local/state/ursaos/` into `~/.config/ursaos/`
  (`theme.json`, `wallpaper.txt`, `idle.json`, `hypr-settings.json`) and
  plugin configs into `~/.config/ursaos/plugins/<name>/` (weather location now
  lives at `~/.config/ursaos/plugins/weather/config.json`; removed the legacy
  `~/.local/state/omarchy/settings/weather.json` fallback). Pure caches and
  runtime state remain in `~/.local/state/ursaos/` (`changelog.md`,
  `plugins/opnsense/rates.json`).

### Added

- **Theme-linked wallpapers, configurable fonts & corner radius (`ursaos-desktop-hyprland 0.1.0-132`):**
  - Theme switching now updates the matching bundled wallpaper (`taiga.png`,
    `polar.png`, `obsidian.png`, `nordic.png`) automatically; optional
    *Mit Theme wechseln* toggle in *Einstellungen → Erscheinungsbild*.
  - Added lean KDE-style **Schriften** controls in *Erscheinungsbild*:
    system font pickers (`fc-list`) for `fontSans` and `fontMono`, size offset
    (`-1` to `+2`, scaling `fontXs`–`fontLg`/`fontClock`), and live preview.
    Syncs fonts to GTK (`gsettings`) and Kitty (`ursaos-colors.conf` +
    `SIGUSR1`).
  - Added **Rundungen** presets (`Eckig 0 px`, `Dezent 8 px`, `Taiga 16 px`)
    controlling both `Theme.radius*` and Hyprland `decoration:rounding`
    (fixed for Hyprland `0.57+` Lua: writes `ursaos-user.lua` + runs
    `hyprctl reload` instead of removed `hyprctl keyword`).
  - Converted **590** hardcoded `font.pixelSize` and **276** hardcoded card/button
    `radius` values across 22 shell QML files to reactive `Theme.fontOffset` /
    `Theme.radius*` tokens. Verified live on `macbook` (`10.10.10.161`) via
    `grim` (`0` QML warnings).
- **Typography & topbar contrast (`ursaos-desktop-hyprland 0.1.0-130`):**
  raised `textMuted` and `textDim` contrast across all four `Theme.qml`
  palettes (`taiga`, `polar`, `obsidian`, `nordic`), bumped base type tokens
  by `+1px` (`fontXs: 11`, `fontSm: 12`, `fontBase: 13`, `fontClock: 13`,
  `fontMd: 14`, `fontLg: 16`), raised `Bar.qml` pill height (`26` → `28px`) and
  icon sizes (`13` → `15px`), and moved inactive bar icons from `textDim` to
  `textMuted`.
- **Topbar update indicator (`ursaos-desktop-hyprland 0.1.0-129`):** added a
  subtle gold `refresh` pill in `Bar.qml` that appears only when pending
  updates exist (`updatesCount > 0`), expands with the count on hover, and
  opens the Store directly on the `Updates` tab. Runs a lightweight read-only
  check (`checkupdates` / `pacman -Qu`, `paru -Qua`, `flatpak remote-ls --updates`)
  shortly after login and every 30 minutes.
### Added

- **Kitty Taiga glass & framing polish (`ursaos-desktop-hyprland 0.1.0-145`):**
  updated `terminal/kitty.conf` and `shell.qml` live `ursaos-colors.conf` sync
  to match `Theme.bgGlass` (`background_opacity 0.90`), updated contrast palette
  (`#edf1ee` / `#adc0b9` / `#83968f`), airy padding (`window_padding_width 16 18`),
  `tab_bar_min_tabs 2` with rounded powerline tabs, and
  `hide_window_decorations yes`. Verified live on `macbook` (`10.10.10.161`)
  side-by-side with `Einstellungen` via `grim` (`0` QML warnings).
- **`Super + M` window mode cycle (`ursaos-desktop-hyprland 0.1.0-144`):**
  added `cycleWindowMode()` to `shell.qml` (`IpcHandler`) and bound
  **`Super + M`** in `hypr/hyprland.lua` (plus `Settings.qml` shortcut list)
  to cycle **Tiling → Scrolling → Floating**, showing a brief bottom-center
  `Osd.qml` pill (`Fenstermodus: …`). Keeps `Super + L` bound to lock screen.
  Verified live on `macbook` (`10.10.10.161`) via `grim` (`0` QML warnings).
- **Window mode switcher + `hyprbars` floating titlebars (`ursaos-desktop-hyprland 0.1.0-143`):**
  added a **`Fenstermodus (Hyprland)`** selector in *Einstellungen → Erscheinungsbild*
  switching between **Tiling** (`general.layout = 'dwindle'`), **Scrolling**
  (`general.layout = 'scrolling'`, native in Hyprland `0.57.2`), and **Floating**
  (`hl.window_rule` defaulting new windows to `float = true, center = true`).
  Unified `applyHyprSettings()` in `shell.qml` so gaps, monitors, input,
  rounding, and `windowMode` persist cleanly in
  `~/.config/ursaos/hypr-settings.json` and `~/.config/hypr/ursaos-user.lua`
  with `hyprctl reload`, and immediately toggles **already-open** windows
  between floating and tiled (keeping `Über UrsaOS` and `Taschenrechner`
  floating). When `/usr/lib/libhyprbars.so` (`hyprland-plugin-hyprbars`) is
  installed, Floating mode automatically enables themed titlebars (using live
  `Theme.bg` updated on `setTheme()`, `bar_title_enabled = false` so app
  sidebars keep their own icon+title cleanly with zero duplication), mouse-drag
  (no `Super` needed), double-click maximize, and crisp `◫` / `□` / `✕` buttons
  (`Noto Sans Symbols 2`, `size = 22`) across all apps while hiding the
  duplicate inner `×` and outer `card` border seam in UrsaOS `FloatingWindow`
  apps. Verified live on `macbook` (`10.10.10.161`) via `hyprctl plugin list`,
  `hyprctl configerrors` (empty), and `grim`.
- **Store `Updates` tab + inline update badges (`ursaos-desktop-hyprland 0.1.0-128`):**
  added a BearHub-inspired **`Updates`** source at the top of `Packages.qml`
  with live count badge and updates-first routing when pending updates exist.
  Checks `checkupdates` / `pacman -Qu` (split into `UrsaOS` vs. `Arch`),
  `paru -Qua` (`AUR`), and `flatpak remote-ls --updates` (`Flatpak`). Safe
  per-source actions: `System aktualisieren` (`ursaos-update` /
  `sudo pacman -Syu`, no partial upgrades), `AUR aktualisieren` (`paru -Sua`),
  and per-app or bulk `flatpak update`. Routed `toggleUpdates` (`shell.qml`)
  and `AboutPopup.qml`'s `Updates` button directly to this tab. Also marks
  packages with available updates inline inside **`UrsaOS Apps`** and all other
  tabs (gold `Update` badge, border highlight, `old → new` version, update CTA
  in the detail card). Verified live on `macbook` (`10.10.10.161`) via `grim`
  (25 updates: `UrsaOS 1`, `Arch 24`).
- **Wallpapers (`ursaos-desktop-hyprland 0.1.0-119`):** regrade `polar.png`
  (ice blue), `nordic.png` (frost + gold horizon), and `obsidian.png`
  (copper) from `taiga.png` so each palette is a distinct hue, not a
  second teal night. Same 2560×1440 silhouette, quiet sky for glass UI.
- **Wallpapers (`ursaos-desktop-hyprland 0.1.0-118`):** bundled Polar /
  Obsidian / Nordic files; Settings wallpaper picker lists every image in
  `/usr/share/ursaos/shell/wallpaper/`.
- **Mullvad VPN popup (`ursaos-desktop-hyprland 0.1.0-116`):** drop the extra
  footer rule and "N Standorte" caption (not used in other Taiga popups).
- **Mullvad VPN popup (`ursaos-desktop-hyprland 0.1.0-115`):** bar shield pill
  (only if the `mullvad` CLI is present), §3.14 card with connect/disconnect
  toggle, location search, city list (`mullvad relay list`), account login, and
  expiry line. Talks to `mullvad-ctl.py`. Not shipped as a Mullvad package.

## v0.2.0-alpha.2 — 2026-12-28

Second **UrsaOS Taiga** pre-release ISO. Installer and boot stack are unchanged
from alpha.1; the image now ships `ursaos-desktop-hyprland 0.1.0-114` and
`ursaos-files 0.3.0-8`.

### Added

- **File manager `ursaos-files 0.3.0-6` → `0.3.0-8`:** right-click context
  menu on items and empty space, multi-select (`Ctrl`/`Shift`+click,
  `Shift`+arrows, `Ctrl+A`), drag & drop onto folders, the other pane and
  sidebar places, `Open with …` dialog, properties dialog, duplicate/new
  file, internal clipboard (`wl-clipboard` dependency), trash confirmation
  and full trash management (restore, delete permanently, empty trash).
- **Optional `ursaos-opnsense` package (`0.1.0-9`) + `firewall` icon + `otf-font-awesome` (`ursaos-desktop-hyprland 0.1.0-125`):**
  added an optional, not-installed-by-default OPNsense firewall status board
  package (inspired by `CyberZenSec/omarchy-opnsense`, MIT): strictly read-only
  GET API helper (`opnsense-ctl.py`) with TLS certificate SHA-256 fingerprint
  pinning (plus explicit `http://` support when configured) aligned to OPNsense
  26.7 APIs (`/api/diagnostics/activity/getActivity`, `system_information`,
  `system_resources`, `interfacesInfo`, `getInterfaceStatistics`, `getArp`,
  `searchRule`, `pf_states`, `gateway/status`, `firmware/status`,
  `firewall/log?limit=50`). Uses XDG plugin paths
  (`~/.config/ursaos/plugins/opnsense/config.json`, mode `0600`, and
  `~/.local/state/ursaos/plugins/opnsense/rates.json`, plus
  `config.json.example`). Distinct single-view status board: WAN-IP + live
  RX/TX, 8-metric grid (`CPU`, `RAM`, `UPTIME`, `INTERFACES`, `GERÄTE`,
  `REGELN`, `STATES` with limit, `FIRMWARE`), gateways with explicit `up`/`down`
  status (hiding `~`/`-` delay/loss placeholders), firmware update badge, inline
  recent firewall log with rule labels, and clean Settings UX (summary card +
  `Verbindung ändern`/`Entfernen`). Loaded dynamically via `Loader.setSource`
  sharing the live `Theme` singleton, with initial `reveal` / fetch handled in
  `Component.onCompleted`, a dedicated `firewall` brick-wall vector icon in
  `Icon.qml` (keeping `shield` unique to Mullvad), and `otf-font-awesome`
  added locally to `ursaos-desktop-hyprland` dependencies. Verified live on
  `macbook` (`10.10.10.161`) against `https://10.10.10.1:8071` via `grim`.
- **Store `UrsaOS Apps` tab (`ursaos-desktop-hyprland 0.1.0-122`):** added a
  dedicated **`UrsaOS Apps`** source at the top of `Packages.qml` (`pacman -Sl ursaos`)
  so all packages from the signed `[ursaos]` repo (incl. `ursaos-bearwave`,
  `ursaos-files`, `ursaos-desktop-hyprland`, etc.) can be browsed, searched,
  installed, or removed in one place without maintaining a hardcoded list.
- **Taiga `MullvadPopup.qml` redesign (`ursaos-desktop-hyprland 0.1.0-121`):**
  rebuilt as a tabbed floating Taiga card (`Übersicht`, `Standorte`, `Konto`)
  matching live `Theme.*` palettes (`taiga`, `polar`, `obsidian`, `nordic`):
  added a quiet `Canvas` world map with real `(lat, lon)` relay markers parsed
  from `mullvad relay list` (click a dot to connect, active city ring),
  flush-right tunnel toggle, single-click location picker, and account
  login/logout (`cmd_logout` in `mullvad-ctl.py`). Dropped duplicate expiry
  and CLI warning boxes.
- **Keyboard backlight & OSD (`ursaos-desktop-hyprland 0.1.0-114`):** added
  `*kbd_backlight*` udev rule (`90-ursaos-backlight.rules`, `video` group),
  `XF86KbdBrightnessUp` / `XF86KbdBrightnessDown` keybinds in `hyprland.lua`,
  instant `showKbdBrightnessOsd` IPC handler (`kbdOsdProc`) + `KBD=` status
  polling in `shell.qml`, and gold `keyboard` OSD pill in `Osd.qml`. Verified
  on `MacBookAir7,2` (`smc::kbd_backlight`) with `grim`.
- **Taiga `AboutPopup.qml` (`ursaos-desktop-hyprland 0.1.0-113`):** redesigned
  as a dedicated OS info window (§3.14 2-column layout): removed redundant
  `Speicher`/`Netzwerk` tabs, added live rendered Markdown **Changelog** from
  GitHub (`raw.githubusercontent.com/spalencsar/ursaos/main/CHANGELOG.md`, lazy
  load + offline cache + refresh button + clickable links), **Betriebssystem**
  with Creator (Sebastian Palencsar), `ursaos-desktop-hyprland`/`Quickshell`/
  `Qt` versions, Arch/Limine/Btrfs/Snapper facts and links, fuller bug-report
  `Info kopieren`, direct **Updates** button in `Übersicht`, comfortable spacing
  below `Akku`, and clickable project/license links across all 15 third-party
  entries in **Lizenzen & Credits** (incl. Open-Meteo `CC BY 4.0`).
- **Taiga `WeatherPopup.qml` & bar weather hint (`ursaos-desktop-hyprland 0.1.0-110`):**
  responsive Open-Meteo weather card with pinned header/footer and interactive
  `Flickable` body (`contentHeight` fixed to include top/bottom margins — zero
  clipping and smooth scroll on smaller displays, zero scroll on `900p+`), 2-hour
  `minutely_15` rain strip, smooth Bezier 24h temperature curve with
  precipitation bars, 7-day proportional range bars with current-temperature
  marker, 4-metric grid (Wind + compass arrow + gusts, Humidity + dew point, UV
  max, European AQI), dotted sun arc with daylight duration, keyboard navigation
  (`↑↓`, `r`, `o`, `Esc`), and concise live bar hint (e.g. `Regen`,
  `Schauer ab 9 Uhr`).
- **Taiga `NetworkPopup.qml` (`ursaos-desktop-hyprland 0.1.0-106`):** dedicated
  floating Taiga §3.14 topbar popup (`topMargin: Theme.barHeight + 6`,
  `rightMargin: 14`, `radius: 16`, `Theme.bgGlass`, `1px` `Theme.border`; reverted
  experimental edge-docked drawer from `0.1.0-105`), with active Ethernet/Wi-Fi
  link, Settings → Network shortcut, Wi-Fi radio toggle, live 2-column
  Ping/Packet-Loss/RX/TX/Totals/IP/Gateway stats polled only while open,
  click-to-copy IP/Gateway via `wl-copy`, optional VPN toggle section,
  IPv4+IPv6 `DNS-ANBIETER` switcher (`DHCP`/`Cloudflare`/`Google`/`Manuell` via
  `nmcli`), and scrollable Wi-Fi list with disconnect & inline password. Fixed
  locale-safe `ping` parsing (`LC_ALL=C`, `<1 ms` formatting).

### Changed

- **Omarchy-style screensaver (`ursaos-desktop-hyprland 0.1.0-95`):** replaced
  the aurora/wallpaper/clock overlay in `Screensaver.qml` with a pure-QML
  `Canvas` Terminal-Text-Effects animation on a dark `Theme.bg` backdrop showing
  the solid 48×5 `URSAOS` block logo cycling through `rain`, `decrypt`, `beams`,
  `sweep`, `waves`, and `middleout`. Any key, click, wheel, or real pointer
  movement dismisses immediately.
- **Decoupled auto-lock (`ursaos-desktop-hyprland 0.1.0-95`):** default
  `lockTimeout` changed from `300` s to `0` (off) so the screensaver never
  locks the screen automatically. Auto-lock remains optional in Settings →
  Screensaver; `Super+L` still locks at any time.
- **Taiga icon theme (`ursaos-desktop-hyprland 0.1.0-98`):** added
  `papirus-icon-theme` as a dependency and set `Papirus-Dark` as default across
  `QS_ICON_THEME`, `QT_ICON_THEME`, GTK 3/4, and `gsettings`.
- **File manager icons (`ursaos-files 0.3.0-8`):** list and grid views now
  load `Papirus-Dark` file icons and **`folder-teal-*`** folder icons
  (`#12806a`/`#16a085`, matching Taiga `#5db89e`) with `Icon.qml` fallback.
  The left sidebar, toolbar, and dialogs remain monochrome (`Icon.qml`).
- **SDDM login & LockScreen (`ursaos-desktop-hyprland 0.1.0-99`):** redesigned
  `sddm/theme/Main.qml` and `shell/LockScreen.qml` as matching 2-column §3.14
  Taiga cards (`radius: 18`, `Theme.bgGlass`, compact `Fira Code` clock, flat
  password field with inline `→` submit button). `LockScreen.qml` now follows
  reactive `Theme.*` tokens and `shellRoot.wallpaperPath`.

### Fixed

- **Launcher deduplication (`ursaos-desktop-hyprland 0.1.0-96`):** added
  `dedupeApps()` in `Launcher.qml` to prevent duplicate app entries (e.g.
  multiple `Dateien` items), preferring `ursaos-*` IDs and filtering legacy
  `omarchyfiles`.
- `Agents.qml` warning `Unable to assign [undefined] to bool` (`0.1.0-87`).

### Published

- `repo.ursaos.dev` updated (`2026-12-28`): all 9 signed Taiga packages
  including `ursaos-desktop-hyprland 0.1.0-114` and `ursaos-files 0.3.0-8`.

### Verified

- Offline UEFI VM install of this ISO **passed**. **LUKS2** reached SDDM Taiga
  (`ursa` / Hyprland). Unencrypted Btrfs is the same installer path without
  cryptsetup.
- Bare-metal USB install of this ISO **passed** on **AMD Ryzen 7 4700G**
  (Renoir APU / Vega iGPU): unencrypted Btrfs and LUKS2, including reboot.

### ISO & Checksum

- **Download:** [SourceForge (`v0.2.0-alpha.2`)](https://sourceforge.net/projects/ursaos/files/v0.2.0-alpha.2/) *(2.8 GiB ISO; exceeds GitHub's 2 GiB asset limit)*
- **File:** `ursaos-taiga-2026.12.28-x86_64.iso`
- **SHA-256:** `6922a7465abad012eff140e81e7068838c5c32c2d5bc29a3ad4c6d60ab1553b2`

## v0.2.0-alpha.1 — 2026-12-27

First **UrsaOS Taiga** pre-release and clean cut on `main` (Taiga-only).

### Added

- **Taiga desktop (`ursaos-desktop-hyprland 0.1.0-86`):** Hyprland (`0.57+` Lua
  config) with pure-QML **Quickshell** shell, unified Taiga design tokens
  (`#101514`, `#5db89e`, `#c9a66b`), topbar with workspaces 1–5 and system tray,
  System Settings, Task Manager, Snapshots manager, Packages/Store
  (`pacman` / `AUR` / `Flatpak`), Agents usage/install center, Launcher, and
  cross-workspace Overview switcher (`Super+Tab`).
- **Native file manager (`ursaos-files 0.2.0-3`):** standalone dual-pane file
  manager with GVfs/network shares and responsive tiling.
- **Boot & snapshots (`ursaos-taiga-boot 0.1.0-5`):** UEFI-only **Limine**
  bootloader integration with automatic **Snapper** snapshots (`snap-pac` +
  `ursaos-btrfs-overlayfs`).
- **Direct offline installer (`ursaos-taiga-installer 0.3.6-1`):** boots
  straight into an Omarchy-style `gum` TUI on `tty1` (`uefi.systemd-boot`,
  `timeout 0`, `quiet systemd.show_status=false`) with separate keyboard layout
  selection, searchable timezones, compact `Feld | Wert` summary table, native
  arrow-key confirm toggle, optional **LUKS2**, animated installation screen,
  `snapper --no-dbus`, and explicit EFI payload verification.
- **VM test helper:** `scripts/test-taiga-vm.sh` for disposable offline UEFI
  QEMU/KVM installation and disk boot testing.

### Fixed

- Staged `/etc/skel/.config/hypr/hyprland.lua` in `ursaos-desktop-hyprland`
  so fresh accounts always launch the full Taiga desktop even if the upstream
  `Hyprland` session entry is selected in SDDM.
- Removed `systemd-time-wait-sync.service` from the Taiga ISO and installed
  target to prevent infinite offline boot hangs.
- Dropped removed Arch package `broadcom-wl` from the ISO package list.
- Passed explicit `-t btrfs` / `-t vfat` to installer mounts to eliminate
  harmless `EXT4-fs` kernel probe noise on `tty1`.
- Fixed `gum_filter` pre-filtering keymaps and timezones down to one item.
- Fixed unbuffered arrow-key reading (`os.read(fd, 1)`) in the installer
  confirmation toggle.

### Changed

- Streamlined `main`, `scripts/`, `README.md` and `archiso/README.md` to
  **UrsaOS Taiga** only; archived legacy Plasma, Niri, DMS, Calamares,
  `archinstall`, BearHub, BeautySolar and Kara files on `archive/plasma-beta3`.
- Enabled `ursaos-paru` and `/etc/ursaos/aur-enabled` by default on Taiga
  (AUR packages remain strictly user-invoked). BearHub and BearWave are not
  auto-installed.

### Verified

- Offline UEFI VM end-to-end installation **passed** for both **unencrypted
  Btrfs** and **LUKS2** (Limine → SDDM → full Taiga desktop).
- Limine `/Snapshots` OverlayFS boot and return to normal boot passed on
  `MacBookAir7,2` (snapshot `#82`).

### ISO & Checksum

- **Download:** [SourceForge (`v0.2.0-alpha.1`)](https://sourceforge.net/projects/ursaos/files/v0.2.0-alpha.1/) *(2.8 GiB ISO; exceeds GitHub's 2 GiB asset limit)*
- **File:** `ursaos-taiga-2026.12.27-x86_64.iso`
- **SHA-256:** `357800d9801e11511eccfd3dd009d3c53a30e80eacfdc4f2fbccdf7f0f10b403`
