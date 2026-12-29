// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Pakete — strict §3.14 linear 2-column Pacman & AUR manager.
// Transparent user-initiated installs/removals in visible kitty terminal (§3.8).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "packages"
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

    property real reveal: 0
    property string activeSource: "official" // "updates" | "ursaos" | "official" | "aur" | "flatpak" | "installed"
    property string updateFilter: "all"      // "all" | "ursaos" | "official" | "aur" | "flatpak"
    property string query: ""
    property bool loading: false
    property bool updatesLoading: false
    property bool detailLoading: false
    property bool pendingAutoRoute: false
    property int installedTotal: 0
    property bool paruAvailable: false
    property bool flatpakAvailable: false
    property var items: []
    property var pendingUpdates: []
    property int updatesUrsaCount: 0
    property int updatesOfficialCount: 0
    property int updatesAurCount: 0
    property int updatesFlatpakCount: 0
    property int totalMatches: 0
    property var selectedPkg: null
    property var pkgInfo: null
    property bool showPkgbuild: false
    property string pkgbuildText: ""

    readonly property int updatesTotal: win.pendingUpdates.length

    function sourceTitle(src) {
        if (src === "updates") return "Updates";
        if (src === "ursaos") return "UrsaOS Apps";
        if (src === "aur") return "AUR (Paru)";
        if (src === "flatpak") return "Flatpak";
        if (src === "installed") return "Installierte Pakete";
        return "Offizielle Pakete";
    }

    function sourceSub(src) {
        if (src === "updates") return "Ausstehende Aktualisierungen nach Quelle";
        if (src === "ursaos") return "Eigene Pakete aus dem signierten [ursaos]-Repository (z. B. BearWave, Files & Tools)";
        if (src === "aur") return "Benutzergepflegt (nicht offiziell unterstützt) · niemals als root";
        if (src === "flatpak") return "Flatpak / Flathub Anwendungen (Sandbox)";
        if (src === "installed") return "Lokal installierte Pakete durchsuchen oder entfernen";
        return "Arch Linux & UrsaOS Repositories (Pacman)";
    }

    function findUpdate(name) {
        for (var i = 0; i < win.pendingUpdates.length; i++) {
            if (win.pendingUpdates[i].name === name) return win.pendingUpdates[i];
        }
        return null;
    }

    function applyUpdateFilter() {
        var q = win.query.trim().toLowerCase();
        var out = [];
        for (var i = 0; i < win.pendingUpdates.length; i++) {
            var u = win.pendingUpdates[i];
            if (win.updateFilter !== "all" && u.source !== win.updateFilter) continue;
            if (q.length > 0 && u.name.toLowerCase().indexOf(q) === -1 && String(u.desc || "").toLowerCase().indexOf(q) === -1) continue;
            out.push(u);
        }
        win.items = out;
        win.totalMatches = out.length;
        win.loading = win.updatesLoading;
    }

    function runUpdatesCheck() {
        updatesProc.running = false;
        win.updatesLoading = true;
        if (win.activeSource === "updates") win.loading = true;
        updatesProc.running = true;
    }

    function runSearch() {
        if (win.activeSource === "updates") {
            win.applyUpdateFilter();
            return;
        }
        searchProc.running = false;
        win.loading = true;
        searchProc.running = true;
    }

    function loadDetails(pkg) {
        if (!pkg) return;
        win.selectedPkg = pkg;
        win.showPkgbuild = false;
        win.pkgbuildText = "";
        if (win.activeSource === "updates") {
            win.detailLoading = false;
            win.pkgInfo = {
                name: pkg.name,
                repo: pkg.repo,
                version: pkg.oldVer + " → " + pkg.newVer,
                desc: pkg.source === "flatpak"
                      ? (pkg.desc || "Flatpak-Update — kann einzeln oder zusammen aktualisiert werden.")
                      : (pkg.source === "aur"
                         ? "AUR-Update — wird separat über paru -Sua aktualisiert."
                         : "System-/UrsaOS-Update — wird sicher zusammen über pacman -Syu aktualisiert (kein Partial Upgrade)."),
                size: "",
                license: pkg.source === "flatpak" ? "Flatpak" : (pkg.source === "aur" ? "AUR" : "Pacman")
            };
            return;
        }
        win.detailLoading = true;
        detailProc.running = false;
        detailProc.running = true;
    }

    function loadPkgbuild() {
        if (!win.selectedPkg || win.activeSource !== "aur") return;
        win.showPkgbuild = true;
        win.pkgbuildText = "Lade PKGBUILD …";
        pbProc.running = false;
        pbProc.running = true;
    }

    function runTerminalAction(cmd, title) {
        win.shellRoot.activePopup = "";
        Quickshell.execDetached([
            "kitty", "-T", title || "UrsaOS Pakete", "-e", "sh", "-c",
            cmd + "; echo; printf 'Fertig. Enter zum Schliessen... '; read _"
        ]);
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            var reqSrc = win.shellRoot.packagesSource || "official";
            win.pendingAutoRoute = (reqSrc === "official");
            win.activeSource = reqSrc;
            win.updateFilter = "all";
            win.selectedPkg = null;
            win.pkgInfo = null;
            win.showPkgbuild = false;
            openAnim.restart();
            metaProc.running = true;
            win.runUpdatesCheck();
            win.runSearch();
            searchInput.forceActiveFocus();
        }
    }

    Timer {
        id: searchDebounce
        interval: 180
        repeat: false
        onTriggered: win.runSearch()
    }

    NumberAnimation {
        id: openAnim
        target: win
        property: "reveal"
        from: 0
        to: 1
        duration: 150
        easing.type: Easing.OutCubic
    }

    Process {
        id: metaProc
        command: [
            "sh", "-c",
            "echo INST=$(pacman -Qq 2>/dev/null | wc -l);" +
            "command -v paru >/dev/null 2>&1 && echo PARU=1 || echo PARU=0;" +
            "command -v flatpak >/dev/null 2>&1 && echo FP=1 || echo FP=0"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                if (s.indexOf("INST=") === 0) win.installedTotal = parseInt(s.substring(5), 10) || 0;
                else if (s === "PARU=1") win.paruAvailable = true;
                else if (s === "PARU=0") win.paruAvailable = false;
                else if (s === "FP=1") win.flatpakAvailable = true;
                else if (s === "FP=0") win.flatpakAvailable = false;
            }
        }
    }

    Process {
        id: updatesProc
        command: [
            "python3", "-c",
            "import json, os, shutil, subprocess\n" +
            "env = dict(os.environ, LC_ALL='C')\n" +
            "def run(cmd, t=12):\n" +
            "    try:\n" +
            "        r = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=t)\n" +
            "        return [l.strip() for l in r.stdout.splitlines() if l.strip()]\n" +
            "    except Exception:\n" +
            "        return []\n" +
            "out = []\n" +
            "c_ursa = c_off = c_aur = c_fp = 0\n" +
            "sys_lines = run(['checkupdates']) if shutil.which('checkupdates') else run(['pacman', '-Qu'])\n" +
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
            "    for ln in run(['paru', '-Qua']):\n" +
            "        parts = ln.split()\n" +
            "        if len(parts) >= 4 and parts[2] == '->':\n" +
            "            c_aur += 1\n" +
            "            out.append({'name': parts[0], 'ver': parts[1] + ' → ' + parts[3], 'oldVer': parts[1], 'newVer': parts[3], 'repo': 'aur', 'source': 'aur', 'desc': '', 'installed': True, 'isUpdate': True})\n" +
            "if shutil.which('flatpak'):\n" +
            "    for ln in run(['flatpak', 'remote-ls', '--updates', '--columns=application,version,name']):\n" +
            "        cols = ln.split('\\t')\n" +
            "        if not cols or not cols[0]: continue\n" +
            "        aid = cols[0].strip()\n" +
            "        new_v = cols[1].strip() if len(cols) > 1 and cols[1].strip() else 'Update'\n" +
            "        label = cols[2].strip() if len(cols) > 2 else ''\n" +
            "        c_fp += 1\n" +
            "        out.append({'name': aid, 'ver': new_v, 'oldVer': 'installiert', 'newVer': new_v, 'repo': 'flatpak', 'source': 'flatpak', 'desc': label, 'installed': True, 'isUpdate': True})\n" +
            "print(json.dumps({'items': out, 'ursaos': c_ursa, 'official': c_off, 'aur': c_aur, 'flatpak': c_fp}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    win.pendingUpdates = d.items || [];
                    win.updatesUrsaCount = Number(d.ursaos || 0);
                    win.updatesOfficialCount = Number(d.official || 0);
                    win.updatesAurCount = Number(d.aur || 0);
                    win.updatesFlatpakCount = Number(d.flatpak || 0);
                    win.shellRoot.updatesCount = win.pendingUpdates.length;
                    if (win.pendingAutoRoute && win.pendingUpdates.length > 0 && win.query.trim().length === 0) {
                        win.activeSource = "updates";
                    }
                    win.pendingAutoRoute = false;
                    if (win.activeSource === "updates") win.applyUpdateFilter();
                } catch (e) {}
            }
        }
        onExited: {
            win.updatesLoading = false;
            win.pendingAutoRoute = false;
            if (win.activeSource === "updates") {
                win.loading = false;
                win.applyUpdateFilter();
            }
        }
    }

    Process {
        id: searchProc
        command: [
            "python3", "-c",
            "import json, os, shutil, subprocess, sys\n" +
            "src, q = sys.argv[1], sys.argv[2].strip().lower()\n" +
            "env = {**os.environ, 'LC_ALL': 'C'}\n" +
            "inst = set()\n" +
            "try:\n" +
            "    r_i = subprocess.run(['pacman', '-Qq'], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=6)\n" +
            "    inst = set(r_i.stdout.splitlines())\n" +
            "except Exception: pass\n" +
            "rows = []\n" +
            "if src == 'flatpak':\n" +
            "    if not shutil.which('flatpak'):\n" +
            "        print(json.dumps({'total': 0, 'items': []})); sys.exit(0)\n" +
            "    fp_inst = set()\n" +
            "    try:\n" +
            "        ri = subprocess.run(['flatpak', 'list', '--app', '--columns=application'], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=6)\n" +
            "        fp_inst = set(x.strip() for x in ri.stdout.splitlines() if x.strip())\n" +
            "    except Exception: pass\n" +
            "    try:\n" +
            "        if not q:\n" +
            "            rf = subprocess.run(['flatpak', 'list', '--app', '--columns=application,version,name'], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=6)\n" +
            "            for ln in rf.stdout.splitlines():\n" +
            "                cols = ln.split('\\t')\n" +
            "                if cols and cols[0].strip():\n" +
            "                    aid = cols[0].strip()\n" +
            "                    ver = cols[1].strip() if len(cols) > 1 else ''\n" +
            "                    desc = cols[2].strip() if len(cols) > 2 else aid\n" +
            "                    rows.append({'name': aid, 'ver': ver, 'repo': 'flatpak', 'desc': desc, 'installed': True})\n" +
            "        else:\n" +
            "            rf = subprocess.run(['flatpak', 'search', '--columns=application,version,name,description', q], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=12)\n" +
            "            for ln in rf.stdout.splitlines():\n" +
            "                cols = ln.split('\\t')\n" +
            "                if cols and cols[0].strip() and '.' in cols[0]:\n" +
            "                    aid = cols[0].strip()\n" +
            "                    ver = cols[1].strip() if len(cols) > 1 else ''\n" +
            "                    nm = cols[2].strip() if len(cols) > 2 else ''\n" +
            "                    ds = cols[3].strip() if len(cols) > 3 else ''\n" +
            "                    rows.append({'name': aid, 'ver': ver, 'repo': 'flathub', 'desc': (nm + ' — ' + ds).strip(' —'), 'installed': aid in fp_inst})\n" +
            "    except Exception: pass\n" +
            "    print(json.dumps({'total': len(rows), 'items': rows[:80]})); sys.exit(0)\n" +
            "if src == 'installed':\n" +
            "    cmd = ['pacman', '-Q']\n" +
            "elif src == 'ursaos':\n" +
            "    cmd = ['pacman', '-Sl', 'ursaos']\n" +
            "elif src == 'aur':\n" +
            "    if not shutil.which('paru'):\n" +
            "        print(json.dumps({'total': 0, 'items': [], 'error': 'paru missing'})); sys.exit(0)\n" +
            "    cmd = ['paru', '-Slqa'] if not q else ['paru', '-Ss', '--aur', q]\n" +
            "else:\n" +
            "    cmd = ['pacman', '-Sl']\n" +
            "try:\n" +
            "    r = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=10)\n" +
            "    lines = r.stdout.splitlines()\n" +
            "    if src == 'installed':\n" +
            "        for ln in lines:\n" +
            "            parts = ln.split()\n" +
            "            if len(parts) >= 2 and (not q or q in parts[0].lower()):\n" +
            "                rows.append({'name': parts[0], 'ver': parts[1], 'repo': 'lokal', 'installed': True})\n" +
            "    elif src == 'aur':\n" +
            "        if not q:\n" +
            "            for ln in lines:\n" +
            "                n = ln.strip()\n" +
            "                if n: rows.append({'name': n, 'ver': '', 'repo': 'aur', 'installed': n in inst})\n" +
            "        else:\n" +
            "            for ln in lines:\n" +
            "                if ln.startswith('aur/'):\n" +
            "                    parts = ln.split()\n" +
            "                    name = parts[0].split('/', 1)[1]\n" +
            "                    ver = parts[1] if len(parts) > 1 else ''\n" +
            "                    rows.append({'name': name, 'ver': ver, 'repo': 'aur', 'installed': name in inst})\n" +
            "    else:\n" +
            "        for ln in lines:\n" +
            "            parts = ln.split()\n" +
            "            if len(parts) >= 3:\n" +
            "                repo, name, ver = parts[0], parts[1], parts[2]\n" +
            "                if not q or q in name.lower():\n" +
            "                    rows.append({'name': name, 'ver': ver, 'repo': repo, 'installed': name in inst})\n" +
            "except Exception: pass\n" +
            "total = len(rows)\n" +
            "print(json.dumps({'total': total, 'items': rows[:80]}))\n",
            win.activeSource,
            win.query
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(this.text || "{}");
                    win.totalMatches = d.total || 0;
                    win.items = d.items || [];
                    if (win.items.length > 0 && (!win.selectedPkg || !win.items.some(function(x) { return x.name === win.selectedPkg.name; }))) {
                        win.loadDetails(win.items[0]);
                    } else if (win.items.length === 0) {
                        win.selectedPkg = null;
                        win.pkgInfo = null;
                    }
                } catch (e) {}
                win.loading = false;
            }
        }
    }

    Process {
        id: detailProc
        command: [
            "python3", "-c",
            "import json, os, subprocess, sys\n" +
            "src, name = sys.argv[1], sys.argv[2]\n" +
            "env = {**os.environ, 'LC_ALL': 'de_DE.UTF-8'}\n" +
            "if src == 'flatpak':\n" +
            "    print(json.dumps({'name': name, 'repo': 'flatpak', 'version': '', 'desc': '', 'size': '', 'license': 'Flatpak', 'url': ''})); sys.exit(0)\n" +
            "cmd = ['pacman', '-Qi', name] if src == 'installed' else (['paru', '-Si', name] if src == 'aur' else ['pacman', '-Sii', name])\n" +
            "info = {'name': name, 'repo': src, 'version': '', 'desc': '', 'size': '', 'license': '', 'url': ''}\n" +
            "try:\n" +
            "    r = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=8)\n" +
            "    for ln in r.stdout.splitlines():\n" +
            "        if ':' not in ln or ln.startswith(' '): continue\n" +
            "        k, v = ln.split(':', 1)\n" +
            "        k, v = k.strip().lower(), v.strip()\n" +
            "        if k in ('repository', 'repositorium'): info['repo'] = v\n" +
            "        elif k in ('version',): info['version'] = v\n" +
            "        elif k in ('description', 'beschreibung'): info['desc'] = v\n" +
            "        elif k in ('download size', 'größe des downloads', 'installed size', 'installationsgröße'):\n" +
            "            if not info['size']: info['size'] = v\n" +
            "        elif k in ('licenses', 'lizenzen'): info['license'] = v\n" +
            "        elif k in ('url',): info['url'] = v\n" +
            "except Exception: pass\n" +
            "print(json.dumps(info))\n",
            win.activeSource,
            win.selectedPkg ? win.selectedPkg.name : ""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try { win.pkgInfo = JSON.parse(this.text || "{}"); } catch (e) {}
                win.detailLoading = false;
            }
        }
    }

    Process {
        id: pbProc
        command: ["paru", "-Gp", win.selectedPkg ? win.selectedPkg.name : ""]
        stdout: StdioCollector {
            onStreamFinished: {
                win.pkgbuildText = (this.text || "Kein PKGBUILD gefunden.").slice(0, 6000);
            }
        }
    }

    // Subtle dim backdrop
    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: win.reveal
        MouseArea { anchors.fill: parent; onClicked: win.shellRoot.activePopup = "" }
    }

    // Outer §3.14 rounded 2-column window (zero hard shadows)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(920, parent.width - 48)
        height: Math.min(580, parent.height - 64)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }
        Keys.onEscapePressed: win.shellRoot.activePopup = ""

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar (§3.14)
            Rectangle {
                Layout.preferredWidth: 214
                Layout.fillHeight: true
                radius: Theme.radiusLg
                color: Theme.bg

                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: 18
                    color: parent.color
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 8
                        spacing: 8
                        Icon { name: "search"; size: 15; color: Theme.accent }
                        Text { text: "Pakete"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                    }

                    Text {
                        text: "QUELLEN"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                        Layout.leftMargin: 10
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "updates", label: "Updates", icon: "refresh" },
                                { id: "ursaos", label: "UrsaOS Apps", icon: "command" },
                                { id: "official", label: "Offiziell (Pacman)", icon: "shield" },
                                { id: "aur", label: "AUR (Paru)", icon: "globe" },
                                { id: "flatpak", label: "Flatpak", icon: "grid" },
                                { id: "installed", label: "Installiert", icon: "check" }
                            ]

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: win.activeSource === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: Theme.radiusSm
                                color: selected ? Theme.surfaceActive : (navMa.containsMouse ? Theme.surface : "transparent")
                                border.color: selected ? Theme.border : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 9
                                    Icon { name: navItem.modelData.icon; size: 13; color: navItem.selected ? Theme.accent : (navItem.modelData.id === "updates" && win.updatesTotal > 0 ? Theme.gold : Theme.textMuted) }
                                    Text { text: navItem.modelData.label; color: navItem.selected ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: navItem.selected ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                    Rectangle {
                                        visible: navItem.modelData.id === "updates" && win.updatesTotal > 0
                                        Layout.preferredHeight: 16
                                        Layout.preferredWidth: Math.max(18, updBadge.implicitWidth + 8)
                                        radius: Theme.radiusSm
                                        color: Theme.goldSoft
                                        border.color: Theme.gold
                                        border.width: 1
                                        Text {
                                            id: updBadge
                                            anchors.centerIn: parent
                                            text: String(win.updatesTotal)
                                            color: Theme.gold
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                MouseArea {
                                    id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.pendingAutoRoute = false;
                                        win.activeSource = navItem.modelData.id;
                                        win.selectedPkg = null;
                                        win.pkgInfo = null;
                                        win.showPkgbuild = false;
                                        win.runSearch();
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: stCol.implicitHeight + 18
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            id: stCol
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 5
                            RowLayout { Layout.fillWidth: true; Text { text: "Installiert"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true } Text { text: String(win.installedTotal); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold } }
                            RowLayout { Layout.fillWidth: true; Text { text: "Paru / AUR"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true } Text { text: win.paruAvailable ? "Aktiv" : "Fehlt"; color: win.paruAvailable ? Theme.accent : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold } }
                            RowLayout { Layout.fillWidth: true; Text { text: "Flatpak"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true } Text { text: win.flatpakAvailable ? "Aktiv" : "Fehlt"; color: win.flatpakAvailable ? Theme.accent : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold } }
                        }
                    }
                }
            }

            // 1px vertical divider (§3.14)
            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Panel (§3.14)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Top Header Bar (54px, strictly flush right ×)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 14
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: false
                            spacing: 1
                            Text { text: win.sourceTitle(win.activeSource); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 15 + Theme.fontOffset); font.weight: Font.DemiBold }
                            Text { text: win.loading ? "Suche …" : (win.totalMatches + " Treffer"); color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                        }

                        Item { Layout.fillWidth: true }

                        // Search box
                        Rectangle {
                            Layout.preferredWidth: 220
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSm
                            color: Theme.surface
                            border.color: searchInput.activeFocus ? Theme.accent : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                spacing: 6
                                Icon { name: "search"; size: 12; color: Theme.textDim }
                                TextInput {
                                    id: searchInput
                                    Layout.fillWidth: true
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    clip: true
                                    onTextChanged: {
                                        win.query = text;
                                        searchDebounce.restart();
                                    }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Paket suchen …"
                                        color: Theme.textDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                        visible: searchInput.text.length === 0
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: Theme.radiusSm
                            color: refMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border; border.width: 1
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 12; color: Theme.textMuted }
                            MouseArea {
                                id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (win.activeSource === "updates") win.runUpdatesCheck();
                                    else win.runSearch();
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                        }
                    }
                }

                // 1px horizontal divider (§3.14)
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Updates filter & safe action bar
                RowLayout {
                    visible: win.activeSource === "updates"
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 10
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "all", label: "Alle", count: win.updatesTotal },
                            { id: "ursaos", label: "UrsaOS", count: win.updatesUrsaCount },
                            { id: "official", label: "Arch", count: win.updatesOfficialCount },
                            { id: "aur", label: "AUR", count: win.updatesAurCount },
                            { id: "flatpak", label: "Flatpak", count: win.updatesFlatpakCount }
                        ]

                        Rectangle {
                            id: ufPill
                            required property var modelData
                            readonly property bool active: win.updateFilter === modelData.id
                            visible: modelData.id === "all" || modelData.count > 0 || active
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: ufLbl.implicitWidth + 16
                            radius: Theme.radiusMd
                            color: active ? Theme.accentSoft : Theme.surface
                            border.color: active ? Theme.accent : Theme.borderSubtle
                            border.width: 1
                            Text {
                                id: ufLbl
                                anchors.centerIn: parent
                                text: ufPill.modelData.label + " " + ufPill.modelData.count
                                color: ufPill.active ? Theme.accent : Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                font.weight: ufPill.active ? Font.Bold : Font.Normal
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.updateFilter = ufPill.modelData.id;
                                    win.selectedPkg = null;
                                    win.pkgInfo = null;
                                    win.applyUpdateFilter();
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: (win.updatesUrsaCount + win.updatesOfficialCount) > 0
                        Layout.preferredHeight: 26; Layout.preferredWidth: sysUpdLbl.implicitWidth + 18; radius: Theme.radiusSm
                        color: Theme.accent
                        Text { id: sysUpdLbl; anchors.centerIn: parent; text: "System aktualisieren"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: win.runTerminalAction("if command -v ursaos-update >/dev/null 2>&1; then ursaos-update; else sudo pacman -Syu; fi", "UrsaOS System-Update")
                        }
                    }

                    Rectangle {
                        visible: win.updatesAurCount > 0
                        Layout.preferredHeight: 26; Layout.preferredWidth: aurUpdLbl.implicitWidth + 16; radius: Theme.radiusSm
                        color: Theme.surface; border.color: Theme.gold; border.width: 1
                        Text { id: aurUpdLbl; anchors.centerIn: parent; text: "AUR (" + win.updatesAurCount + ")"; color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: win.runTerminalAction("paru -Sua", "AUR Updates")
                        }
                    }

                    Rectangle {
                        visible: win.updatesFlatpakCount > 0
                        Layout.preferredHeight: 26; Layout.preferredWidth: fpUpdLbl.implicitWidth + 16; radius: Theme.radiusSm
                        color: Theme.surface; border.color: Theme.border; border.width: 1
                        Text { id: fpUpdLbl; anchors.centerIn: parent; text: "Flatpaks (" + win.updatesFlatpakCount + ")"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: win.runTerminalAction("flatpak update", "Flatpak Updates")
                        }
                    }
                }

                // Subtle AUR hint strip
                Rectangle {
                    visible: win.activeSource === "aur"
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 10
                    implicitHeight: 28; radius: Theme.radiusSm
                    color: "#1cc9a66b"; border.color: Theme.gold; border.width: 1
                    Text {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: "AUR-Pakete sind benutzergepflegt (nicht offiziell unterstützt). Vor der Installation PKGBUILD prüfen."
                        color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight
                    }
                }

                // Package List
                ListView {
                    id: pkgList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 16
                    Layout.bottomMargin: 10
                    spacing: 4
                    clip: true
                    model: win.items

                    delegate: Rectangle {
                        id: pRow
                        required property var modelData
                        readonly property var pendingUpd: modelData.isUpdate ? modelData : win.findUpdate(modelData.name)
                        readonly property bool hasUpdate: pendingUpd !== null
                        readonly property bool selected: win.selectedPkg !== null && win.selectedPkg.name === modelData.name
                        width: pkgList.width
                        height: 36
                        radius: Theme.radiusSm
                        color: selected ? Theme.surfaceActive : (rMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: selected ? Theme.accent : (hasUpdate && !modelData.isUpdate ? Theme.gold : Theme.borderSubtle)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12; anchors.rightMargin: 12
                            spacing: 10

                            Text {
                                text: pRow.modelData.name
                                color: pRow.selected ? Theme.text : Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: pRow.selected ? Font.DemiBold : Font.Normal
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Text {
                                text: pRow.hasUpdate && !pRow.modelData.isUpdate ? pRow.pendingUpd.ver : pRow.modelData.ver
                                color: pRow.hasUpdate ? Theme.gold : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }

                            Rectangle {
                                visible: pRow.modelData.installed && !pRow.hasUpdate
                                Layout.preferredHeight: 18; Layout.preferredWidth: iLbl.implicitWidth + 10; radius: 9
                                color: Theme.accentSoft; border.color: Theme.accent; border.width: 1
                                Text { id: iLbl; anchors.centerIn: parent; text: "Installiert"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.weight: Font.DemiBold }
                            }

                            Rectangle {
                                visible: pRow.hasUpdate
                                Layout.preferredHeight: 18; Layout.preferredWidth: uLbl.implicitWidth + 10; radius: 9
                                color: pRow.pendingUpd.source === "ursaos" && pRow.modelData.isUpdate ? Theme.accentSoft : Theme.goldSoft
                                border.color: pRow.pendingUpd.source === "ursaos" && pRow.modelData.isUpdate ? Theme.accent : Theme.gold
                                border.width: 1
                                Text {
                                    id: uLbl
                                    anchors.centerIn: parent
                                    text: (pRow.pendingUpd.source === "ursaos" && pRow.modelData.isUpdate) ? "UrsaOS" : "Update"
                                    color: (pRow.pendingUpd.source === "ursaos" && pRow.modelData.isUpdate) ? Theme.accent : Theme.gold
                                    font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.weight: Font.DemiBold
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 18; Layout.preferredWidth: repLbl.implicitWidth + 10; radius: 9
                                color: Theme.bg; border.color: Theme.borderSubtle; border.width: 1
                                Text { id: repLbl; anchors.centerIn: parent; text: pRow.modelData.repo; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                            }
                        }

                        MouseArea {
                            id: rMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: win.loadDetails(pRow.modelData)
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: pkgList.count === 0
                        text: win.loading
                              ? (win.activeSource === "updates" ? "Prüfe auf Updates …" : "Lade Paketliste …")
                              : (win.activeSource === "updates" ? "Alles aktuell — keine ausstehenden Updates." : "Keine passenden Pakete gefunden.")
                        color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                    }
                }

                // Bottom Package Detail Card
                Rectangle {
                    visible: win.selectedPkg !== null
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.bottomMargin: 16
                    implicitHeight: win.showPkgbuild ? 200 : 122
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Text {
                                    text: win.selectedPkg ? (win.selectedPkg.name + (win.pkgInfo && win.pkgInfo.version ? ("  " + win.pkgInfo.version) : "")) : ""
                                    color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold
                                    elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Text {
                                    text: win.activeSource === "flatpak" && win.selectedPkg && win.selectedPkg.desc
                                          ? win.selectedPkg.desc
                                          : (win.detailLoading
                                             ? "Lade Paketinformationen …"
                                             : (win.pkgInfo ? (win.pkgInfo.desc || "Keine Beschreibung verfügbar.") : ""))
                                    color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    elide: Text.ElideRight; Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                visible: win.activeSource === "aur"
                                Layout.preferredHeight: 28; Layout.preferredWidth: 84; radius: Theme.radiusSm
                                color: win.showPkgbuild ? Theme.accentSoft : Theme.bg
                                border.color: win.showPkgbuild ? Theme.accent : Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "PKGBUILD"; color: win.showPkgbuild ? Theme.accent : Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (win.showPkgbuild) win.showPkgbuild = false;
                                        else win.loadPkgbuild();
                                    }
                                }
                            }

                            Rectangle {
                                id: actBtn
                                readonly property var updObj: win.selectedPkg ? (win.selectedPkg.isUpdate ? win.selectedPkg : win.findUpdate(win.selectedPkg.name)) : null
                                readonly property bool isUpd: updObj !== null
                                readonly property bool isInst: win.selectedPkg !== null && win.selectedPkg.installed
                                Layout.preferredHeight: 28; Layout.preferredWidth: isUpd ? 136 : 102; radius: Theme.radiusSm
                                color: actBtn.isUpd ? Theme.accent : (actBtn.isInst ? "#24cf6a62" : Theme.accent)
                                border.color: (!actBtn.isUpd && actBtn.isInst) ? Theme.danger : "transparent"; border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: actBtn.isUpd
                                          ? (actBtn.updObj.source === "flatpak" ? "App aktualisieren" : (actBtn.updObj.source === "aur" ? "AUR aktualisieren" : "System aktualisieren"))
                                          : (actBtn.isInst ? "Entfernen" : "Installieren")
                                    color: (!actBtn.isUpd && actBtn.isInst) ? Theme.danger : Theme.accentText
                                    font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!win.selectedPkg) return;
                                        var name = win.selectedPkg.name;
                                        if (actBtn.isUpd) {
                                            if (actBtn.updObj.source === "flatpak") win.runTerminalAction("flatpak update " + name, name + " aktualisieren");
                                            else if (actBtn.updObj.source === "aur") win.runTerminalAction("paru -Sua", "AUR Updates");
                                            else win.runTerminalAction("if command -v ursaos-update >/dev/null 2>&1; then ursaos-update; else sudo pacman -Syu; fi", "UrsaOS System-Update");
                                        } else if (win.activeSource === "flatpak") {
                                            if (win.selectedPkg.installed) win.runTerminalAction("flatpak uninstall " + name, name + " entfernen");
                                            else win.runTerminalAction("flatpak install " + name, name + " (Flatpak) installieren");
                                        } else if (win.selectedPkg.installed) {
                                            win.runTerminalAction("sudo pacman -Rns " + name, name + " entfernen");
                                        } else if (win.activeSource === "aur") {
                                            win.runTerminalAction("paru -S --needed " + name, name + " (AUR) installieren");
                                        } else {
                                            win.runTerminalAction("sudo pacman -S --needed " + name, name + " installieren");
                                        }
                                    }
                                }
                            }
                        }

                        // Metadata strip
                        RowLayout {
                            visible: !win.showPkgbuild && win.pkgInfo !== null
                            Layout.fillWidth: true
                            spacing: 16
                            Text { text: "Repo: " + (win.pkgInfo ? win.pkgInfo.repo : "—"); color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                            Text { text: "Größe: " + (win.pkgInfo && win.pkgInfo.size ? win.pkgInfo.size : "—"); color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                            Text { text: "Lizenz: " + (win.pkgInfo && win.pkgInfo.license ? win.pkgInfo.license : "—"); color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true; elide: Text.ElideRight }
                        }

                        // PKGBUILD preview
                        Rectangle {
                            visible: win.showPkgbuild
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.radiusSm
                            color: Theme.bg
                            border.color: Theme.borderSubtle; border.width: 1
                            clip: true
                            Flickable {
                                anchors.fill: parent; anchors.margins: 8
                                contentWidth: width; contentHeight: pbLbl.implicitHeight
                                clip: true
                                Text { id: pbLbl; width: parent.width; text: win.pkgbuildText; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); wrapMode: Text.Wrap }
                            }
                        }
                    }
                }
            }
        }
    }
}
