# Changelog

All notable changes to **UrsaOS Taiga** are documented in this file.

> Previous releases (KDE Plasma `v0.1.0-beta.3` and earlier) are archived on
> branch [`archive/plasma-beta3`](https://github.com/spalencsar/ursaos/tree/archive/plasma-beta3).

## Unreleased — 2026-12-29 (XDG config layout & Mullvad popup)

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
