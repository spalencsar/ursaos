// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Quickshell root — modular Taiga / Bear desktop shell for Hyprland.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

ShellRoot {
    id: root
    Component.onCompleted: Quickshell.watchFiles = false

    // Shared popup state: "" | "clock" | "control" | "launcher" | "power" | "about" | "weather"
    // Standalone FloatingWindow apps (tileable/movable via Hyprland)
    property string activePopup: ""
    property bool settingsOpen: false
    property bool packagesOpen: false
    property bool aboutOpen: false
    property bool monitorOpen: false
    property bool snapshotsOpen: false
    property bool calculatorOpen: false
    property bool mullvadAvailable: false
    property bool mullvadConnected: false
    property string mullvadLocation: ""
    property bool opnsenseInstalled: false
    property string opnsenseState: "unconfigured"
    property bool keepwellInstalled: false
    property string keepwellState: "ok"
    // Shared Launcher config & frecency state (~/.config/ursaos/plugins/launcher/config.json)
    property var launcherConfig: ({
        searchEngine: "duckduckgo",
        webFallback: true,
        maxResults: 20,
        emptyCmdCount: 8,
        favorites: [],
        hidden: []
    })
    property var launcherHistory: ({})

    function loadLauncherState() {
        if (!loadLauncherProc.running) loadLauncherProc.running = true;
    }

    function saveLauncherConfig(patch) {
        var next = Object.assign({}, root.launcherConfig, patch || {});
        root.launcherConfig = next;
        Quickshell.execDetached([
            "python3", "-c",
            "import json, os, sys; p = os.path.expanduser('~/.config/ursaos/plugins/launcher/config.json'); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'w').write(json.dumps(json.loads(sys.argv[1]), indent=2) + '\\n')",
            JSON.stringify(next)
        ]);
    }

    function recordLauncherApp(appId) {
        if (!appId) return;
        var key = String(appId);
        var next = Object.assign({}, root.launcherHistory);
        var cur = next[key] || { count: 0, last: 0 };
        next[key] = { count: Number(cur.count || 0) + 1, last: Math.floor(Date.now() / 1000) };
        root.launcherHistory = next;
        Quickshell.execDetached([
            "python3", "-c",
            "import json, os, sys; p = os.path.expanduser('~/.local/state/ursaos/launcher-history.json'); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'w').write(json.dumps(json.loads(sys.argv[1])) + '\\n')",
            JSON.stringify(next)
        ]);
    }

    function clearLauncherHistory() {
        root.launcherHistory = ({});
        Quickshell.execDetached([
            "sh", "-c", "rm -f \"$HOME/.local/state/ursaos/launcher-history.json\""
        ]);
    }

    Process {
        id: loadLauncherProc
        running: true
        command: [
            "python3", "-c",
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "cfg_p = home + '/.config/ursaos/plugins/launcher/config.json'\n" +
            "hist_p = home + '/.local/state/ursaos/launcher-history.json'\n" +
            "out = {'cfg': {}, 'hist': {}}\n" +
            "try:\n" +
            "    with open(cfg_p) as f: out['cfg'] = json.load(f)\n" +
            "except Exception: pass\n" +
            "try:\n" +
            "    with open(hist_p) as f: out['hist'] = json.load(f)\n" +
            "except Exception: pass\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.cfg && typeof d.cfg === "object") {
                        root.launcherConfig = Object.assign({
                            searchEngine: "duckduckgo",
                            webFallback: true,
                            maxResults: 20,
                            emptyCmdCount: 8,
                            favorites: [],
                            hidden: []
                        }, d.cfg);
                    }
                    if (d.hist && typeof d.hist === "object") {
                        root.launcherHistory = d.hist;
                    }
                } catch (e) {}
            }
        }
    }

    property int updatesCount: 0
    property var pendingUpdates: []
    property int updatesUrsaCount: 0
    property int updatesOfficialCount: 0
    property int updatesAurCount: 0
    property int updatesFlatpakCount: 0
    property bool updatesLoading: false
    property int updatesRev: 0
    property bool locked: false
    property int switcherStep: 1
    property string agentsPage: "overview"
    property string packagesSource: "official"

    // Shared live Theme & Wallpaper state
    property string wallpaperPath: "/usr/share/ursaos/shell/wallpaper/taiga.png"
    property bool syncWallpaperWithTheme: true
    property string windowMode: "tiling" // "tiling" | "scrolling" | "floating"
    property bool hyprbarsInstalled: false

    function saveThemeConfig() {
        var payload = {
            theme: Theme.themeId,
            fontSans: Theme.fontSans,
            fontMono: Theme.fontMono,
            fontOffset: Theme.fontOffset,
            cornerRadius: Theme.cornerRadius,
            syncWallpaper: root.syncWallpaperWithTheme
        };
        var py =
            "import json, os, sys\n" +
            "p = os.path.expanduser('~/.config/ursaos/theme.json')\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "with open(p, 'w', encoding='utf-8') as f:\n" +
            "    json.dump(json.loads(sys.argv[1]), f, indent=2)\n";
        Quickshell.execDetached(["python3", "-c", py, JSON.stringify(payload)]);
    }

    function syncExternalFonts() {
        var sansSize = Math.max(9, 10 + Theme.fontOffset);
        var monoSize = Math.max(9, 10 + Theme.fontOffset);
        var sansName = String(Theme.fontSans || "Inter").replace(/'/g, "");
        var monoName = String(Theme.fontMono || "Fira Code").replace(/'/g, "");
        var sh =
            "if command -v gsettings >/dev/null 2>&1; then " +
            "gsettings set org.gnome.desktop.interface font-name '" + sansName + " " + sansSize + "' >/dev/null 2>&1 || true; " +
            "gsettings set org.gnome.desktop.interface monospace-font-name '" + monoName + " " + monoSize + "' >/dev/null 2>&1 || true; " +
            "fi; " +
            "python3 -c \"import os, re\n" +
            "p = os.path.expanduser('~/.config/kitty/ursaos-colors.conf')\n" +
            "if os.path.isfile(p):\n" +
            "    s = open(p, encoding='utf-8').read()\n" +
            "    s = re.sub(r'^font_family .*\\n?', '', s, flags=re.M)\n" +
            "    s = re.sub(r'^font_size .*\\n?', '', s, flags=re.M)\n" +
            "    s = s.rstrip() + '\\nfont_family " + monoName + "\\nfont_size " + (11 + Theme.fontOffset) + "\\n'\n" +
            "    open(p, 'w', encoding='utf-8').write(s)\" >/dev/null 2>&1 || true; " +
            "pkill -USR1 kitty >/dev/null 2>&1 || true";
        Quickshell.execDetached(["sh", "-c", sh]);
    }

    function setFonts(sans, mono, offset) {
        Theme.applyTypography(sans, mono, offset);
        root.saveThemeConfig();
        root.syncExternalFonts();
    }

    function applyHyprSettings(patchObj) {
        var barBg = String(Theme.bg || "#101514").replace("#", "");
        var barFg = String(Theme.text || "#edf1ee").replace("#", "");
        var barFont = String(Theme.fontSans || "Inter").replace(/'/g, "");
        var py =
            "import json, os, subprocess, sys\n" +
            "sp = os.path.expanduser('~/.config/ursaos/hypr-settings.json')\n" +
            "os.makedirs(os.path.dirname(sp), exist_ok=True)\n" +
            "st = {}\n" +
            "if os.path.isfile(sp):\n" +
            "    try: st = json.load(open(sp))\n" +
            "    except Exception: pass\n" +
            "patch = json.loads(sys.argv[1])\n" +
            "for k, v in patch.items():\n" +
            "    if k == 'monitor':\n" +
            "        st.setdefault('monitors', {})[v['name']] = v\n" +
            "    else:\n" +
            "        st[k] = v\n" +
            "json.dump(st, open(sp, 'w'), indent=2)\n" +
            "lines = ['-- Auto-generated by UrsaOS Settings (do not edit manually)']\n" +
            "inp = []\n" +
            "if 'kb_layout' in st: inp.append(f\"kb_layout = '{st['kb_layout']}'\")\n" +
            "if 'sensitivity' in st: inp.append(f\"sensitivity = {st['sensitivity']}\")\n" +
            "tp = []\n" +
            "if 'natural_scroll' in st: tp.append(f\"natural_scroll = {'true' if st['natural_scroll'] else 'false'}\")\n" +
            "if 'tap_to_click' in st: tp.append(f\"tap_to_click = {'true' if st['tap_to_click'] else 'false'}\")\n" +
            "if tp: inp.append('touchpad = { ' + ', '.join(tp) + ' }')\n" +
            "cfg = []\n" +
            "if inp: cfg.append('input = { ' + ', '.join(inp) + ' }')\n" +
            "gen = []\n" +
            "if 'gaps' in st:\n" +
            "    g = int(st['gaps'])\n" +
            "    gen.append(f'gaps_in = {g}, gaps_out = {int(round(g * 1.6))}')\n" +
            "wm = str(st.get('windowMode') or 'tiling')\n" +
            "if wm == 'scrolling':\n" +
            "    gen.append(\"layout = 'scrolling'\")\n" +
            "else:\n" +
            "    gen.append(\"layout = 'dwindle'\")\n" +
            "if gen: cfg.append('general = { ' + ', '.join(gen) + ' }')\n" +
            "if 'rounding' in st:\n" +
            "    cfg.append(f'decoration = {{ rounding = {int(st[\"rounding\"])} }}')\n" +
            "if cfg: lines.append('hl.config({ ' + ', '.join(cfg) + ' })')\n" +
            "if wm == 'floating':\n" +
            "    lines.append(\"hl.window_rule({ name = 'ursaos-default-floating', match = { class = '.*' }, float = true, center = true })\")\n" +
            "    lines.append(\"local hb_path = '/usr/lib/libhyprbars.so'\")\n" +
            "    lines.append(\"local hb_f = io.open(hb_path, 'r')\")\n" +
            "    lines.append(\"if hb_f then\")\n" +
            "    lines.append(\"  hb_f:close()\")\n" +
            "    lines.append(\"  pcall(hl.plugin.load, hb_path)\")\n" +
            "    lines.append(\"  if hl.plugin and hl.plugin.hyprbars then\")\n" +
            "    lines.append(\"    hl.config({ plugin = { hyprbars = { enabled = true, bar_height = 28, bar_title_enabled = false, bar_color = 'rgb(" + barBg + ")', col = { text = 'rgb(" + barFg + ")' }, bar_text_font = 'Noto Sans Symbols 2', bar_text_size = 13, bar_text_align = 'center', bar_buttons_alignment = 'right', bar_part_of_window = true, bar_precedence_over_border = true, bar_padding = 12, bar_button_padding = 10, on_double_click = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \\\"maximized\\\", action = \\\"toggle\\\" })']] } } })\")\n" +
            "    lines.append(\"    hl.plugin.hyprbars.add_button({ bg_color = 'rgba(00000000)', fg_color = 'rgb(" + barFg + ")', size = 22, icon = '✕', action = [[hyprctl dispatch 'hl.dsp.window.close()']] })\")\n" +
            "    lines.append(\"    hl.plugin.hyprbars.add_button({ bg_color = 'rgba(00000000)', fg_color = 'rgb(" + barFg + ")', size = 22, icon = '□', action = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \\\"maximized\\\", action = \\\"toggle\\\" })']] })\")\n" +
            "    lines.append(\"    hl.plugin.hyprbars.add_button({ bg_color = 'rgba(00000000)', fg_color = 'rgb(" + barFg + ")', size = 22, icon = '◫', action = [[hyprctl dispatch 'hl.dsp.window.float({ action = \\\"toggle\\\" })']] })\")\n" +
            "    lines.append(\"  end\")\n" +
            "    lines.append(\"end\")\n" +
            "else:\n" +
            "    lines.append(\"if hl.plugin and hl.plugin.hyprbars then\")\n" +
            "    lines.append(\"  hl.config({ plugin = { hyprbars = { enabled = false } } })\")\n" +
            "    lines.append(\"end\")\n" +
            "for mn, mv in (st.get('monitors') or {}).items():\n" +
            "    extra = ''\n" +
            "    cmode = mv.get('colorMode') or ('hdr' if mv.get('hdr') else 'sdr')\n" +
            "    if cmode == 'hdr':\n" +
            "        sdr_b = mv.get('sdrBrightness', 1.0)\n" +
            "        extra = f\", bitdepth = 10, cm = 'hdredid', sdr_max_luminance = 200, sdr_min_luminance = 0.005, sdrbrightness = {sdr_b}, sdrsaturation = 1.0\"\n" +
            "    elif cmode == 'sdr10':\n" +
            "        extra = ', bitdepth = 10'\n" +
            "    lines.append(f\"hl.monitor({{ output = '{mn}', mode = '{mv['res']}@{mv['hz']}', position = '{mv['x']}x{mv['y']}', scale = {mv['scale']}, transform = {mv['transform']}{extra} }})\")\n" +
            "up = os.path.expanduser('~/.config/hypr/ursaos-user.lua')\n" +
            "os.makedirs(os.path.dirname(up), exist_ok=True)\n" +
            "open(up, 'w').write('\\n'.join(lines) + '\\n')\n" +
            "subprocess.run(['hyprctl', 'reload'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n" +
            "if 'windowMode' in patch:\n" +
            "    try:\n" +
            "        raw = subprocess.check_output(['hyprctl', 'clients', '-j'], text=True, stderr=subprocess.DEVNULL)\n" +
            "        clients = json.loads(raw)\n" +
            "        mons = []\n" +
            "        try:\n" +
            "            mons = json.loads(subprocess.check_output(['hyprctl', 'monitors', '-j'], text=True, stderr=subprocess.DEVNULL))\n" +
            "        except Exception:\n" +
            "            mons = []\n" +
            "        mon_by_id = {m.get('id'): m for m in mons}\n" +
            "        keep_float = {'Über UrsaOS', 'Taschenrechner'}\n" +
            "        cascade = 0\n" +
            "        for c in clients:\n" +
            "            addr = c.get('address')\n" +
            "            if not addr: continue\n" +
            "            is_fl = bool(c.get('floating'))\n" +
            "            title = str(c.get('title') or '')\n" +
            "            want_fl = (wm == 'floating') or (title in keep_float)\n" +
            "            if is_fl != want_fl:\n" +
            "                cmd = f'hl.dsp.window.float({{ action = \"toggle\", window = \"address:{addr}\" }})'\n" +
            "                subprocess.run(['hyprctl', 'dispatch', cmd], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n" +
            "            if wm == 'floating' and title not in keep_float:\n" +
            "                m = mon_by_id.get(c.get('monitor')) or (mons[0] if mons else None)\n" +
            "                if m:\n" +
            "                    sc = float(m.get('scale') or 1.0)\n" +
            "                    mw = int((m.get('width') or 1920) / sc)\n" +
            "                    mh = int((m.get('height') or 1080) / sc)\n" +
            "                    mx = int(m.get('x') or 0)\n" +
            "                    my = int(m.get('y') or 0)\n" +
            "                else:\n" +
            "                    mw, mh, mx, my = 1920, 1080, 0, 0\n" +
            "                tw = min(1160, int(mw * 0.72))\n" +
            "                th = min(740, int(mh * 0.74))\n" +
            "                sz = c.get('size') or [tw, th]\n" +
            "                rw = min(int(sz[0]), tw) if int(sz[0]) > 200 else tw\n" +
            "                rh = min(int(sz[1]), th) if int(sz[1]) > 150 else th\n" +
            "                if rw < 640: rw = tw\n" +
            "                if rh < 420: rh = th\n" +
            "                off = (cascade % 5) * 32 - 64\n" +
            "                cascade += 1\n" +
            "                px = mx + max(24, (mw - rw) // 2 + off)\n" +
            "                py = my + max(52, (mh - rh) // 2 + off)\n" +
            "                subprocess.run(['hyprctl', 'dispatch', f'hl.dsp.window.resize({{ exact = true, x = {rw}, y = {rh}, window = \"address:{addr}\" }})'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n" +
            "                subprocess.run(['hyprctl', 'dispatch', f'hl.dsp.window.move({{ exact = true, x = {px}, y = {py}, window = \"address:{addr}\" }})'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n" +
            "    except Exception:\n" +
            "        pass\n";
        Quickshell.execDetached(["python3", "-c", py, JSON.stringify(patchObj)]);
    }

    function setCornerRadius(r) {
        Theme.applyRadius(r);
        root.saveThemeConfig();
        root.applyHyprSettings({ rounding: Theme.cornerRadius });
    }

    function setWindowMode(mode) {
        var m = String(mode || "tiling");
        if (m !== "tiling" && m !== "scrolling" && m !== "floating") m = "tiling";
        root.windowMode = m;
        root.applyHyprSettings({ windowMode: m });
    }

    function cycleWindowMode() {
        var order = ["tiling", "scrolling", "floating"];
        var labels = { tiling: "Tiling", scrolling: "Scrolling", floating: "Floating" };
        var idx = order.indexOf(root.windowMode);
        var next = order[(idx + 1) % order.length];
        root.setWindowMode(next);
        root.triggerOsd("mode", "Fenstermodus: " + labels[next], 100, false);
    }

    function setSyncWallpaperWithTheme(enabled) {
        root.syncWallpaperWithTheme = Boolean(enabled);
        root.saveThemeConfig();
    }

    function setTheme(id) {
        var p = Theme.applyPalette(id);
        root.saveThemeConfig();
        if (root.syncWallpaperWithTheme && p.wallpaper) {
            root.setWallpaper(p.wallpaper);
        }
        if (root.windowMode === "floating" && root.hyprbarsInstalled) {
            root.applyHyprSettings({});
        }
        function rgb(hex) {
            var h = String(hex || "#000000").replace("#", "");
            return parseInt(h.slice(0, 2), 16) + ";" + parseInt(h.slice(2, 4), 16) + ";" + parseInt(h.slice(4, 6), 16);
        }
        var accRgb = rgb(p.accent);
        var txtRgb = rgb(p.text);
        var dimRgb = rgb(p.textDim);
        var brdRgb = rgb(p.border);
        var py =
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "os.makedirs(home + '/.local/state/omarchy/current/theme', exist_ok=True)\n" +
            "toml = (\n" +
            "  'accent = \"" + p.accent + "\"\\n'\n" +
            "  'background = \"" + p.bg + "\"\\n'\n" +
            "  'foreground = \"" + p.text + "\"\\n'\n" +
            "  'muted = \"" + p.textDim + "\"\\n'\n" +
            "  'border = \"" + p.border + "\"\\n'\n" +
            "  'selection = \"" + p.surfaceActive + "\"\\n'\n" +
            "  'selection_foreground = \"" + p.text + "\"\\n'\n" +
            ")\n" +
            "open(home + '/.local/state/omarchy/current/theme/colors.toml', 'w').write(toml)\n" +
            // Kitty live palette
            "os.makedirs(home + '/.config/kitty', exist_ok=True)\n" +
            "kconf = (\n" +
            "  'foreground " + p.text + "\\n'\n" +
            "  'background " + p.bg + "\\n'\n" +
            "  'selection_background " + p.accent + "\\n'\n" +
            "  'selection_foreground " + p.accentText + "\\n'\n" +
            "  'cursor " + p.accent + "\\n'\n" +
            "  'cursor_text_color " + p.accentText + "\\n'\n" +
            "  'url_color " + p.gold + "\\n'\n" +
            "  'active_border_color " + p.accent + "\\n'\n" +
            "  'inactive_border_color " + p.border + "\\n'\n" +
            "  'active_tab_background " + p.accent + "\\n'\n" +
            "  'active_tab_foreground " + p.accentText + "\\n'\n" +
            "  'inactive_tab_background " + p.surface + "\\n'\n" +
            "  'inactive_tab_foreground " + p.textMuted + "\\n'\n" +
            "  'tab_bar_background " + p.bg + "\\n'\n" +
            "  'color0 " + p.surface + "\\n'\n" +
            "  'color8 " + p.textDim + "\\n'\n" +
            "  'color1 " + Theme.danger + "\\n'\n" +
            "  'color9 " + Theme.danger + "\\n'\n" +
            "  'color2 " + p.accent + "\\n'\n" +
            "  'color10 " + p.accent + "\\n'\n" +
            "  'color3 " + p.gold + "\\n'\n" +
            "  'color11 " + p.gold + "\\n'\n" +
            "  'color4 " + p.accent + "\\n'\n" +
            "  'color12 " + p.accent + "\\n'\n" +
            "  'color5 " + p.gold + "\\n'\n" +
            "  'color13 " + p.gold + "\\n'\n" +
            "  'color6 " + p.accent + "\\n'\n" +
            "  'color14 " + p.accent + "\\n'\n" +
            "  'color7 " + p.textMuted + "\\n'\n" +
            "  'color15 " + p.text + "\\n'\n" +
            "  'background_opacity 0.90\\n'\n" +
            "  'window_padding_width 16 18\\n'\n" +
            "  'tab_bar_min_tabs 2\\n'\n" +
            "  'font_family " + String(Theme.fontMono || "Fira Code").replace(/'/g, "") + "\\n'\n" +
            "  'font_size " + (11 + Theme.fontOffset) + "\\n'\n" +
            ")\n" +
            "open(home + '/.config/kitty/ursaos-colors.conf', 'w').write(kconf)\n" +
            // Starship live linear prompt
            "star = '''format = \"\"\"\n" +
            "[●](bold accent) $directory$git_branch$git_status$fill$cmd_duration$status$time\n" +
            "$character\"\"\"\n" +
            "palette = \"ursaos\"\n" +
            "add_newline = true\n" +
            "command_timeout = 1000\n\n" +
            "[palettes.ursaos]\n" +
            "accent = \"" + p.accent + "\"\n" +
            "accent_text = \"" + p.accentText + "\"\n" +
            "gold = \"" + p.gold + "\"\n" +
            "surface = \"" + p.surface + "\"\n" +
            "text = \"" + p.text + "\"\n" +
            "muted = \"" + p.textMuted + "\"\n" +
            "dim = \"" + p.textDim + "\"\n" +
            "danger = \"" + Theme.danger + "\"\n\n" +
            "[directory]\nformat = \"[$path](bold text)[$read_only](bold danger) \"\nread_only = \" ro\"\ntruncation_length = 4\ntruncate_to_repo = true\nfish_style_pwd_dir_length = 1\n\n" +
            "[git_branch]\nsymbol = \"\"\nformat = \"[·](dim) [$branch](bold gold) \"\n\n" +
            "[git_status]\nformat = \"([$all_status$ahead_behind](accent) )\"\n\n" +
            "[fill]\nsymbol = \" \"\n\n" +
            "[cmd_duration]\nmin_time = 1500\nformat = \"[$duration](muted)  \"\n\n" +
            "[status]\ndisabled = false\nformat = \"[exit $status](bold danger)  \"\n\n" +
            "[time]\ndisabled = false\ntime_format = \"%H:%M\"\nformat = \"[$time](dim)\"\n\n" +
            "[character]\nsuccess_symbol = \"[›](bold accent) \"\nerror_symbol = \"[›](bold danger) \"\nvimcmd_symbol = \"[‹](bold gold) \"\n'''\n" +
            "open(home + '/.config/starship.toml', 'w').write(star)\n" +
            // Fish live syntax highlighting
            "os.makedirs(home + '/.config/fish/conf.d', exist_ok=True)\n" +
            "fish = (\n" +
            "  'set -g fish_color_normal " + p.text.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_command " + p.accent.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_keyword " + p.gold.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_param " + p.text.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_option " + p.gold.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_quote " + p.gold.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_comment " + p.textDim.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_autosuggestion " + p.textDim.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_error " + String(Theme.danger).replace('#','') + "\\n'\n" +
            "  'set -g fish_color_redirection " + p.textMuted.replace('#','') + "\\n'\n" +
            "  'set -g fish_color_operator " + p.accent.replace('#','') + "\\n'\n" +
            ")\n" +
            "open(home + '/.config/fish/conf.d/ursaos-theme.fish', 'w').write(fish)\n" +
            // Fastfetch live theme
            "os.makedirs(home + '/.config/fastfetch', exist_ok=True)\n" +
            "ff = {\n" +
            "  'logo': {'type': 'kitty-direct', 'source': '/usr/share/ursaos/branding/ursaos-logo.png', 'width': 16, 'padding': {'top': 1, 'left': 1, 'right': 3}},\n" +
            "  'display': {'separator': '  ', 'disableLinewrap': True, 'color': {'keys': '38;2;" + accRgb + "', 'title': '38;2;" + txtRgb + "', 'output': '38;2;" + txtRgb + "', 'separator': '38;2;" + brdRgb + "'}},\n" +
            "  'modules': [\n" +
            "    'break',\n" +
            "    {'type': 'custom', 'format': '{#38;2;" + txtRgb + "}UrsaOS{#}  {#38;2;" + accRgb + "}" + p.label + "{#}'},\n" +
            "    {'type': 'title', 'format': '{#38;2;" + dimRgb + "}{user-name}@{host-name}{#}'},\n" +
            "    'separator',\n" +
            "    {'type': 'os', 'key': 'OS     ', 'format': '{name} {arch}'}, {'type': 'host', 'key': 'Modell ', 'format': '{name}'}, {'type': 'kernel', 'key': 'Kernel ', 'format': '{release}'},\n" +
            "    {'type': 'uptime', 'key': 'Uptime '}, {'type': 'packages', 'key': 'Pakete '}, {'type': 'shell', 'key': 'Shell  '},\n" +
            "    {'type': 'wm', 'key': 'WM     ', 'format': '{pretty-name}'}, {'type': 'display', 'key': 'Display', 'format': '{width}x{height} @ {refresh-rate}Hz'}, {'type': 'cpu', 'key': 'CPU    ', 'format': '{name}'},\n" +
            "    {'type': 'gpu', 'key': 'GPU    ', 'format': '{name}'}, {'type': 'memory', 'key': 'RAM    ', 'format': '{used} / {total} ({percentage})'}, {'type': 'disk', 'key': 'Disk   ', 'format': '{size-used} / {size-total} ({size-percentage})'},\n" +
            "    'break', {'type': 'colors', 'symbol': 'circle'}\n" +
            "  ]\n" +
            "}\n" +
            "open(home + '/.config/fastfetch/config.jsonc', 'w').write(json.dumps(ff, indent=2) + '\\n')\n";
        Quickshell.execDetached(["python3", "-c", py]);
        Quickshell.execDetached(["sh", "-c", "pkill -USR1 kitty >/dev/null 2>&1 || true"]);
    }

    function setWallpaper(path) {
        var wp = String(path || "").trim();
        if (!wp) return;
        root.wallpaperPath = wp;
        var py =
            "import os, sys\n" +
            "os.makedirs(os.path.expanduser('~/.config/ursaos'), exist_ok=True)\n" +
            "open(os.path.expanduser('~/.config/ursaos/wallpaper.txt'), 'w').write(sys.argv[1])\n";
        Quickshell.execDetached(["python3", "-c", py, wp]);
    }

    Process {
        id: loadAppearanceProc
        running: true
        command: [
            "python3", "-c",
            "import json, os\n" +
            "cfg = {'theme': 'taiga', 'fontSans': 'Inter', 'fontMono': 'Fira Code', 'fontOffset': 0, 'cornerRadius': 16, 'syncWallpaper': True}\n" +
            "tp = os.path.expanduser('~/.config/ursaos/theme.json')\n" +
            "if os.path.isfile(tp):\n" +
            "    try:\n" +
            "        x = json.load(open(tp))\n" +
            "        if isinstance(x, dict):\n" +
            "            for k in cfg:\n" +
            "                if k in x: cfg[k] = x[k]\n" +
            "    except Exception: pass\n" +
            "wp = '/usr/share/ursaos/shell/wallpaper/taiga.png'\n" +
            "wpp = os.path.expanduser('~/.config/ursaos/wallpaper.txt')\n" +
            "if os.path.isfile(wpp):\n" +
            "    try:\n" +
            "        cand = open(wpp).read().strip()\n" +
            "        if cand and os.path.isfile(cand): wp = cand\n" +
            "    except Exception: pass\n" +
            "cfg['wallpaper'] = wp\n" +
            "sp = os.path.expanduser('~/.config/ursaos/hypr-settings.json')\n" +
            "cfg['windowMode'] = 'tiling'\n" +
            "if os.path.isfile(sp):\n" +
            "    try:\n" +
            "        hs = json.load(open(sp))\n" +
            "        if isinstance(hs, dict) and hs.get('windowMode') in ('tiling', 'scrolling', 'floating'):\n" +
            "            cfg['windowMode'] = hs['windowMode']\n" +
            "    except Exception: pass\n" +
            "print(json.dumps(cfg))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (d.theme) Theme.applyPalette(d.theme);
                    Theme.applyTypography(d.fontSans, d.fontMono, d.fontOffset);
                    if (d.cornerRadius !== undefined) {
                        Theme.applyRadius(d.cornerRadius);
                    }
                    if (d.syncWallpaper !== undefined) root.syncWallpaperWithTheme = Boolean(d.syncWallpaper);
                    if (d.windowMode) root.windowMode = String(d.windowMode);
                    if (d.wallpaper) root.wallpaperPath = d.wallpaper;
                } catch (e) {}
            }
        }
    }

    // --- Idle: screensaver, auto-lock & DPMS screen-off (persisted in ~/.config/ursaos/idle.json) ---
    property bool screensaverEnabled: true
    property int screensaverTimeout: 180   // seconds of idle before the screensaver starts; 0 = off
    property int lockTimeout: 300          // seconds of idle before auto-lock (default: 5 min); 0 = off
    property int screenOffTimeout: 420     // seconds of idle before DPMS off (default: 7 min, always locks first); 0 = off
    property bool screensaverActive: false
    property bool screenTurnedOff: false
    property bool idleCycleActive: false
    property bool screensaverStartedThisCycle: false

    readonly property int idleFirstTimeout: {
        var best = 0;
        if (root.screensaverEnabled && root.screensaverTimeout > 0) best = root.screensaverTimeout;
        if (root.lockTimeout > 0 && (best === 0 || root.lockTimeout < best)) best = root.lockTimeout;
        if (root.screenOffTimeout > 0 && (best === 0 || root.screenOffTimeout < best)) best = root.screenOffTimeout;
        return best;
    }
    readonly property bool idleTimersActive: root.idleFirstTimeout > 0

    function saveIdleOptions() {
        var py =
            "import os, sys\n" +
            "p = os.path.expanduser('~/.config/ursaos/idle.json')\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "open(p, 'w').write(sys.argv[1])\n";
        Quickshell.execDetached(["python3", "-c", py, JSON.stringify({
            enabled: root.screensaverEnabled,
            screensaver: root.screensaverTimeout,
            lock: root.lockTimeout,
            screenOff: root.screenOffTimeout
        })]);
    }

    function setIdleOptions(enabled, screensaverSec, lockSec, screenOffSec) {
        root.screensaverEnabled = Boolean(enabled);
        root.screensaverTimeout = Math.max(0, Math.round(Number(screensaverSec) || 0));
        root.lockTimeout = Math.max(0, Math.round(Number(lockSec) || 0));
        if (screenOffSec !== undefined) {
            root.screenOffTimeout = Math.max(0, Math.round(Number(screenOffSec) || 0));
        }
        root.saveIdleOptions();
        if (root.screensaverActive && !root.screensaverEnabled) root.screensaverActive = false;
    }

    function startScreensaver() {
        if (root.locked) return;
        root.screensaverStartedThisCycle = true;
        root.activePopup = "";
        root.screensaverActive = true;
        idleGraceTimer.restart();
    }

    function previewScreensaver() {
        if (root.locked) return;
        root.activePopup = "";
        root.screensaverActive = true;
    }

    function dismissScreensaver() {
        if (root.screensaverActive) root.screensaverActive = false;
        if (root.idleCycleActive) root.endIdleCycle();
    }

    function startIdleCycle() {
        if (root.idleCycleActive || root.locked) return;
        root.idleCycleActive = true;
        root.screensaverStartedThisCycle = false;
        var first = root.idleFirstTimeout;
        if (root.screensaverEnabled && root.screensaverTimeout > 0) {
            var sDelay = Math.max(0, root.screensaverTimeout - first);
            if (sDelay === 0) root.startScreensaver();
            else { idleScreensaverTimer.interval = sDelay * 1000; idleScreensaverTimer.restart(); }
        }
        if (root.lockTimeout > 0) {
            var lDelay = Math.max(0, root.lockTimeout - first);
            if (lDelay === 0) root.lockFromIdle();
            else { idleLockTimer.interval = lDelay * 1000; idleLockTimer.restart(); }
        }
        if (root.screenOffTimeout > 0) {
            var oDelay = Math.max(0, root.screenOffTimeout - first);
            if (oDelay === 0) root.screenOffFromIdle();
            else { idleScreenOffTimer.interval = oDelay * 1000; idleScreenOffTimer.restart(); }
        }
    }

    function endIdleCycle() {
        idleScreensaverTimer.stop();
        idleLockTimer.stop();
        idleScreenOffTimer.stop();
        idleGraceTimer.stop();
        root.idleCycleActive = false;
        root.screensaverStartedThisCycle = false;
        if (root.screensaverActive) root.screensaverActive = false;
    }

    function lockFromIdle() {
        idleScreensaverTimer.stop();
        idleLockTimer.stop();
        idleGraceTimer.stop();
        root.screensaverStartedThisCycle = false;
        if (root.screensaverActive) root.screensaverActive = false;
        if (!root.locked) {
            root.activePopup = "";
            root.locked = true;
            lockGraceTimer.restart();
        }
    }

    function screenOffFromIdle() {
        // Security invariant: ALWAYS lock before turning off the display
        root.lockFromIdle();
        root.screenTurnedOff = true;
        root.runCmd("hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'");
    }

    function wakeScreenFromIdle() {
        if (!root.screenTurnedOff) return;
        root.screenTurnedOff = false;
        root.runCmd("hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'");
    }

    onLockedChanged: {
        if (root.locked) {
            idleScreensaverTimer.stop();
            idleLockTimer.stop();
            idleGraceTimer.stop();
            lockGraceTimer.restart();
            if (root.screensaverActive) root.screensaverActive = false;
        } else {
            lockGraceTimer.stop();
            root.wakeScreenFromIdle();
            root.endIdleCycle();
        }
    }

    // Quickshell can reuse the idle-notification address when IdleMonitor.timeout
    // changes at runtime, leaving isIdle bound to the destroyed object (no more
    // idle events). Pulsing enabled off/on forces a fresh binding.
    Timer {
        id: idleMonitorRearmTimer
        interval: 150
        repeat: false
    }

    IdleMonitor {
        id: idleMonitor
        enabled: root.idleTimersActive && !idleMonitorRearmTimer.running
        timeout: Math.max(1, root.idleFirstTimeout)
        respectInhibitors: true
        onIsIdleChanged: {
            if (idleMonitor.isIdle) {
                if (!root.locked) {
                    root.startIdleCycle();
                } else if (root.screenOffTimeout > 0 && !root.screenTurnedOff && !idleScreenOffTimer.running) {
                    // Already locked (e.g. manual Super+L or post-activity): schedule DPMS off.
                    var first = root.idleFirstTimeout;
                    var oDelay = Math.max(10, root.screenOffTimeout - first);
                    root.idleCycleActive = true;
                    idleScreenOffTimer.interval = oDelay * 1000;
                    idleScreenOffTimer.restart();
                }
            } else {
                if (root.screenTurnedOff) root.wakeScreenFromIdle();
                if (root.idleCycleActive) {
                    if ((root.screensaverStartedThisCycle && idleGraceTimer.running) || lockGraceTimer.running) {
                        // Showing the overlay or lock screen itself can report activity: stay armed.
                    } else {
                        root.endIdleCycle();
                    }
                }
            }
        }
    }

    onIdleFirstTimeoutChanged: {
        if (!idleMonitor) return;
        if (idleMonitor.isIdle) return;
        idleMonitorRearmTimer.restart();
    }

    Timer {
        id: lockGraceTimer
        interval: 2500
        repeat: false
    }

    Timer {
        id: idleScreensaverTimer
        repeat: false
        onTriggered: if (root.idleCycleActive && root.screensaverEnabled) root.startScreensaver()
    }

    Timer {
        id: idleLockTimer
        repeat: false
        onTriggered: if (root.idleCycleActive && root.lockTimeout > 0) root.lockFromIdle()
    }

    Timer {
        id: idleScreenOffTimer
        repeat: false
        onTriggered: if (root.screenOffTimeout > 0) root.screenOffFromIdle()
    }

    // Security invariant: lock the session whenever logind signals PrepareForSleep(true)
    // (covers systemctl suspend/hibernate, lid close, hardware sleep keys, etc.).
    Process {
        id: sleepLockProc
        running: true
        command: [
            "gdbus", "monitor", "--system",
            "--dest", "org.freedesktop.login1",
            "--object-path", "/org/freedesktop/login1"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                if (line && line.indexOf("PrepareForSleep") !== -1 && line.indexOf("(true") !== -1) {
                    root.lockFromIdle();
                }
            }
        }
        onExited: sleepLockRestartTimer.restart()
    }

    Timer {
        id: sleepLockRestartTimer
        interval: 3000
        repeat: false
        onTriggered: if (!sleepLockProc.running) sleepLockProc.running = true
    }

    Timer {
        id: idleGraceTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.idleCycleActive && root.screensaverStartedThisCycle && !idleMonitor.isIdle) root.endIdleCycle();
        }
    }

    Process {
        id: loadIdleProc
        running: true
        command: [
            "python3", "-c",
            "import json, os\n" +
            "p = os.path.expanduser('~/.config/ursaos/idle.json')\n" +
            "d = {'enabled': True, 'screensaver': 180, 'lock': 300, 'screenOff': 420}\n" +
            "if os.path.isfile(p):\n" +
            "    try:\n" +
            "        x = json.load(open(p))\n" +
            "        if isinstance(x, dict):\n" +
            "            if 'enabled' in x: d['enabled'] = bool(x['enabled'])\n" +
            "            if 'screensaver' in x: d['screensaver'] = max(0, int(x['screensaver']))\n" +
            "            if 'lock' in x: d['lock'] = max(0, int(x['lock']))\n" +
            "            if 'screenOff' in x: d['screenOff'] = max(0, int(x['screenOff']))\n" +
            "    except Exception: pass\n" +
            "print(json.dumps(d))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    root.screensaverEnabled = Boolean(d.enabled);
                    root.screensaverTimeout = Number(d.screensaver) || 0;
                    root.lockTimeout = (d.lock !== undefined) ? Math.max(0, Number(d.lock)) : 300;
                    root.screenOffTimeout = (d.screenOff !== undefined) ? Math.max(0, Number(d.screenOff)) : 420;
                } catch (e) {}
            }
        }
    }

    // Shared OSD state (volume / brightness pill)
    property bool osdVisible: false
    property string osdKind: "volume"
    property string osdLabel: "Lautstärke"
    property int osdValue: 0
    property bool osdMuted: false
    property bool statusInitialized: false

    function triggerOsd(kind, label, value, muted) {
        root.osdKind = kind;
        root.osdLabel = label;
        root.osdValue = value;
        root.osdMuted = muted;
        root.osdVisible = true;
        osdHideTimer.restart();
    }

    Timer {
        id: osdHideTimer
        interval: 1600
        repeat: false
        onTriggered: root.osdVisible = false
    }

    // Live Weather state (Open-Meteo, no API key required)
    property bool weatherReady: false
    property bool weatherConfigured: true
    property string weatherCity: ""
    property int weatherTemp: 0
    property int weatherFeels: 0
    property int weatherWind: 0
    property int weatherWindGusts: 0
    property int weatherWindDir: 0
    property string weatherWindCompass: "N"
    property int weatherHumidity: 0
    property int weatherDewPoint: 0
    property int weatherUvMax: 0
    property int weatherAqi: -1
    property int weatherTodayHigh: 0
    property int weatherTodayLow: 0
    property string weatherSunrise: ""
    property string weatherSunset: ""
    property string weatherDaylightText: ""
    property real weatherSunProgress: -1
    property string weatherIcon: "cloud"
    property string weatherDesc: "Lade Wetter …"
    property string weatherSummary: ""
    property string weatherTip: ""
    property string weatherBarHint: ""
    property string weatherUpdated: ""
    property var weatherNext2h: []
    property var weatherHourly: []
    property var weatherDays: []
    property var weatherSearchResults: []
    property bool weatherSearching: false
    property string weatherSearchError: ""
    property string pendingGeoQuery: ""
    property var pendingWeatherLoc: null

    function weatherCompassFor(deg) {
        var dirs = ["N", "NNO", "NO", "ONO", "O", "OSO", "SO", "SSO", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"];
        var idx = Math.round(((deg % 360) + 360) % 360 / 22.5) % 16;
        return dirs[idx];
    }

    function weatherIconFor(code, isDay) {
        if (code === 0) return isDay ? "sun" : "moon";
        if (code === 1 || code === 2) return isDay ? "cloud-sun" : "cloud";
        if (code === 3) return "cloud";
        if (code === 45 || code === 48) return "cloud-fog";
        if (code >= 51 && code <= 67) return "cloud-rain";
        if (code >= 71 && code <= 77) return "cloud-snow";
        if (code >= 80 && code <= 82) return "cloud-rain";
        if (code >= 85 && code <= 86) return "cloud-snow";
        if (code >= 95) return "cloud-lightning";
        return "cloud";
    }

    function weatherDescFor(code) {
        if (code === 0) return "Klar";
        if (code === 1) return "Meist klar";
        if (code === 2) return "Leicht bewölkt";
        if (code === 3) return "Bedeckt";
        if (code === 45 || code === 48) return "Nebel";
        if (code >= 51 && code <= 55) return "Nieselregen";
        if (code >= 56 && code <= 57) return "Gefrierender Niesel";
        if (code >= 61 && code <= 62) return "Leichter Regen";
        if (code >= 63 && code <= 65) return "Regen";
        if (code >= 66 && code <= 67) return "Gefrierender Regen";
        if (code >= 71 && code <= 77) return "Schneefall";
        if (code >= 80 && code <= 82) return "Regenschauer";
        if (code >= 85 && code <= 86) return "Schneeschauer";
        if (code >= 95) return "Gewitter";
        return "Wechselhaft";
    }

    function weatherTimeHHMM(isoStr) {
        if (!isoStr || typeof isoStr !== "string") return "";
        var tIdx = isoStr.indexOf("T");
        if (tIdx >= 0 && isoStr.length >= tIdx + 6) return isoStr.slice(tIdx + 1, tIdx + 6);
        return "";
    }

    function buildWeatherSummary(next2h, hourly, temp, code) {
        var rainSoonIdx = -1;
        var rainEndsIdx = -1;
        if (next2h && next2h.length > 0) {
            for (var i = 0; i < next2h.length; i++) {
                if (next2h[i].precip > 0.05) {
                    if (rainSoonIdx < 0) rainSoonIdx = i;
                    rainEndsIdx = i;
                }
            }
        }
        var summary = "";
        if (code >= 51 && code <= 86) {
            summary = "Aktuell Niederschlag in der Region.";
        } else if (rainSoonIdx === 0) {
            summary = "Schauer bereits aktiv in den nächsten 15 Minuten.";
        } else if (rainSoonIdx > 0) {
            summary = "Schauer beginnt in etwa " + (rainSoonIdx * 15) + " Minuten.";
        } else if (hourly && hourly.length >= 6) {
            var maxProb = 0;
            for (var h = 0; h < Math.min(8, hourly.length); h++) {
                if (hourly[h].prob > maxProb) maxProb = hourly[h].prob;
            }
            if (maxProb >= 60) summary = "In den nächsten Stunden wechselhaft mit Schauern.";
            else if (maxProb >= 30) summary = "In den nächsten Stunden vereinzelt Tropfen möglich.";
            else summary = "In den nächsten Stunden weitgehend trocken.";
        }

        var tip = "";
        var barHint = "";
        var hasRain = (code >= 51 && code <= 86) || rainSoonIdx >= 0;
        if (code >= 95) barHint = "Gewitter";
        else if (code >= 71 && code <= 77) barHint = "Schneefall";
        else if (code >= 51 && code <= 67) barHint = "Regen";
        else if (code >= 80 && code <= 82) barHint = "Schauer";
        else if (rainSoonIdx === 0) barHint = "Schauer jetzt";
        else if (rainSoonIdx > 0 && next2h[rainSoonIdx].time) {
            var rHr = parseInt(next2h[rainSoonIdx].time.slice(0, 2), 10);
            barHint = "Schauer ab " + rHr + " Uhr";
        } else if (hourly && hourly.length >= 2) {
            for (var bh = 1; bh < Math.min(8, hourly.length); bh++) {
                if (hourly[bh].prob >= 55 && hourly[bh].time) {
                    var hHr = parseInt(hourly[bh].time.slice(0, 2), 10);
                    barHint = "Schauer ab " + hHr + " Uhr";
                    break;
                }
            }
        }
        if (temp <= 2) tip = hasRain ? "Frostig & nass — warme Kleidung und Schirm." : "Frostig kalt — warm anziehen.";
        else if (temp <= 10) tip = hasRain ? "Warme Jacke und Regenschirm." : "Frisch draußen — Jacke mitnehmen.";
        else if (temp <= 18) tip = hasRain ? "Leichte Jacke und Regenschirm." : "Angenehm mild.";
        else if (temp <= 25) tip = hasRain ? "Mild mit Schauern — Schirm einstecken." : "Freundlich und warm.";
        else tip = "Sommerlich warm — ausreichend trinken.";
        return { summary: summary, tip: tip, barHint: barHint };
    }

    function refreshWeather() {
        if (!weatherProc.running) {
            weatherProc.running = true;
        }
    }

    function searchWeatherLocation(query) {
        var q = (query || "").trim();
        root.weatherSearchError = "";
        if (q.length < 2) {
            root.weatherSearchResults = [];
            root.weatherSearching = false;
            return;
        }
        root.pendingGeoQuery = q;
        root.weatherSearching = true;
        if (!geoSearchProc.running) {
            geoSearchProc.running = true;
        }
    }

    function setWeatherLocation(name, latitude, longitude, subtitle) {
        root.pendingWeatherLoc = {
            name: String(name || ""),
            latitude: Number(latitude),
            longitude: Number(longitude),
            country: String(subtitle || "")
        };
        if (!saveWeatherLocProc.running) {
            saveWeatherLocProc.running = true;
        }
    }

    Process {
        id: weatherProc
        command: [
            "python3", "-c",
            "import json, os, urllib.request\n" +
            "loc = None\n" +
            "p = os.path.expanduser('~/.config/ursaos/plugins/weather/config.json')\n" +
            "if os.path.exists(p):\n" +
            "    try:\n" +
            "        cand = json.load(open(p))\n" +
            "        if isinstance(cand, dict) and 'latitude' in cand and 'longitude' in cand:\n" +
            "            loc = cand\n" +
            "    except Exception: pass\n" +
            "if loc is None:\n" +
            "    print(json.dumps({'_unconfigured': True}))\n" +
            "else:\n" +
            "    lat, lon = loc['latitude'], loc['longitude']\n" +
            "    url = f\"https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,apparent_temperature,relative_humidity_2m,dew_point_2m,wind_speed_10m,wind_gusts_10m,wind_direction_10m,weather_code,is_day,precipitation&minutely_15=precipitation&hourly=temperature_2m,precipitation_probability,precipitation,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max,sunrise,sunset,daylight_duration&timezone=auto&forecast_days=7\"\n" +
            "    req = urllib.request.Request(url, headers={'User-Agent': 'UrsaOS-Taiga/0.1'})\n" +
            "    data = json.loads(urllib.request.urlopen(req, timeout=8).read().decode())\n" +
            "    data['_city'] = loc.get('name', 'Unbekannter Ort')\n" +
            "    data['_aqi'] = -1\n" +
            "    try:\n" +
            "        aq_url = f\"https://air-quality-api.open-meteo.com/v1/air-quality?latitude={lat}&longitude={lon}&current=european_aqi\"\n" +
            "        aq_req = urllib.request.Request(aq_url, headers={'User-Agent': 'UrsaOS-Taiga/0.1'})\n" +
            "        aq = json.loads(urllib.request.urlopen(aq_req, timeout=4).read().decode())\n" +
            "        if aq.get('current') and aq['current'].get('european_aqi') is not None:\n" +
            "            data['_aqi'] = int(round(aq['current']['european_aqi']))\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "    print(json.dumps(data))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    if (d._unconfigured) {
                        root.weatherConfigured = false;
                        root.weatherReady = false;
                        root.weatherCity = "";
                        root.weatherDesc = "Kein Ort gewählt";
                        root.weatherSummary = "";
                        root.weatherTip = "";
                        root.weatherNext2h = [];
                        root.weatherHourly = [];
                        root.weatherDays = [];
                        root.weatherUpdated = "";
                        return;
                    }
                    if (!d.current) return;
                    root.weatherConfigured = true;
                    root.weatherCity = d._city || "Unbekannter Ort";
                    root.weatherTemp = Math.round(d.current.temperature_2m);
                    root.weatherFeels = Math.round(d.current.apparent_temperature);
                    root.weatherWind = Math.round(d.current.wind_speed_10m);
                    root.weatherWindGusts = Math.round(d.current.wind_gusts_10m !== undefined ? d.current.wind_gusts_10m : d.current.wind_speed_10m);
                    root.weatherWindDir = Math.round(d.current.wind_direction_10m || 0);
                    root.weatherWindCompass = root.weatherCompassFor(root.weatherWindDir);
                    root.weatherHumidity = Math.round(d.current.relative_humidity_2m);
                    root.weatherDewPoint = Math.round(d.current.dew_point_2m !== undefined ? d.current.dew_point_2m : d.current.temperature_2m);
                    root.weatherAqi = (d._aqi !== undefined && d._aqi !== null) ? Number(d._aqi) : -1;
                    var isDay = d.current.is_day === 1;
                    root.weatherIcon = root.weatherIconFor(d.current.weather_code, isDay);
                    root.weatherDesc = root.weatherDescFor(d.current.weather_code);

                    var now = new Date();
                    var curIsoPrefix = (d.current.time || "").slice(0, 13);

                    // Next 2 hours (8 × 15 min)
                    var out2h = [];
                    if (d.minutely_15 && d.minutely_15.time && d.minutely_15.precipitation) {
                        var cur15 = (d.current.time || "").slice(0, 16);
                        var start15 = 0;
                        for (var m = 0; m < d.minutely_15.time.length; m++) {
                            if (d.minutely_15.time[m].slice(0, 16) >= cur15) { start15 = m; break; }
                        }
                        for (var k = start15; k < Math.min(start15 + 8, d.minutely_15.time.length); k++) {
                            out2h.push({
                                time: root.weatherTimeHHMM(d.minutely_15.time[k]),
                                precip: Number(d.minutely_15.precipitation[k] || 0)
                            });
                        }
                    }
                    root.weatherNext2h = out2h;

                    // Next 24 hours
                    var outHourly = [];
                    if (d.hourly && d.hourly.time) {
                        var startH = 0;
                        for (var hi = 0; hi < d.hourly.time.length; hi++) {
                            if (d.hourly.time[hi].slice(0, 13) >= curIsoPrefix) { startH = hi; break; }
                        }
                        for (var hk = startH; hk < Math.min(startH + 24, d.hourly.time.length); hk++) {
                            outHourly.push({
                                label: hk === startH ? "Jetzt" : d.hourly.time[hk].slice(11, 13),
                                time: root.weatherTimeHHMM(d.hourly.time[hk]),
                                temp: Math.round(d.hourly.temperature_2m[hk]),
                                prob: Math.round(d.hourly.precipitation_probability ? (d.hourly.precipitation_probability[hk] || 0) : 0),
                                precip: Number(d.hourly.precipitation ? (d.hourly.precipitation[hk] || 0) : 0),
                                icon: root.weatherIconFor(d.hourly.weather_code[hk], d.hourly.is_day ? (d.hourly.is_day[hk] === 1) : true)
                            });
                        }
                    }
                    root.weatherHourly = outHourly;

                    // 7-day forecast
                    var dayNames = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"];
                    var outDays = [];
                    if (d.daily && d.daily.time) {
                        for (var i = 0; i < Math.min(7, d.daily.time.length); i++) {
                            var dt = new Date(d.daily.time[i] + "T12:00:00");
                            outDays.push({
                                day: i === 0 ? "Heute" : dayNames[dt.getDay()],
                                icon: root.weatherIconFor(d.daily.weather_code[i], true),
                                max: Math.round(d.daily.temperature_2m_max[i]),
                                min: Math.round(d.daily.temperature_2m_min[i]),
                                prob: Math.round(d.daily.precipitation_probability_max ? (d.daily.precipitation_probability_max[i] || 0) : 0)
                            });
                        }
                        if (d.daily.temperature_2m_max && d.daily.temperature_2m_max.length > 0)
                            root.weatherTodayHigh = Math.round(d.daily.temperature_2m_max[0]);
                        if (d.daily.temperature_2m_min && d.daily.temperature_2m_min.length > 0)
                            root.weatherTodayLow = Math.round(d.daily.temperature_2m_min[0]);
                        if (d.daily.uv_index_max && d.daily.uv_index_max.length > 0)
                            root.weatherUvMax = Math.round(d.daily.uv_index_max[0] || 0);
                        if (d.daily.sunrise && d.daily.sunrise.length > 0 && d.daily.sunset && d.daily.sunset.length > 0) {
                            root.weatherSunrise = root.weatherTimeHHMM(d.daily.sunrise[0]);
                            root.weatherSunset = root.weatherTimeHHMM(d.daily.sunset[0]);
                            var srParts = root.weatherSunrise.split(":");
                            var ssParts = root.weatherSunset.split(":");
                            if (srParts.length === 2 && ssParts.length === 2) {
                                var srMin = parseInt(srParts[0], 10) * 60 + parseInt(srParts[1], 10);
                                var ssMin = parseInt(ssParts[0], 10) * 60 + parseInt(ssParts[1], 10);
                                var nowMin = now.getHours() * 60 + now.getMinutes();
                                if (ssMin > srMin) {
                                    root.weatherSunProgress = Math.max(0, Math.min(1, (nowMin - srMin) / (ssMin - srMin)));
                                } else {
                                    root.weatherSunProgress = -1;
                                }
                            }
                        }
                        if (d.daily.daylight_duration && d.daily.daylight_duration.length > 0) {
                            var durSec = Math.round(d.daily.daylight_duration[0]);
                            var hrs = Math.floor(durSec / 3600);
                            var mins = Math.round((durSec % 3600) / 60);
                            root.weatherDaylightText = hrs + " Std. " + mins + " Min. Tageslicht";
                        }
                    }
                    root.weatherDays = outDays;

                    var info = root.buildWeatherSummary(out2h, outHourly, root.weatherTemp, d.current.weather_code);
                    root.weatherSummary = info.summary;
                    root.weatherTip = info.tip;
                    root.weatherBarHint = info.barHint;

                    root.weatherUpdated = String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0");
                    root.weatherReady = true;
                } catch (e) {}
            }
        }
    }

    Process {
        id: geoSearchProc
        command: [
            "python3", "-c",
            "import json, sys, urllib.parse, urllib.request\n" +
            "q = sys.argv[1]\n" +
            "params = urllib.parse.urlencode({'name': q, 'count': 6, 'language': 'de', 'format': 'json'})\n" +
            "url = 'https://geocoding-api.open-meteo.com/v1/search?' + params\n" +
            "try:\n" +
            "    req = urllib.request.Request(url, headers={'User-Agent': 'UrsaOS-Taiga/0.1'})\n" +
            "    data = json.loads(urllib.request.urlopen(req, timeout=6).read().decode())\n" +
            "    out = []\n" +
            "    for r in data.get('results') or []:\n" +
            "        parts = [p for p in (r.get('admin1'), r.get('country')) if p]\n" +
            "        out.append({'name': r.get('name', ''), 'subtitle': ', '.join(parts), 'latitude': r.get('latitude'), 'longitude': r.get('longitude')})\n" +
            "    print(json.dumps({'ok': True, 'results': out}))\n" +
            "except Exception as e:\n" +
            "    print(json.dumps({'ok': False, 'error': str(e)}))\n",
            root.pendingGeoQuery
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    root.weatherSearching = false;
                    if (d && d.ok) {
                        root.weatherSearchResults = d.results || [];
                        root.weatherSearchError = "";
                    } else {
                        root.weatherSearchResults = [];
                        root.weatherSearchError = "Suche fehlgeschlagen";
                    }
                } catch (e) {
                    root.weatherSearching = false;
                    root.weatherSearchError = "Suche fehlgeschlagen";
                }
            }
        }
        onExited: {
            root.weatherSearching = false;
        }
    }

    Process {
        id: saveWeatherLocProc
        command: [
            "python3", "-c",
            "import json, os, sys\n" +
            "p = os.path.expanduser('~/.config/ursaos/plugins/weather/config.json')\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "tmp = p + '.tmp'\n" +
            "with open(tmp, 'w', encoding='utf-8') as f:\n" +
            "    json.dump(json.loads(sys.argv[1]), f, ensure_ascii=False, indent=2)\n" +
            "os.replace(tmp, p)\n",
            JSON.stringify(root.pendingWeatherLoc || {})
        ]
        onExited: function(code) {
            if (code === 0) {
                root.weatherConfigured = true;
                root.weatherSearchResults = [];
                root.refreshWeather();
            }
        }
    }

    Timer {
        interval: 900000 // 15 min
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshWeather()
    }

    // IPC so Hyprland keybinds can toggle the Taiga shell cleanly
    IpcHandler {
        target: "ursaos"
        function toggleAbout(): void { root.togglePopup("about"); }
        function toggleSettings(): void { root.togglePopup("settings"); }
        function cycleWindowMode(): void { root.cycleWindowMode(); }
        function setWindowMode(mode: string): void { root.setWindowMode(mode); }
        function setTheme(id: string): void { root.setTheme(id); }
        function toggleMonitor(): void { root.togglePopup("monitor"); }
        function toggleClipboard(): void { root.togglePopup("clipboard"); }
        function toggleUpdates(): void { root.packagesSource = "updates"; root.activePopup = ""; root.packagesOpen = true; }
        function toggleSnapshots(): void { root.togglePopup("snapshots"); }
        function toggleAgentsPopup(): void { root.togglePopup("agentsPopup"); }
        function toggleAgents(): void { root.agentsPage = "overview"; root.togglePopup("agents"); }
        function togglePackages(): void { root.packagesSource = "official"; root.togglePopup("packages"); }
        function togglePackagesAur(): void { root.packagesSource = "aur"; root.activePopup = ""; root.packagesOpen = true; }
        function toggleCalculator(): void { root.togglePopup("calculator"); }
        function toggleScreenshot(): void { root.togglePopup("screenshot"); }
        function toggleLauncher(): void { root.togglePopup("launcher"); }
        function switcherNext(): void {
            if (root.activePopup === "switcher") {
                switcherPopup.cycle(1);
            } else {
                root.switcherStep = 1;
                root.activePopup = "switcher";
            }
        }
        function switcherPrev(): void {
            if (root.activePopup === "switcher") {
                switcherPopup.cycle(-1);
            } else {
                root.switcherStep = -1;
                root.activePopup = "switcher";
            }
        }
        function toggleControl(): void { root.togglePopup("control"); }
        function toggleClock(): void { root.togglePopup("clock"); }
        function toggleWeather(): void { root.togglePopup("weather"); }
        function toggleMullvad(): void { root.togglePopup("mullvad"); }
        function toggleOpnsense(): void { if (root.opnsenseInstalled) root.togglePopup("opnsense"); }
        function toggleKeepwell(): void { if (root.keepwellInstalled) root.togglePopup("keepwell"); }
        function toggleKeybindings(): void { root.togglePopup("keybindings"); }
        function togglePower(): void { root.togglePopup("power"); }
        function lock(): void { root.activePopup = ""; root.locked = true; }
        function showScreensaver(): void { root.previewScreensaver(); }
        function dismissScreensaver(): void { root.dismissScreensaver(); }
        function idleStatus(): string {
            return JSON.stringify({
                active: root.screensaverActive, locked: root.locked,
                enabled: root.screensaverEnabled, screensaver: root.screensaverTimeout,
                lock: root.lockTimeout, first: root.idleFirstTimeout,
                timersActive: root.idleTimersActive, idle: idleMonitor.isIdle,
                monEnabled: idleMonitor.enabled, monTimeout: idleMonitor.timeout,
                cycle: root.idleCycleActive
            });
        }
        function closeAll(): void { root.activePopup = ""; }
        function showVolumeOsd(): void {
            root.refreshStatus();
            root.triggerOsd("volume", root.volumeMuted ? "Stumm" : "Lautstärke", root.volumePercent, root.volumeMuted);
        }
        function showBrightnessOsd(): void {
            root.refreshStatus();
            root.triggerOsd("brightness", "Helligkeit", root.brightnessPercent, false);
        }
        function showKbdBrightnessOsd(): void {
            if (!kbdOsdProc.running) {
                kbdOsdProc.running = true;
            } else {
                root.triggerOsd("kbd", "Tastaturlicht", root.kbdBrightnessPercent, root.kbdBrightnessPercent === 0);
            }
        }
    }

    Process {
        id: kbdOsdProc
        command: ["sh", "-c", "LC_ALL=C brightnessctl -d '*kbd_backlight*' -m 2>/dev/null | awk -F, '{gsub(/%/,\"\",$4); print $4; exit}'"]
        stdout: SplitParser {
            onRead: function(line) {
                var val = parseInt(line.trim(), 10);
                if (!isNaN(val)) {
                    var clamped = Math.max(0, Math.min(100, val));
                    root.kbdBrightnessPercent = clamped;
                    root.triggerOsd("kbd", "Tastaturlicht", clamped, false);
                }
            }
        }
    }

    // Shared live system state (polled cleanly via Process)
    property bool wifiHwPresent: true
    property bool wifiEnabled: false
    property bool wifiConnected: false
    property bool ethConnected: false
    property string netType: "none" // "wifi" | "ethernet" | "none"
    property string wifiName: ""
    property string ethName: ""
    property bool btEnabled: false
    property int volumePercent: 50
    property bool volumeMuted: false
    property int micPercent: 100
    property bool micMuted: false
    property int brightnessPercent: 75
    property int kbdBrightnessPercent: 0
    property bool nightlightEnabled: false
    property int nightlightTemp: 4000
    property bool recordingActive: false
    property int recordingElapsed: 0
    property var workspaceModes: ({})
    property string powerProfile: "balanced"

    function workspaceMode(wsId) {
        var m = root.workspaceModes && root.workspaceModes[String(wsId)];
        return (m === "floating" || m === "scrolling" || m === "tiling") ? m : "tiling";
    }

    function cycleWorkspaceMode(wsId) {
        var cur = root.workspaceMode(wsId);
        var next = (cur === "tiling") ? "scrolling" : (cur === "scrolling" ? "floating" : "tiling");
        var copy = Object.assign({}, root.workspaceModes || {});
        copy[String(wsId)] = next;
        root.workspaceModes = copy;
        var label = next === "floating" ? "Floating" : (next === "scrolling" ? "Scrolling" : "Tiling");
        root.triggerOsd("mode", "Workspace " + wsId + ": " + label, 100, false);
        root.runCmd("python3 -c \"import json,os,subprocess; sp=os.path.expanduser('~/.config/ursaos/hypr-settings.json'); os.makedirs(os.path.dirname(sp), exist_ok=True); st=json.load(open(sp)) if os.path.isfile(sp) else {}; wsm=st.setdefault('workspaceModes',{}); wsm['" + wsId + "']='" + next + "'; json.dump(st, open(sp,'w'), indent=2); " +
            "cs=json.loads(subprocess.check_output(['hyprctl','clients','-j'], text=True)); " +
            "kf={'Über UrsaOS','Taschenrechner'}; " +
            "[subprocess.run(['hyprctl','dispatch','hl.dsp.window.float({ action = \\\"toggle\\\", window = \\\"address:' + c['address'] + '\\\" })']) for c in cs if c.get('workspace',{}).get('id')==" + wsId + " and c.get('title','') not in kf and bool(c.get('floating'))!=(" + (next === "floating" ? "True" : "False") + ")]\"");
    }

    Process {
        id: wsModesLoadProc
        running: true
        command: ["python3", "-c", "import json,os; p=os.path.expanduser('~/.config/ursaos/hypr-settings.json'); st=json.load(open(p)) if os.path.isfile(p) else {}; print(json.dumps(st.get('workspaceModes') or {}))"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var obj = JSON.parse(line);
                    if (obj && typeof obj === "object") root.workspaceModes = obj;
                } catch (e) {}
            }
        }
    }
    property int batteryPercent: -1
    property bool batteryCharging: false
    property bool dndEnabled: false
    // Media (MPRIS via playerctl)
    property bool mediaActive: false
    property bool mediaPlaying: false
    property string mediaTitle: ""
    property string mediaArtist: ""

    function togglePopup(name) {
        if (name === "settings") {
            root.activePopup = "";
            root.settingsOpen = !root.settingsOpen;
            return;
        }
        if (name === "packages") {
            root.activePopup = "";
            root.packagesOpen = !root.packagesOpen;
            return;
        }
        if (name === "about") {
            root.activePopup = "";
            root.aboutOpen = !root.aboutOpen;
            return;
        }
        if (name === "monitor") {
            root.activePopup = "";
            root.monitorOpen = !root.monitorOpen;
            return;
        }
        if (name === "snapshots") {
            root.activePopup = "";
            root.snapshotsOpen = !root.snapshotsOpen;
            return;
        }
        if (name === "calculator") {
            root.activePopup = "";
            root.calculatorOpen = !root.calculatorOpen;
            return;
        }
        root.activePopup = (root.activePopup === name) ? "" : name;
        if (root.activePopup === "control") {
            root.refreshStatus();
        }
    }

    function runCmd(cmd) {
        Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; " + cmd]);
        quickRefresh.restart();
    }

    function refreshStatus() {
        if (!statusProc.running) {
            statusProc.running = true;
        }
    }

    Process {
        id: statusProc
        command: [
            "sh", "-c",
            "LC_ALL=C nmcli -t -f WIFI-HW,WIFI general status 2>/dev/null | awk -F: '{print \"WIFIHW=\" $1; print \"WIFI=\" $2}';" +
            "echo SSID=$(LC_ALL=C nmcli -t -f active,ssid dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}');" +
            "echo WIFISTATE=$(LC_ALL=C nmcli -t -f TYPE,STATE device status 2>/dev/null | awk -F: '$1==\"wifi\"{print $2; exit}');" +
            "echo ETHCONN=$(LC_ALL=C nmcli -t -f TYPE,STATE,CONNECTION device status 2>/dev/null | awk -F: '$1==\"ethernet\" && $2==\"connected\"{print $3; exit}');" +
            "echo BT=$(LC_ALL=C bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2; exit}');" +
            "echo VOL=$(LC_ALL=C wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null);" +
            "echo MIC=$(LC_ALL=C wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null);" +
            "echo BRI=$(/usr/bin/ursaos-brightness get 2>/dev/null || echo '');" +
            "echo KBD=$(LC_ALL=C brightnessctl -d '*kbd_backlight*' -m 2>/dev/null | awk -F, '{gsub(/%/,\"\",$4); print $4; exit}');" +
            "if pgrep -x hyprsunset >/dev/null 2>&1; then echo NL=1; else echo NL=0; fi;" +
            "echo NLT=$(python3 -c \"import json,os; p=os.path.expanduser('~/.config/ursaos/plugins/nightlight/config.json'); print(json.load(open(p)).get('temperature',4000) if os.path.isfile(p) else 4000)\" 2>/dev/null || echo 4000);" +
            "if pgrep -x wf-recorder >/dev/null 2>&1; then echo REC=1; else echo REC=0; fi;" +
            "echo PROF=$(LC_ALL=C powerprofilesctl get 2>/dev/null || echo balanced);" +
            "echo BAT=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1);" +
            "echo BATS=$(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n1);" +
            "echo MSTAT=$(LC_ALL=C playerctl status 2>/dev/null || echo none);" +
            "echo MTITLE=$(LC_ALL=C playerctl metadata title 2>/dev/null | head -n1);" +
            "echo MARTIST=$(LC_ALL=C playerctl metadata artist 2>/dev/null | head -n1);" +
            "if command -v mullvad >/dev/null; then echo MULLVAD=yes;" +
            "echo MVSTATE=$(mullvad status 2>/dev/null | awk 'BEGIN{IGNORECASE=1} /disconnected/{print \"disconnected\"; exit} /disconnecting/{print \"disconnecting\"; exit} /connecting/{print \"connecting\"; exit} /connected/{print \"connected\"; exit} /blocked/{print \"blocked\"; exit} {print \"unknown\"; exit}');" +
            "else echo MULLVAD=no; echo MVSTATE=missing; fi;" +
            "if [ -f /usr/share/ursaos/opnsense/OpnsensePopup.qml ]; then echo OPNSENSE=yes; else echo OPNSENSE=no; fi;" +
            "if [ -f /usr/share/ursaos/keepwell/KeepwellPopup.qml ]; then echo KEEPWELL=yes; else echo KEEPWELL=no; fi;" +
            "if [ -f /usr/lib/libhyprbars.so ]; then echo HYPRBARS=yes; else echo HYPRBARS=no; fi;"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                if (s.indexOf("WIFIHW=") === 0) {
                    root.wifiHwPresent = (s.substring(7) === "enabled");
                } else if (s.indexOf("WIFI=") === 0) {
                    root.wifiEnabled = (s.substring(5) === "enabled");
                } else if (s.indexOf("SSID=") === 0) {
                    root.wifiName = s.substring(5);
                } else if (s.indexOf("WIFISTATE=") === 0) {
                    root.wifiConnected = (s.substring(10) === "connected");
                } else if (s.indexOf("ETHCONN=") === 0) {
                    var ec = s.substring(8);
                    root.ethName = ec;
                    root.ethConnected = (ec.length > 0);
                    root.netType = root.wifiConnected ? "wifi" : (root.ethConnected ? "ethernet" : "none");
                } else if (s.indexOf("BT=") === 0) {
                    root.btEnabled = (s.substring(3) === "yes");
                } else if (s.indexOf("VOL=") === 0) {
                    var v = s.substring(4);
                    var newMuted = (v.indexOf("MUTED") !== -1);
                    var m = v.match(/([0-9]+\.[0-9]+)/);
                    var newVol = m ? Math.round(parseFloat(m[1]) * 100) : root.volumePercent;
                    if (root.statusInitialized && (newVol !== root.volumePercent || newMuted !== root.volumeMuted) && root.activePopup !== "control") {
                        root.triggerOsd("volume", newMuted ? "Stumm" : "Lautstärke", newVol, newMuted);
                    }
                    root.volumeMuted = newMuted;
                    root.volumePercent = newVol;
                } else if (s.indexOf("MIC=") === 0) {
                    var mv = s.substring(4);
                    root.micMuted = (mv.indexOf("MUTED") !== -1);
                    var mm = mv.match(/([0-9]+\.[0-9]+)/);
                    if (mm) root.micPercent = Math.round(parseFloat(mm[1]) * 100);
                } else if (s.indexOf("MSTAT=") === 0) {
                    var ms = s.substring(6).trim();
                    root.mediaActive = (ms === "Playing" || ms === "Paused");
                    root.mediaPlaying = (ms === "Playing");
                } else if (s.indexOf("MTITLE=") === 0) {
                    root.mediaTitle = s.substring(7);
                } else if (s.indexOf("MARTIST=") === 0) {
                    root.mediaArtist = s.substring(8);
                } else if (s.indexOf("BRI=") === 0) {
                    var br = s.substring(4);
                    if (br.length > 0) {
                        var newBri = Math.max(1, Math.min(100, parseInt(br, 10)));
                        if (root.statusInitialized && newBri !== root.brightnessPercent && root.activePopup !== "control") {
                            root.triggerOsd("brightness", "Helligkeit", newBri, false);
                        }
                        root.brightnessPercent = newBri;
                    }
                } else if (s.indexOf("KBD=") === 0) {
                    var kb = s.substring(4);
                    if (kb.length > 0) {
                        var newKbd = Math.max(0, Math.min(100, parseInt(kb, 10)));
                        if (root.statusInitialized && newKbd !== root.kbdBrightnessPercent && root.activePopup !== "control") {
                            root.triggerOsd("kbd", "Tastaturlicht", newKbd, false);
                        }
                        root.kbdBrightnessPercent = newKbd;
                    }
                } else if (s.indexOf("NL=") === 0) {
                    root.nightlightEnabled = (s.substring(3) === "1");
                } else if (s.indexOf("NLT=") === 0) {
                    var nt = parseInt(s.substring(4), 10);
                    if (!isNaN(nt) && nt >= 2500 && nt <= 6500) root.nightlightTemp = nt;
                } else if (s.indexOf("REC=") === 0) {
                    var recNow = (s.substring(4) === "1");
                    if (recNow && !root.recordingActive) root.recordingElapsed = 0;
                    root.recordingActive = recNow;
                } else if (s.indexOf("PROF=") === 0) {
                    var p = s.substring(5);
                    if (p.length > 0) root.powerProfile = p;
                } else if (s.indexOf("BAT=") === 0) {
                    var b = s.substring(4);
                    root.batteryPercent = b.length > 0 ? parseInt(b, 10) : -1;
                } else if (s.indexOf("BATS=") === 0) {
                    root.batteryCharging = (s.substring(5) === "Charging");
                    root.statusInitialized = true;
                } else if (s.indexOf("MULLVAD=") === 0) {
                    root.mullvadAvailable = (s.substring(8) === "yes");
                } else if (s.indexOf("MVSTATE=") === 0) {
                    var mvs = s.substring(8);
                    root.mullvadConnected = (mvs === "connected");
                } else if (s.indexOf("OPNSENSE=") === 0) {
                    root.opnsenseInstalled = (s.substring(9) === "yes");
                } else if (s.indexOf("KEEPWELL=") === 0) {
                    root.keepwellInstalled = (s.substring(9) === "yes");
                } else if (s.indexOf("HYPRBARS=") === 0) {
                    root.hyprbarsInstalled = (s.substring(9) === "yes");
                }
            }
        }
    }

    Timer {
        id: quickRefresh
        interval: 300
        repeat: false
        onTriggered: root.refreshStatus()
    }

    Timer {
        id: recBarTimer
        interval: 1000
        repeat: true
        running: root.recordingActive
        onTriggered: root.recordingElapsed += 1
    }

    function stopRecording() {
        root.recordingActive = false;
        root.recordingElapsed = 0;
        root.runCmd("/usr/bin/ursaos-screenshot record-stop");
    }

    Timer {
        id: pollTimer
        interval: root.activePopup === "control" ? 2500 : 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshStatus()
    }

    // Single source of truth for pending updates (bar pill + Store share state, no duplicate checkupdates lock race)
    function refreshUpdates() {
        if (updatesCountProc.running) return;
        root.updatesLoading = true;
        updatesCountProc.running = true;
    }

    function refreshUpdatesCount() {
        root.refreshUpdates();
    }

    Process {
        id: updatesCountProc
        command: [
            "python3", "-c",
            "import json, os, shutil, subprocess\n" +
            "env = dict(os.environ, LC_ALL='C')\n" +
            "def run_rc(cmd, t=20):\n" +
            "    try:\n" +
            "        r = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=t)\n" +
            "        return r.returncode, [l.strip() for l in r.stdout.splitlines() if l.strip()]\n" +
            "    except Exception:\n" +
            "        return -1, []\n" +
            "out = []\n" +
            "c_ursa = c_off = c_aur = c_fp = 0\n" +
            "if shutil.which('checkupdates'):\n" +
            "    rc, sys_lines = run_rc(['checkupdates'])\n" +
            "    sys_ok = rc in (0, 2)\n" +
            "else:\n" +
            "    rc, sys_lines = run_rc(['pacman', '-Qu'])\n" +
            "    sys_ok = rc in (0, 1)\n" +
            "for ln in sys_lines:\n" +
            "    parts = ln.split()\n" +
            "    if len(parts) >= 4 and parts[2] == '->':\n" +
            "        name, old_v, new_v = parts[0], parts[1], parts[3]\n" +
            "        is_ursa = name.startswith('ursaos-')\n" +
            "        src = 'ursaos' if is_ursa else 'official'\n" +
            "        if is_ursa: c_ursa += 1\n" +
            "        else: c_off += 1\n" +
            "        out.append({'name': name, 'ver': old_v + ' → ' + new_v, 'oldVer': old_v, 'newVer': new_v, 'repo': 'ursaos' if is_ursa else 'arch', 'source': src, 'desc': '', 'installed': True, 'isUpdate': True})\n" +
            "if shutil.which('paru'):\n" +
            "    _, aur_lines = run_rc(['paru', '-Qua'])\n" +
            "    for ln in aur_lines:\n" +
            "        parts = ln.split()\n" +
            "        if len(parts) >= 4 and parts[2] == '->':\n" +
            "            c_aur += 1\n" +
            "            out.append({'name': parts[0], 'ver': parts[1] + ' → ' + parts[3], 'oldVer': parts[1], 'newVer': parts[3], 'repo': 'aur', 'source': 'aur', 'desc': '', 'installed': True, 'isUpdate': True})\n" +
            "if shutil.which('flatpak'):\n" +
            "    _, fp_lines = run_rc(['flatpak', 'remote-ls', '--updates', '--columns=application,version,name'])\n" +
            "    for ln in fp_lines:\n" +
            "        cols = ln.split('\\t')\n" +
            "        if not cols or not cols[0]: continue\n" +
            "        aid = cols[0].strip()\n" +
            "        new_v = cols[1].strip() if len(cols) > 1 and cols[1].strip() else 'Update'\n" +
            "        label = cols[2].strip() if len(cols) > 2 else ''\n" +
            "        c_fp += 1\n" +
            "        out.append({'name': aid, 'ver': new_v, 'oldVer': 'installiert', 'newVer': new_v, 'repo': 'flatpak', 'source': 'flatpak', 'desc': label, 'installed': True, 'isUpdate': True})\n" +
            "print(json.dumps({'ok': sys_ok, 'items': out, 'ursaos': c_ursa, 'official': c_off, 'aur': c_aur, 'flatpak': c_fp}))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d && Array.isArray(d.items)) {
                        if (d.ok !== false || d.items.length > 0 || root.pendingUpdates.length === 0) {
                            root.pendingUpdates = d.items;
                            root.updatesUrsaCount = Number(d.ursaos || 0);
                            root.updatesOfficialCount = Number(d.official || 0);
                            root.updatesAurCount = Number(d.aur || 0);
                            root.updatesFlatpakCount = Number(d.flatpak || 0);
                            root.updatesCount = root.pendingUpdates.length;
                        }
                    }
                } catch (e) {}
                root.updatesLoading = false;
                root.updatesRev += 1;
            }
        }
        onExited: {
            if (root.updatesLoading) {
                root.updatesLoading = false;
                root.updatesRev += 1;
            }
        }
    }

    Timer {
        id: updatesInitTimer
        interval: 8000
        running: true
        repeat: false
        onTriggered: root.refreshUpdates()
    }

    Timer {
        id: updatesPollTimer
        interval: 1800000 // 30 min
        running: true
        repeat: true
        onTriggered: root.refreshUpdates()
    }

    // Debounced auto-refresh whenever pacman finishes an install/upgrade/remove
    // so the bar indicator drops to 0 right after `pacman -Syu` or `ursaos-update`.
    Timer {
        id: pacmanLogRefreshTimer
        interval: 4000
        running: false
        repeat: false
        onTriggered: root.refreshUpdates()
    }

    FileView {
        id: pacmanLogWatch
        path: "/var/log/pacman.log"
        watchChanges: true
        printErrors: false
        onFileChanged: pacmanLogRefreshTimer.restart()
    }

    Variants {
        model: Quickshell.screens

        Background {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        ClockPopup {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        WeatherPopup {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        ControlCenter {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    AboutPopup {
        shellRoot: root
    }

    // Standalone tileable FloatingWindow (single instance across monitors)
    Settings {
        shellRoot: root
    }

    Monitor {
        shellRoot: root
    }

    Variants {
        model: Quickshell.screens

        Clipboard {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        Updates {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Snapshots {
        shellRoot: root
    }

    Variants {
        model: Quickshell.screens

        AgentsPopup {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        Agents {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    // Standalone tileable FloatingWindow (single instance across monitors)
    Packages {
        shellRoot: root
    }

    Calculator {
        shellRoot: root
    }

    PolkitDialog {
        shellRoot: root
    }

    Variants {
        model: Quickshell.screens

        Screenshot {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        NetworkPopup {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        MullvadPopup {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    // Optional package hook: ursaos-opnsense (not installed by default)
    Variants {
        model: root.opnsenseInstalled ? Quickshell.screens : []

        Loader {
            id: opnsenseLoader
            required property var modelData
            active: root.opnsenseInstalled
            Component.onCompleted: {
                if (active) {
                    setSource("file:///usr/share/ursaos/opnsense/OpnsensePopup.qml", {
                        screen: opnsenseLoader.modelData,
                        shellRoot: root,
                        theme: Theme
                    });
                }
            }
        }
    }

    // Optional package hook: ursaos-keepwell (not installed by default)
    Variants {
        model: root.keepwellInstalled ? Quickshell.screens : []

        Loader {
            id: keepwellLoader
            required property var modelData
            active: root.keepwellInstalled
            Component.onCompleted: {
                if (active) {
                    setSource("file:///usr/share/ursaos/keepwell/KeepwellPopup.qml", {
                        screen: keepwellLoader.modelData,
                        shellRoot: root
                    });
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        KeybindingsPopup {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        Launcher {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Switcher {
        id: switcherPopup
        shellRoot: root
    }

    Variants {
        model: Quickshell.screens

        Osd {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        Notifications {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        PowerMenu {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    Variants {
        model: Quickshell.screens

        Screensaver {
            required property var modelData
            screen: modelData
            shellRoot: root
        }
    }

    LockScreen {
        shellRoot: root
    }
}
