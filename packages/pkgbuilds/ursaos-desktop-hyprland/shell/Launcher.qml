// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Launcher — Raycast-inspired command palette in pure QML.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: launcher
    required property var shellRoot

    visible: shellRoot.activePopup === "launcher"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: -1

    property string query: ""
    property int selectedIndex: 0
    property real reveal: 0
    property bool showActions: false
    property int actionIndex: 0
    property var fileResults: []
    property var clipResults: []
    property string lastFileQuery: ""

    // Pinned everyday favorites shown first when query is empty
    readonly property var favoriteKeywords: [
        "dateien", "files", "chromium", "firefox", "kitty", "bearhub", "bearwave"
    ]

    // Clutter & duplicates hidden from default browse list (still findable by searching)
    readonly property var hiddenDefaultPatterns: [
        "tray", "begrüßungsassistent", "betrachter für abgestürzte",
        "cmake", "qt ", "avahi", "bssh", "bvnc", "lstopo", "qv4l2",
        "qvidcap", "uuctl", "designer", "linguist", "assistant",
        "xdg-desktop", "kmenuedit", "drkonqi", "systemmonitor",
        "software token", "mpv media player", "timeshift"
    ]

    function toggleFavoriteForApp(entry) {
        if (!entry) return;
        var cfg = Object.assign({}, shellRoot.launcherConfig || {});
        var favs = Array.isArray(cfg.favorites) ? cfg.favorites.slice() : [];
        var id = String(entry.id || entry.name || "").toLowerCase();
        var name = String(entry.name || "").toLowerCase();
        var idx = -1;
        for (var i = 0; i < favs.length; i++) {
            var f = String(favs[i] || "").toLowerCase();
            if (f === id || f === name) { idx = i; break; }
        }
        if (idx >= 0) favs.splice(idx, 1);
        else favs.push(String(entry.id || entry.name));
        shellRoot.saveLauncherConfig({ favorites: favs });
    }

    function hideAppFromDefault(entry) {
        if (!entry) return;
        var cfg = Object.assign({}, shellRoot.launcherConfig || {});
        var hid = Array.isArray(cfg.hidden) ? cfg.hidden.slice() : [];
        var key = String(entry.name || entry.id || "");
        if (key && hid.indexOf(key) === -1) hid.push(key);
        shellRoot.saveLauncherConfig({ hidden: hid });
    }

    function availableActionsFor(item) {
        if (!item) return [];
        var acts = [];
        if (item.kind === "app" && item.entry) {
            var fav = isFavorite(item.entry);
            acts.push({ id: "open", label: "App öffnen", shortcut: "↵" });
            acts.push({ id: "fav", label: fav ? "Aus Favoriten entfernen" : "Als Favorit anheften", shortcut: "" });
            acts.push({ id: "hide", label: "Aus Startliste ausblenden", shortcut: "" });
            acts.push({ id: "copyName", label: "Name kopieren", shortcut: "" });
            acts.push({ id: "copyId", label: "App-ID kopieren", shortcut: "" });
        } else if (item.kind === "file") {
            acts.push({ id: "open", label: item.isDir ? "Ordner öffnen" : "Datei öffnen", shortcut: "↵" });
            acts.push({ id: "copyPath", label: "Pfad kopieren", shortcut: "" });
        } else if (item.kind === "clip") {
            acts.push({ id: "open", label: "In Zwischenablage kopieren", shortcut: "↵" });
        } else if (item.kind === "cmd") {
            acts.push({ id: "open", label: "Befehl ausführen", shortcut: "↵" });
            acts.push({ id: "copyCmd", label: "Befehl kopieren", shortcut: "" });
        }
        return acts;
    }

    function runContextAction(actId) {
        var item = currentItem();
        showActions = false;
        if (!item) return;
        if (actId === "open") { executeCurrent(); return; }
        if (actId === "fav" && item.entry) toggleFavoriteForApp(item.entry);
        else if (actId === "hide" && item.entry) hideAppFromDefault(item.entry);
        else if (actId === "copyName") shellRoot.runCmd("printf '%s' " + JSON.stringify(item.title || "") + " | wl-copy");
        else if (actId === "copyId" && item.entry) shellRoot.runCmd("printf '%s' " + JSON.stringify(String(item.entry.id || "")) + " | wl-copy");
        else if (actId === "copyPath") shellRoot.runCmd("printf '%s' " + JSON.stringify(item.path || "") + " | wl-copy");
        else if (actId === "copyCmd") shellRoot.runCmd("printf '%s' " + JSON.stringify(item.cmd || "") + " | wl-copy");
    }

    Process {
        id: fileBrowseProc
        command: [
            "python3", "-c",
            "import json, os, sys\n" +
            "raw = sys.argv[1].strip()\n" +
            "exp = os.path.expanduser(raw)\n" +
            "if os.path.isdir(exp):\n" +
            "    folder, needle = exp, ''\n" +
            "else:\n" +
            "    folder, needle = os.path.dirname(exp) or '/', os.path.basename(exp).lower()\n" +
            "rows = []\n" +
            "if os.path.isdir(folder):\n" +
            "    try:\n" +
            "        for name in sorted(os.listdir(folder), key=lambda s: s.lower()):\n" +
            "            if name.startswith('.') and not needle.startswith('.'): continue\n" +
            "            if needle and needle not in name.lower(): continue\n" +
            "            full = os.path.join(folder, name)\n" +
            "            rows.append({'name': name, 'path': full, 'isDir': os.path.isdir(full)})\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "rows.sort(key=lambda r: (not r['isDir'], r['name'].lower()))\n" +
            "print(json.dumps(rows[:20]))\n",
            launcher.lastFileQuery
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var arr = JSON.parse((this.text || "").trim() || "[]");
                    launcher.fileResults = Array.isArray(arr) ? arr : [];
                    launcher.selectedIndex = launcher.firstSelectableIndex();
                } catch (e) {}
            }
        }
    }

    Process {
        id: clipBrowseProc
        command: ["sh", "-c", "cliphist list 2>/dev/null | head -n 40"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (this.text || "").split("\n");
                var out = [];
                for (var i = 0; i < lines.length; i++) {
                    var ln = lines[i].trim();
                    if (!ln) continue;
                    var tab = ln.indexOf("\t");
                    if (tab === -1) continue;
                    var cid = ln.substring(0, tab);
                    var preview = ln.substring(tab + 1).replace(/\s+/g, " ").trim();
                    if (preview.indexOf("[[ binary data") === 0) preview = "[Bild / Binär]";
                    out.push({ id: cid, raw: ln, text: preview });
                }
                launcher.clipResults = out;
                launcher.selectedIndex = launcher.firstSelectableIndex();
            }
        }
    }

    readonly property var searchEngines: ({
        "duckduckgo": { label: "DuckDuckGo", url: "https://duckduckgo.com/?q=" },
        "startpage":  { label: "Startpage",  url: "https://www.startpage.com/sp/search?query=" },
        "google":     { label: "Google",     url: "https://www.google.com/search?q=" },
        "brave":      { label: "Brave",      url: "https://search.brave.com/search?q=" },
        "kagi":       { label: "Kagi",       url: "https://kagi.com/search?q=" },
        "wikipedia":  { label: "Wikipedia",  url: "https://de.wikipedia.org/w/index.php?search=" }
    })

    // Built-in quick system commands
    readonly property var systemCommands: [
        {
            kind: "cmd",
            title: "Einstellungen öffnen",
            subtitle: "Netzwerk, Benutzer, Audio & System",
            tag: "System",
            glyph: "settings",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleSettings"
        },
        {
            kind: "cmd",
            title: "Systemmonitor öffnen",
            subtitle: "CPU, RAM, Prozesse & Netzwerk live",
            tag: "System",
            glyph: "gauge",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleMonitor"
        },
        {
            kind: "cmd",
            title: "Zwischenablage öffnen",
            subtitle: "Verlauf durchsuchen (Text & Bilder)",
            tag: "Werkzeug",
            glyph: "clipboard",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleClipboard"
        },
        {
            kind: "cmd",
            title: "Updates öffnen",
            subtitle: "Ausstehende Pakete & Verlauf",
            tag: "System",
            glyph: "refresh",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleUpdates"
        },
        {
            kind: "cmd",
            title: "Snapshots öffnen",
            subtitle: "Btrfs / Snapper & Limine-Bootmenü",
            tag: "System",
            glyph: "shield",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleSnapshots"
        },
        {
            kind: "cmd",
            title: "Web-Apps verwalten",
            subtitle: "Webseiten als Desktop-Apps anlegen (Deskify)",
            tag: "Werkzeug",
            glyph: "globe",
            actionLabel: "Öffnen",
            cmd: "ursaos-webapps"
        },
        {
            kind: "cmd",
            title: "Agenten öffnen",
            subtitle: "KI-CLIs, Desktop-Apps & lokale Modelle",
            tag: "KI",
            glyph: "bot",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleAgents"
        },
        {
            kind: "cmd",
            title: "Store (Pakete)",
            subtitle: "Pacman, AUR & Flatpak durchsuchen und installieren",
            tag: "Store",
            glyph: "grid",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos togglePackages"
        },
        {
            kind: "cmd",
            title: "Pakete installieren (Pacman)",
            subtitle: "Offizielle Arch/UrsaOS-Repos durchsuchen & installieren",
            tag: "Pakete",
            glyph: "search",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos togglePackages"
        },
        {
            kind: "cmd",
            title: "AUR-Pakete installieren (Paru)",
            subtitle: "AUR durchsuchen (inkl. PKGBUILD-Vorschau)",
            tag: "AUR",
            glyph: "search",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos togglePackagesAur"
        },
        {
            kind: "cmd",
            title: "Rechner öffnen",
            subtitle: "Standard, Einheiten & Verlauf",
            tag: "Werkzeug",
            glyph: "grid",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleCalculator"
        },
        {
            kind: "cmd",
            title: "WLAN umschalten",
            subtitle: shellRoot.wifiConnected
                      ? (shellRoot.wifiName.length > 0 ? ("Verbunden: " + shellRoot.wifiName) : "Verbunden")
                      : (shellRoot.ethConnected
                         ? "Nicht verbunden (LAN aktiv)"
                         : (!shellRoot.wifiHwPresent ? "Keine WLAN-Hardware" : (shellRoot.wifiEnabled ? "Nicht verbunden" : "Ausgeschaltet"))),
            tag: "System",
            glyph: "wifi",
            actionLabel: "Umschalten",
            cmd: "nmcli radio wifi " + (shellRoot.wifiEnabled ? "off" : "on")
        },
        {
            kind: "cmd",
            title: "Bluetooth umschalten",
            subtitle: shellRoot.btEnabled ? "Derzeit eingeschaltet" : "Derzeit ausgeschaltet",
            tag: "System",
            glyph: "bluetooth",
            actionLabel: "Umschalten",
            cmd: "bluetoothctl power " + (shellRoot.btEnabled ? "off" : "on")
        },
        {
            kind: "cmd",
            title: "Audio stummschalten",
            subtitle: shellRoot.volumeMuted ? "Stummgeschaltet" : ("Lautstärke " + shellRoot.volumePercent + " %"),
            tag: "Audio",
            glyph: "volume",
            actionLabel: "Umschalten",
            cmd: "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
        },
        {
            kind: "cmd",
            title: "Screenshot aufnehmen",
            subtitle: "Bereich, Fenster oder Bildschirm",
            tag: "Werkzeug",
            glyph: "camera",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleScreenshot"
        },
        {
            kind: "cmd",
            title: "Bildschirm sperren",
            subtitle: "Aktuelle Sitzung sperren",
            tag: "System",
            glyph: "lock",
            actionLabel: "Sperren",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos lock"
        },
        {
            kind: "cmd",
            title: "Neu starten",
            subtitle: "System sauber neu starten",
            tag: "Energie",
            glyph: "reboot",
            actionLabel: "Neustart",
            cmd: "systemctl reboot"
        },
        {
            kind: "cmd",
            title: "Fenstermodus wechseln",
            subtitle: "Tiling → Scrolling → Floating (Super+M)",
            tag: "Fenster",
            glyph: "grid",
            actionLabel: "Wechseln",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos cycleWindowMode"
        },
        {
            kind: "cmd",
            title: "Fenstermodus: Tiling",
            subtitle: "Fenster automatisch nebeneinander anordnen",
            tag: "Fenster",
            glyph: "grid",
            actionLabel: "Aktivieren",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos setWindowMode tiling"
        },
        {
            kind: "cmd",
            title: "Fenstermodus: Scrolling",
            subtitle: "Horizontales Scroll-Layout (Hyprland)",
            tag: "Fenster",
            glyph: "grid",
            actionLabel: "Aktivieren",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos setWindowMode scrolling"
        },
        {
            kind: "cmd",
            title: "Fenstermodus: Floating",
            subtitle: "Freie Fenster mit Titelleiste",
            tag: "Fenster",
            glyph: "grid",
            actionLabel: "Aktivieren",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos setWindowMode floating"
        },
        {
            kind: "cmd",
            title: "Theme: Taiga",
            subtitle: "Tannenmoos & Eisminze aktivieren",
            tag: "Design",
            glyph: "settings",
            actionLabel: "Anwenden",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos setTheme taiga"
        },
        {
            kind: "cmd",
            title: "Theme: Polar Slate",
            subtitle: "Arktischer Schiefer & Gletscher aktivieren",
            tag: "Design",
            glyph: "settings",
            actionLabel: "Anwenden",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos setTheme polar"
        },
        {
            kind: "cmd",
            title: "Theme: Warm Obsidian",
            subtitle: "Kohle & Kupfer-Terrakotta aktivieren",
            tag: "Design",
            glyph: "settings",
            actionLabel: "Anwenden",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos setTheme obsidian"
        },
        {
            kind: "cmd",
            title: "Theme: Nordic Mist",
            subtitle: "Nordischer Nebel & Frost aktivieren",
            tag: "Design",
            glyph: "settings",
            actionLabel: "Anwenden",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos setTheme nordic"
        },
        {
            kind: "cmd",
            title: "Bildschirmschoner starten",
            subtitle: "Taiga-Screensaver sofort anzeigen",
            tag: "System",
            glyph: "lock",
            actionLabel: "Starten",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos showScreensaver"
        },
        {
            kind: "cmd",
            title: "Bereitschaft (Standby)",
            subtitle: "Computer in den Energiesparmodus versetzen",
            tag: "Energie",
            glyph: "power",
            actionLabel: "Standby",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos lock && sleep 0.25 && systemctl suspend"
        },
        {
            kind: "cmd",
            title: "Ausschalten",
            subtitle: "Computer herunterfahren",
            tag: "Energie",
            glyph: "power",
            actionLabel: "Ausschalten",
            cmd: "systemctl poweroff"
        }
    ]

    function evalMath(raw) {
        var s = raw.trim().replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/");
        if (s.length < 3) return null;
        if (!/^[0-9+\-*/().\s%^]+$/.test(s)) return null;
        if (!/[+\-*/%^]/.test(s)) return null;
        try {
            var expr = s.replace(/\^/g, "**");
            var val = Function("\"use strict\"; return (" + expr + ");")();
            if (typeof val !== "number" || !isFinite(val)) return null;
            var rounded = Math.round(val * 1000000) / 1000000;
            return { expr: raw.trim(), result: String(rounded) };
        } catch (e) {
            return null;
        }
    }

    function isHiddenDefault(entry) {
        var n = (entry.name || "").toLowerCase();
        var id = String(entry.id || "").toLowerCase();
        var userHidden = (shellRoot.launcherConfig && Array.isArray(shellRoot.launcherConfig.hidden)) ? shellRoot.launcherConfig.hidden : [];
        for (var u = 0; u < userHidden.length; u++) {
            var uh = String(userHidden[u] || "").trim().toLowerCase();
            if (uh && (n.indexOf(uh) !== -1 || id.indexOf(uh) !== -1)) return true;
        }
        for (var i = 0; i < hiddenDefaultPatterns.length; i++) {
            if (n.indexOf(hiddenDefaultPatterns[i]) !== -1) return true;
        }
        return false;
    }

    function isFavorite(entry) {
        var n = (entry.name || "").toLowerCase();
        var id = String(entry.id || "").toLowerCase();
        var userFavs = (shellRoot.launcherConfig && Array.isArray(shellRoot.launcherConfig.favorites)) ? shellRoot.launcherConfig.favorites : [];
        for (var u = 0; u < userFavs.length; u++) {
            var uf = String(userFavs[u] || "").trim().toLowerCase();
            if (uf && (n === uf || n.indexOf(uf) === 0 || id.indexOf(uf) !== -1)) return true;
        }
        for (var i = 0; i < favoriteKeywords.length; i++) {
            if (n === favoriteKeywords[i] || n.indexOf(favoriteKeywords[i]) === 0) return true;
        }
        return false;
    }

    function frecencyScore(entry) {
        var h = shellRoot.launcherHistory || ({});
        var rec = h[String(entry.id || "")];
        if (!rec) return 0;
        var count = Number(rec.count || 0);
        var ageSec = Math.max(1, (Date.now() / 1000) - Number(rec.last || 0));
        var recency = ageSec < 3600 ? 6 : (ageSec < 86400 ? 4 : (ageSec < 604800 ? 2 : 1));
        return count * 2 + recency;
    }

    // Lightweight subsequence fuzzy score (returns -1 if no match, lower = better)
    function fuzzyScore(needle, hay) {
        if (!needle || !hay) return -1;
        var idx = hay.indexOf(needle);
        if (idx === 0) return 0;
        if (idx > 0 && hay.charAt(idx - 1) === " ") return 1;
        if (idx > 0) return 2 + Math.min(3, idx * 0.05);
        // Subsequence match (tolerates minor omissions/typos)
        var ni = 0, gaps = 0, last = -1;
        for (var hi = 0; hi < hay.length && ni < needle.length; hi++) {
            if (hay.charAt(hi) === needle.charAt(ni)) {
                if (last >= 0 && hi - last > 1) gaps += (hi - last - 1);
                last = hi;
                ni++;
            }
        }
        if (ni === needle.length && gaps <= needle.length * 2 + 2) {
            return 5 + gaps * 0.1;
        }
        return -1;
    }

    function appToRow(entry, section) {
        return {
            kind: "app",
            section: section,
            title: entry.name || "",
            subtitle: entry.comment || entry.genericName || "",
            tag: "App",
            icon: entry.icon || "",
            glyph: (entry.name || "?").substring(0, 1).toUpperCase(),
            actionLabel: "Öffnen",
            entry: entry
        };
    }

    // Deduplicate desktop entries by display name (prefer ursaos-* over legacy/upstream duplicates)
    function dedupeApps(entries) {
        var best = {};
        var order = [];
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i];
            if (!e || e.noDisplay) continue;
            var id = String(e.id || "").toLowerCase();
            if (id.indexOf("omarchyfiles") !== -1) continue;
            var key = String(e.name || "").trim().toLowerCase();
            if (!key) continue;
            var isUrsaos = id.indexOf("ursaos-") === 0;
            if (!(key in best)) {
                best[key] = { entry: e, ursaos: isUrsaos };
                order.push(key);
            } else if (isUrsaos && !best[key].ursaos) {
                best[key] = { entry: e, ursaos: true };
            }
        }
        var out = [];
        for (var j = 0; j < order.length; j++) out.push(best[order[j]].entry);
        return out;
    }

    // Unified ranked list of rows (sections, prefixes, calculator, commands, apps, web)
    readonly property var rows: {
        var rawQ = query.trim();
        var q = rawQ.toLowerCase();
        var cfg = shellRoot.launcherConfig || ({});
        var engKey = (cfg.searchEngine && searchEngines[cfg.searchEngine]) ? cfg.searchEngine : "duckduckgo";
        var eng = searchEngines[engKey];
        var webFallback = cfg.webFallback !== false;
        var maxResults = Math.max(6, Math.min(50, Number(cfg.maxResults || 20)));
        var emptyCmdCount = Math.max(3, Math.min(20, Number(cfg.emptyCmdCount || 8)));

        var out = [];
        var allApps = dedupeApps(DesktopEntries.applications.values);

        // Quick prefix: '~' or '/' browses local files/folders
        if (rawQ.indexOf("~/") === 0 || rawQ === "~" || rawQ.indexOf("/") === 0) {
            out.push({ isHeader: true, title: "Dateien · " + rawQ });
            for (var fi2 = 0; fi2 < launcher.fileResults.length; fi2++) {
                var fr = launcher.fileResults[fi2];
                out.push({
                    kind: "file",
                    title: fr.name,
                    subtitle: fr.path,
                    path: fr.path,
                    isDir: Boolean(fr.isDir),
                    tag: fr.isDir ? "Ordner" : "Datei",
                    glyph: fr.isDir ? "grid" : "search",
                    actionLabel: "Öffnen",
                    cmd: fr.isDir
                         ? ("ursaos-files " + JSON.stringify(fr.path) + " &")
                         : ("xdg-open " + JSON.stringify(fr.path) + " &")
                });
            }
            return out;
        }

        // Quick prefix: 'cb' / 'cb <suchtext>' searches clipboard history
        if (q === "cb" || q.indexOf("cb ") === 0) {
            var cbq = q.length > 3 ? q.substring(3).trim() : "";
            out.push({ isHeader: true, title: "Zwischenablage" });
            var cShown = 0;
            for (var ci2 = 0; ci2 < launcher.clipResults.length && cShown < 18; ci2++) {
                var cr = launcher.clipResults[ci2];
                if (cbq && cr.text.toLowerCase().indexOf(cbq) === -1) continue;
                cShown++;
                out.push({
                    kind: "clip",
                    title: cr.text,
                    subtitle: "",
                    tag: "Kopieren",
                    glyph: "clipboard",
                    actionLabel: "Kopieren",
                    cmd: "cliphist decode " + cr.id + " | wl-copy"
                });
            }
            return out;
        }

        // Quick prefix: '?' forces instant web search
        if (rawQ.indexOf("?") === 0) {
            var wq = rawQ.substring(1).trim();
            out.push({ isHeader: true, title: "Websuche · " + eng.label });
            out.push({
                kind: "web",
                title: wq.length > 0 ? ("Suchen nach „" + wq + "“") : "Suchbegriff eingeben …",
                subtitle: eng.label + " im Standardbrowser öffnen",
                tag: "Web",
                glyph: "globe",
                actionLabel: "Suchen",
                cmd: wq.length > 0 ? ("xdg-open " + JSON.stringify(eng.url + encodeURIComponent(wq)) + " &") : ""
            });
            return out;
        }

        // Quick prefix: '>' filters commands only
        if (rawQ.indexOf(">") === 0) {
            var cq = rawQ.substring(1).trim().toLowerCase();
            var filteredCmds = [];
            for (var ci = 0; ci < systemCommands.length; ci++) {
                var sc0 = systemCommands[ci];
                var hay0 = (sc0.title + " " + sc0.subtitle + " " + sc0.tag).toLowerCase();
                if (!cq || fuzzyScore(cq, hay0) >= 0) filteredCmds.push(sc0);
            }
            if (filteredCmds.length > 0) {
                out.push({ isHeader: true, title: "Befehle (" + filteredCmds.length + ")" });
                for (var fi = 0; fi < filteredCmds.length; fi++) out.push(filteredCmds[fi]);
            }
            return out;
        }

        // 1. Live Calculator result (supports '=' prefix)
        var calcInput = rawQ.indexOf("=") === 0 ? rawQ.substring(1) : rawQ;
        var math = evalMath(calcInput);
        if (math !== null) {
            out.push({ isHeader: true, title: "Rechner" });
            out.push({
                kind: "calc",
                title: math.expr,
                result: math.result,
                tag: "Kopieren",
                actionLabel: "Kopieren",
                cmd: "printf '%s' " + JSON.stringify(math.result) + " | wl-copy"
            });
            if (rawQ.indexOf("=") === 0) return out;
        }

        if (q.length === 0) {
            // Curated Raycast-style empty state: Vorschläge (Frecency + Favoriten) -> Befehle -> Apps
            var favs = [];
            var others = [];
            for (var i = 0; i < allApps.length; i++) {
                var e = allApps[i];
                if (!e || e.noDisplay || isHiddenDefault(e)) continue;
                if (isFavorite(e) || frecencyScore(e) > 0) {
                    favs.push(e);
                } else {
                    others.push(e);
                }
            }
            favs.sort(function(a, b) {
                var fb = frecencyScore(b) - frecencyScore(a);
                if (fb !== 0) return fb;
                return (a.name || "").localeCompare(b.name || "");
            });
            others.sort(function(a, b) { return (a.name || "").localeCompare(b.name || ""); });

            if (favs.length > 0) {
                out.push({ isHeader: true, title: "Vorgeschlagen" });
                for (var f = 0; f < Math.min(8, favs.length); f++) out.push(appToRow(favs[f], "Vorgeschlagen"));
            }

            out.push({ isHeader: true, title: "Befehle (Tipp: > für alle · ? Web · = Rechner)" });
            for (var c = 0; c < Math.min(emptyCmdCount, systemCommands.length); c++) {
                out.push(systemCommands[c]);
            }

            if (others.length > 0) {
                out.push({ isHeader: true, title: "Anwendungen" });
                for (var o = 0; o < Math.min(maxResults, others.length); o++) {
                    out.push(appToRow(others[o], "Anwendungen"));
                }
            }
            return out;
        }

        // Ranked fuzzy search mode (Name + Keywords + Exec + Comment + GenericName + ID)
        var appMatches = [];
        for (var j = 0; j < allApps.length; j++) {
            var a = allApps[j];
            if (!a || a.noDisplay) continue;
            var name = (a.name || "").toLowerCase();
            var desc = (a.comment || "").toLowerCase();
            var gen = (a.genericName || "").toLowerCase();
            var idStr = String(a.id || "").toLowerCase();
            var kwStr = "";
            try { kwStr = Array.isArray(a.keywords) ? a.keywords.join(" ").toLowerCase() : String(a.keywords || "").toLowerCase(); } catch (err) {}
            var sName = fuzzyScore(q, name);
            var sMeta = fuzzyScore(q, desc + " " + gen + " " + kwStr + " " + idStr);
            var bestScore = -1;
            if (sName >= 0) bestScore = sName;
            else if (sMeta >= 0) bestScore = 4 + sMeta;
            if (bestScore >= 0) {
                // Mild frecency boost keeps favorite everyday apps near the top
                bestScore -= Math.min(1.8, frecencyScore(a) * 0.12);
                appMatches.push({ score: bestScore, entry: a });
            }
        }
        appMatches.sort(function(x, y) {
            if (x.score !== y.score) return x.score - y.score;
            return (x.entry.name || "").localeCompare(y.entry.name || "");
        });

        var cmdMatches = [];
        for (var k = 0; k < systemCommands.length; k++) {
            var sc = systemCommands[k];
            var st = (sc.title + " " + sc.subtitle + " " + sc.tag).toLowerCase();
            var scScore = fuzzyScore(q, st);
            if (scScore >= 0) cmdMatches.push({ score: scScore, cmd: sc });
        }
        cmdMatches.sort(function(x, y) { return x.score - y.score; });

        if (appMatches.length > 0) {
            out.push({ isHeader: true, title: "Anwendungen" });
            for (var m = 0; m < Math.min(maxResults, appMatches.length); m++) {
                out.push(appToRow(appMatches[m].entry, "Anwendungen"));
            }
        }

        if (cmdMatches.length > 0) {
            out.push({ isHeader: true, title: "Befehle" });
            for (var n = 0; n < Math.min(12, cmdMatches.length); n++) {
                out.push(cmdMatches[n].cmd);
            }
        }

        // Configurable web search fallback at bottom
        if (webFallback) {
            out.push({ isHeader: true, title: "Web · " + eng.label });
            out.push({
                kind: "web",
                title: "Im Web suchen: „" + rawQ + "“",
                subtitle: eng.label + " im Standardbrowser öffnen",
                tag: "Web",
                glyph: "globe",
                actionLabel: "Suchen",
                cmd: "xdg-open " + JSON.stringify(eng.url + encodeURIComponent(rawQ)) + " &"
            });
        }

        return out;
    }

    function firstSelectableIndex() {
        for (var i = 0; i < rows.length; i++) {
            if (!rows[i].isHeader) return i;
        }
        return -1;
    }

    function moveSelection(delta) {
        if (rows.length === 0) return;
        var idx = selectedIndex;
        for (var step = 0; step < rows.length; step++) {
            idx = (idx + delta + rows.length) % rows.length;
            if (!rows[idx].isHeader) {
                selectedIndex = idx;
                resultsList.positionViewAtIndex(idx, ListView.Contain);
                return;
            }
        }
    }

    function currentItem() {
        if (selectedIndex >= 0 && selectedIndex < rows.length && !rows[selectedIndex].isHeader) {
            return rows[selectedIndex];
        }
        var first = firstSelectableIndex();
        return first >= 0 ? rows[first] : null;
    }

    function executeCurrent() {
        var item = currentItem();
        if (!item) return;
        shellRoot.activePopup = "";
        if (item.kind === "app" && item.entry) {
            shellRoot.recordLauncherApp(item.entry.id);
            item.entry.execute();
        } else if (item.cmd) {
            shellRoot.runCmd(item.cmd);
        }
    }

    onVisibleChanged: {
        if (visible) {
            query = "";
            showActions = false;
            actionIndex = 0;
            searchInput.text = "";
            selectedIndex = firstSelectableIndex();
            reveal = 0;
            openAnim.restart();
            searchInput.forceActiveFocus();
        }
    }

    onQueryChanged: {
        showActions = false;
        var rawQ = query.trim();
        var lowQ = rawQ.toLowerCase();
        if (rawQ.indexOf("~/") === 0 || rawQ === "~" || rawQ.indexOf("/") === 0) {
            lastFileQuery = rawQ;
            fileBrowseProc.running = false;
            fileBrowseProc.running = true;
        } else if (lowQ === "cb" || lowQ.indexOf("cb ") === 0) {
            if (!clipBrowseProc.running && launcher.clipResults.length === 0) {
                clipBrowseProc.running = true;
            }
        }
        selectedIndex = firstSelectableIndex();
        if (resultsList.count > 0) resultsList.positionViewAtIndex(0, ListView.Beginning);
    }

    NumberAnimation {
        id: openAnim
        target: launcher
        property: "reveal"
        from: 0
        to: 1
        duration: 140
        easing.type: Easing.OutCubic
    }

    // Dim backdrop — click outside to dismiss
    Rectangle {
        anchors.fill: parent
        color: "#70070a09"
        opacity: launcher.reveal

        MouseArea {
            anchors.fill: parent
            onClicked: launcher.shellRoot.activePopup = ""
        }
    }

    // Centered Raycast-class command palette
    Item {
        id: paletteShell
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.max(82, Math.round(parent.height * 0.16))
        width: Math.min(640, parent.width - 40)
        height: card.height
        opacity: launcher.reveal
        scale: 0.97 + 0.03 * launcher.reveal

        Rectangle {
            id: card
            width: parent.width
            height: cardCol.implicitHeight
            radius: Theme.radiusLg
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: cardCol
                width: parent.width
                spacing: 0

                // --- Command Input Header ---
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 16
                        spacing: 12

                        // Minimal search vector icon
                        Icon {
                            name: "search"
                            size: 18
                            color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.text
                            selectionColor: Theme.accentSoft
                            selectedTextColor: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 17 + Theme.fontOffset)
                            font.weight: Font.Normal
                            clip: true
                            onTextChanged: launcher.query = text

                            Text {
                                visible: searchInput.text.length === 0
                                text: "Suche nach Apps, Befehlen oder rechne …"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 17 + Theme.fontOffset)
                            }

                            Keys.onPressed: function(event) {
                                if (launcher.showActions) {
                                    var acts = launcher.availableActionsFor(launcher.currentItem());
                                    if (event.key === Qt.Key_Escape || (event.key === Qt.Key_K && (event.modifiers & Qt.ControlModifier))) {
                                        launcher.showActions = false;
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Down) {
                                        if (acts.length > 0) launcher.actionIndex = (launcher.actionIndex + 1) % acts.length;
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Up) {
                                        if (acts.length > 0) launcher.actionIndex = (launcher.actionIndex - 1 + acts.length) % acts.length;
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        if (acts.length > 0 && acts[launcher.actionIndex]) launcher.runContextAction(acts[launcher.actionIndex].id);
                                        event.accepted = true;
                                    }
                                    return;
                                }
                                if (event.key === Qt.Key_K && (event.modifiers & Qt.ControlModifier)) {
                                    var curActs = launcher.availableActionsFor(launcher.currentItem());
                                    if (curActs.length > 0) {
                                        launcher.actionIndex = 0;
                                        launcher.showActions = true;
                                    }
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Escape) {
                                    launcher.shellRoot.activePopup = "";
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_N && (event.modifiers & Qt.ControlModifier))) {
                                    launcher.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier))) {
                                    launcher.moveSelection(-1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    launcher.executeCurrent();
                                    event.accepted = true;
                                }
                            }
                        }

                        Rectangle {
                            visible: searchInput.text.length > 0
                            width: 22
                            height: 22
                            radius: Theme.radiusMd
                            color: clearMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: Theme.textMuted
                                font.pixelSize: Math.max(8, 14 + Theme.fontOffset)
                            }
                            MouseArea {
                                id: clearMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    searchInput.text = "";
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // Hairline divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.borderSubtle
                }

                // --- Results List ---
                ListView {
                    id: resultsList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(390, Math.max(84, contentHeight + 12))
                    implicitHeight: Layout.preferredHeight
                    topMargin: 6
                    bottomMargin: 6
                    leftMargin: 8
                    rightMargin: 8
                    clip: true
                    spacing: 2
                    model: launcher.rows

                    delegate: Item {
                        required property var modelData
                        required property int index

                        width: resultsList.width - 16
                        height: modelData.isHeader ? 26 : (modelData.kind === "calc" ? 64 : 38)

                        // Section header
                        Text {
                            visible: Boolean(modelData.isHeader)
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 4
                            text: modelData.title || ""
                            color: "#72847e"
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.2
                        }

                        // Inline Calculator card (Raycast signature!)
                        Rectangle {
                            visible: !modelData.isHeader && modelData.kind === "calc"
                            anchors.fill: parent
                            radius: Theme.radiusMd
                            color: index === launcher.selectedIndex ? "#263631" : Theme.surface
                            border.color: index === launcher.selectedIndex ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 12

                                Text {
                                    text: modelData.title || ""
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 16 + Theme.fontOffset)
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignLeft
                                }

                                Text {
                                    text: "="
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 18 + Theme.fontOffset)
                                }

                                Text {
                                    text: modelData.result || ""
                                    color: Theme.accent
                                    font.family: Theme.fontMono
                                    font.pixelSize: 22
                                    font.weight: Font.Bold
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcher.selectedIndex = index
                                onClicked: {
                                    launcher.selectedIndex = index;
                                    launcher.executeCurrent();
                                }
                            }
                        }

                        // Standard compact Raycast row (App / Command / Web)
                        Rectangle {
                            visible: !modelData.isHeader && modelData.kind !== "calc"
                            anchors.fill: parent
                            radius: Theme.radiusSm
                            color: index === launcher.selectedIndex
                                   ? "#24322e"
                                   : (rowMa.containsMouse ? Theme.surfaceHover : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                // Icon or clean subtle monogram
                                Item {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22

                                    Image {
                                        id: rowIcon
                                        anchors.fill: parent
                                        visible: modelData.kind === "app" && modelData.icon.length > 0 && status === Image.Ready
                                        sourceSize.width: 44
                                        sourceSize.height: 44
                                        asynchronous: true
                                        smooth: true
                                        fillMode: Image.PreserveAspectFit
                                        source: (modelData.kind === "app" && modelData.icon) ? Quickshell.iconPath(modelData.icon, true) : ""
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusSm
                                        visible: !rowIcon.visible
                                        color: modelData.kind === "cmd" ? "#1e2c28" : (modelData.kind === "web" ? "#26221c" : "#202a27")

                                        Icon {
                                            anchors.centerIn: parent
                                            visible: modelData.kind === "cmd" || modelData.kind === "web"
                                            name: modelData.glyph || "search"
                                            size: 13
                                            color: modelData.kind === "web" ? Theme.gold : Theme.accent
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: modelData.kind === "app"
                                            text: modelData.glyph || "•"
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                // Single-line Title + quiet inline subtitle
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: modelData.title || ""
                                        color: Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                                        font.weight: index === launcher.selectedIndex ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 290
                                    }

                                    Text {
                                        visible: (modelData.subtitle || "").length > 0
                                        text: modelData.subtitle || ""
                                        color: "#6e807a"
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Item {
                                        visible: (modelData.subtitle || "").length === 0
                                        Layout.fillWidth: true
                                    }
                                }

                                // Quiet right-aligned type tag (fixed min width for crisp column alignment)
                                Text {
                                    text: modelData.tag || ""
                                    color: index === launcher.selectedIndex ? Theme.textMuted : "#586862"
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    Layout.minimumWidth: 66
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcher.selectedIndex = index
                                onClicked: {
                                    launcher.selectedIndex = index;
                                    launcher.executeCurrent();
                                }
                            }
                        }
                    }
                }

                // Hairline divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.borderSubtle
                }

                // --- Raycast Action Bar Footer ---
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 10

                        RowLayout {
                            spacing: 6
                            Rectangle { width: 7; height: 7; radius: 4; color: Theme.gold }
                            Text {
                                text: "UrsaOS"
                                color: "#72847e"
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.Medium
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Ctrl+K Actions hint
                        Item {
                            implicitWidth: actionsHintRow.implicitWidth
                            implicitHeight: Math.max(actionsHintRow.implicitHeight, 20)
                            visible: launcher.availableActionsFor(launcher.currentItem()).length > 0
                            RowLayout {
                                id: actionsHintRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: "Aktionen"
                                    color: "#72847e"
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                }
                                Rectangle {
                                    width: Math.max(46, actionsKeyText.implicitWidth + 10)
                                    height: 20
                                    radius: 5
                                    color: "#1c2522"
                                    border.color: "#293631"
                                    border.width: 1
                                    Text {
                                        id: actionsKeyText
                                        anchors.centerIn: parent
                                        text: "Strg+K"
                                        color: "#72847e"
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    }
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    launcher.actionIndex = 0;
                                    launcher.showActions = !launcher.showActions;
                                }
                            }
                        }

                        Rectangle { width: 1; height: 14; color: Theme.borderSubtle; visible: launcher.availableActionsFor(launcher.currentItem()).length > 0 }

                        // Primary dynamic action
                        RowLayout {
                            spacing: 6
                            Text {
                                readonly property var cur: launcher.currentItem()
                                text: cur ? cur.actionLabel : "Öffnen"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.Medium
                            }
                            Rectangle {
                                width: 22
                                height: 20
                                radius: 5
                                color: "#202b27"
                                border.color: Theme.border
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "↵"
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                }
                            }
                        }

                        Rectangle { width: 1; height: 14; color: Theme.borderSubtle }

                        RowLayout {
                            spacing: 6
                            Text {
                                text: "Schließen"
                                color: "#72847e"
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }
                            Rectangle {
                                width: 28
                                height: 20
                                radius: 5
                                color: "#1c2522"
                                border.color: "#293631"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Esc"
                                    color: "#72847e"
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Ctrl+K Raycast-style Action Menu overlay
        Rectangle {
            visible: launcher.showActions
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 46
            width: 248
            height: actCol.implicitHeight + 16
            radius: Theme.radiusMd
            color: Theme.bg
            border.color: Theme.border
            border.width: 1
            z: 50

            ColumnLayout {
                id: actCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 2

                Repeater {
                    model: launcher.availableActionsFor(launcher.currentItem())
                    Rectangle {
                        id: actRow
                        required property var modelData
                        required property int index
                        readonly property bool active: index === launcher.actionIndex
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: active ? Theme.surfaceActive : (actMa.containsMouse ? Theme.surfaceHover : "transparent")
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            Text {
                                text: actRow.modelData.label
                                color: actRow.active ? Theme.text : Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                Layout.fillWidth: true
                            }
                            Text {
                                visible: actRow.modelData.shortcut !== ""
                                text: actRow.modelData.shortcut
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }
                        MouseArea {
                            id: actMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: launcher.actionIndex = actRow.index
                            onClicked: launcher.runContextAction(actRow.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
