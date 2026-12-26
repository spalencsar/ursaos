// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Dateien — native Taiga / Bear 2-column file manager (strict §3.14 UX/UI)
// with dual-pane split tiling and Netzwerk (SMB/SFTP/NFS/GVfs) support.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: app

    FloatingWindow {
        id: win
        title: "Dateien"
        implicitWidth: 1040
        implicitHeight: 620
        minimumSize: Qt.size(520, 400)
        readonly property bool isNarrow: width < 820
        readonly property bool isVeryNarrow: width < 660
        color: Theme.bgGlass
        visible: true

        readonly property string homeDir: Quickshell.env("HOME") || "/home"
        readonly property string trashDir: homeDir + "/.local/share/Trash/files"
        readonly property string initialDir: (Quickshell.env("URSAOS_FILES_DIR") || "").length > 0
                                             ? Quickshell.env("URSAOS_FILES_DIR")
                                             : homeDir

        property bool splitView: false
        property int activePane: 0 // 0 = left, 1 = right
        property bool showHidden: false
        property string viewMode: "list" // "list" | "grid"
        property string searchQuery: ""
        property string diskUsage: "—"
        property string statusMsg: ""
        property bool statusIsError: false

        // Pane 0 state
        property string p0Path: win.initialDir
        property var p0Back: []
        property var p0Fwd: []
        property var p0Entries: []
        property var p0Selected: null
        property bool p0Loading: false

        // Pane 1 state
        property string p1Path: win.homeDir
        property var p1Back: []
        property var p1Fwd: []
        property var p1Entries: []
        property var p1Selected: null
        property bool p1Loading: false

        // Network state
        property var netMounts: []
        property bool netLoading: false
        property bool netConnecting: false
        property string pendingNetUri: ""

        property bool showMkdir: false
        property bool showRename: false
        property bool confirmTrash: false
        property string pendingOp: ""
        property string pendingArg1: ""
        property string pendingArg2: ""

        readonly property string currentPath: activePane === 0 ? p0Path : p1Path
        readonly property string otherPath: activePane === 0 ? p1Path : p0Path
        readonly property var selectedItem: activePane === 0 ? p0Selected : p1Selected
        readonly property bool canGoBack: (activePane === 0 ? p0Back : p1Back).length > 0
        readonly property bool canGoFwd: (activePane === 0 ? p0Fwd : p1Fwd).length > 0
        readonly property bool isNetworkActive: currentPath === "network://"

        readonly property var places: [
            { id: "home", label: "Home", icon: "home", path: win.homeDir },
            { id: "desktop", label: "Schreibtisch", icon: "monitor", path: win.homeDir + "/Desktop" },
            { id: "docs", label: "Dokumente", icon: "file-text", path: win.homeDir + "/Dokumente" },
            { id: "downloads", label: "Downloads", icon: "download", path: win.homeDir + "/Downloads" },
            { id: "music", label: "Musik", icon: "music", path: win.homeDir + "/Musik" },
            { id: "pics", label: "Bilder", icon: "image", path: win.homeDir + "/Bilder" },
            { id: "videos", label: "Videos", icon: "video", path: win.homeDir + "/Videos" }
        ]

        readonly property var systemPlaces: [
            { id: "network", label: "Netzwerk", icon: "globe", path: "network://" },
            { id: "trash", label: "Papierkorb", icon: "trash", path: win.trashDir },
            { id: "root", label: "System (/)", icon: "drive", path: "/" }
        ]

        function setFeedback(msg, isErr) {
            win.statusMsg = msg;
            win.statusIsError = !!isErr;
            feedbackTimer.restart();
        }

        function setPanePath(idx, path) {
            if (idx === 0) win.p0Path = path;
            else win.p1Path = path;
        }

        function setPaneSelected(idx, item) {
            if (idx === 0) win.p0Selected = item;
            else win.p1Selected = item;
            win.confirmTrash = false;
            win.showRename = false;
        }

        function navigatePane(idx, targetPath, recordHistory) {
            var p = String(targetPath || "").trim();
            if (!p) return;
            if (p !== "network://" && p.length > 1 && p.endsWith("/")) p = p.slice(0, -1);
            var cur = idx === 0 ? win.p0Path : win.p1Path;
            if (recordHistory !== false && p !== cur) {
                var bs = (idx === 0 ? win.p0Back : win.p1Back).slice();
                bs.push(cur);
                if (bs.length > 40) bs.shift();
                if (idx === 0) { win.p0Back = bs; win.p0Fwd = []; }
                else { win.p1Back = bs; win.p1Fwd = []; }
            }
            win.setPanePath(idx, p);
            win.setPaneSelected(idx, null);
            win.refreshPane(idx);
        }

        function goBack() {
            var idx = win.activePane;
            var bs = (idx === 0 ? win.p0Back : win.p1Back).slice();
            if (bs.length === 0) return;
            var prev = bs.pop();
            var fs = (idx === 0 ? win.p0Fwd : win.p1Fwd).slice();
            fs.push(idx === 0 ? win.p0Path : win.p1Path);
            if (idx === 0) { win.p0Back = bs; win.p0Fwd = fs; }
            else { win.p1Back = bs; win.p1Fwd = fs; }
            win.navigatePane(idx, prev, false);
        }

        function goForward() {
            var idx = win.activePane;
            var fs = (idx === 0 ? win.p0Fwd : win.p1Fwd).slice();
            if (fs.length === 0) return;
            var next = fs.pop();
            var bs = (idx === 0 ? win.p0Back : win.p1Back).slice();
            bs.push(idx === 0 ? win.p0Path : win.p1Path);
            if (idx === 0) { win.p0Back = bs; win.p0Fwd = fs; }
            else { win.p1Back = bs; win.p1Fwd = fs; }
            win.navigatePane(idx, next, false);
        }

        function breadcrumbsFor(p) {
            if (p === "network://") return [{ label: "Netzwerk", path: "network://" }];
            var out = [];
            var path = p || "/";
            if (path.indexOf(win.homeDir) === 0) {
                out.push({ label: "Home", path: win.homeDir });
                var rest = path.slice(win.homeDir.length).split("/").filter(function(s) { return s.length > 0; });
                var acc = win.homeDir;
                for (var i = 0; i < rest.length; i++) {
                    acc += "/" + rest[i];
                    out.push({ label: rest[i], path: acc });
                }
            } else {
                out.push({ label: "/", path: "/" });
                var parts = path.split("/").filter(function(s) { return s.length > 0; });
                var acc2 = "";
                for (var j = 0; j < parts.length; j++) {
                    acc2 += "/" + parts[j];
                    out.push({ label: parts[j], path: acc2 });
                }
            }
            return out.slice(-4);
        }

        function filteredFor(list) {
            var q = win.searchQuery.trim().toLowerCase();
            if (!q) return list;
            var out = [];
            for (var i = 0; i < list.length; i++) {
                if (list[i].name.toLowerCase().indexOf(q) !== -1) out.push(list[i]);
            }
            return out;
        }

        function iconFor(item) {
            if (item.isDir) return "folder";
            var ext = (item.ext || "").toLowerCase();
            if (["png", "jpg", "jpeg", "webp", "svg", "gif", "bmp"].indexOf(ext) !== -1) return "image";
            if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(ext) !== -1) return "video";
            if (["mp3", "flac", "wav", "ogg", "m4a"].indexOf(ext) !== -1) return "music";
            if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].indexOf(ext) !== -1) return "archive";
            if (["qml", "py", "js", "ts", "sh", "lua", "go", "rs", "c", "cpp", "h", "json", "toml", "yaml", "yml"].indexOf(ext) !== -1) return "code";
            if (["txt", "md", "pdf", "doc", "docx", "odt", "log", "conf", "ini"].indexOf(ext) !== -1) return "file-text";
            return "file";
        }

        function formatSize(bytes, isDir) {
            if (isDir) return "—";
            if (bytes < 1024) return bytes + " B";
            if (bytes < 1048576) return (bytes / 1024).toFixed(1).replace(".", ",") + " KB";
            if (bytes < 1073741824) return (bytes / 1048576).toFixed(1).replace(".", ",") + " MB";
            return (bytes / 1073741824).toFixed(2).replace(".", ",") + " GB";
        }

        function openItem(idx, item) {
            if (!item) return;
            win.activePane = idx;
            if (item.isDir) win.navigatePane(idx, item.path, true);
            else Quickshell.execDetached(["xdg-open", item.path]);
        }

        function refreshPane(idx) {
            var p = idx === 0 ? win.p0Path : win.p1Path;
            if (p === "network://") {
                win.refreshNetwork();
                return;
            }
            if (idx === 0) {
                win.p0Loading = true;
                listProc0.running = false;
                listProc0.running = true;
            } else {
                win.p1Loading = true;
                listProc1.running = false;
                listProc1.running = true;
            }
        }

        function refreshAll() {
            win.refreshPane(0);
            if (win.splitView) win.refreshPane(1);
            if (!diskProc.running) diskProc.running = true;
        }

        function refreshNetwork() {
            if (!netListProc.running) {
                win.netLoading = true;
                netListProc.running = true;
            }
        }

        function connectServer(uri) {
            var u = String(uri || "").trim();
            if (!u || netMountProc.running) return;
            win.pendingNetUri = u;
            win.netConnecting = true;
            netMountProc.running = true;
        }

        function toggleSplit() {
            win.splitView = !win.splitView;
            if (win.splitView) {
                win.p1Path = win.p0Path;
                win.refreshPane(1);
            } else {
                win.activePane = 0;
            }
        }

        function runOp(op, arg1, arg2) {
            if (opProc.running) return;
            win.pendingOp = op;
            win.pendingArg1 = String(arg1 || "");
            win.pendingArg2 = String(arg2 || "");
            opProc.running = true;
        }

        readonly property string listPy:
            "import datetime, json, os, sys\n" +
            "path = sys.argv[1]\n" +
            "show_hidden = (sys.argv[2] == '1')\n" +
            "out = []\n" +
            "try:\n" +
            "    for entry in os.scandir(path):\n" +
            "        if not show_hidden and entry.name.startswith('.'):\n" +
            "            continue\n" +
            "        try:\n" +
            "            st = entry.stat(follow_symlinks=True)\n" +
            "            is_dir = entry.is_dir(follow_symlinks=True)\n" +
            "            dt = datetime.datetime.fromtimestamp(st.st_mtime).strftime('%d.%m.%y  %H:%M')\n" +
            "            ext = '' if is_dir else (os.path.splitext(entry.name)[1].lstrip('.'))\n" +
            "            out.append({'name': entry.name, 'path': entry.path, 'isDir': is_dir, 'size': st.st_size if not is_dir else 0, 'mtime': dt, 'ext': ext})\n" +
            "        except Exception:\n" +
            "            continue\n" +
            "    out.sort(key=lambda x: (0 if x['isDir'] else 1, x['name'].lower()))\n" +
            "    print(json.dumps({'ok': True, 'items': out}))\n" +
            "except Exception as e:\n" +
            "    print(json.dumps({'ok': False, 'error': str(e), 'items': []}))\n"

        Component.onCompleted: {
            win.refreshPane(0);
            diskProc.running = true;
        }

        Timer {
            id: feedbackTimer
            interval: 4000
            repeat: false
            onTriggered: win.statusMsg = ""
        }

        // Live theme loader
        Process {
            running: true
            command: [
                "python3", "-c",
                "import json, os\n" +
                "p = os.path.expanduser('~/.local/state/ursaos/theme.json')\n" +
                "th = 'taiga'\n" +
                "if os.path.isfile(p):\n" +
                "    try: th = json.load(open(p)).get('theme', 'taiga')\n" +
                "    except Exception: pass\n" +
                "print(th)\n"
            ]
            stdout: SplitParser {
                onRead: function(line) {
                    var t = line.trim();
                    if (t.length > 0) Theme.applyPalette(t);
                }
            }
        }

        Process {
            id: listProc0
            command: ["python3", "-c", win.listPy, win.p0Path, win.showHidden ? "1" : "0"]
            stdout: SplitParser {
                onRead: function(line) {
                    try {
                        var d = JSON.parse(line);
                        win.p0Entries = d.items || [];
                        if (!d.ok) win.setFeedback("Ordner konnte nicht geöffnet werden.", true);
                    } catch (e) {}
                }
            }
            onExited: win.p0Loading = false
        }

        Process {
            id: listProc1
            command: ["python3", "-c", win.listPy, win.p1Path, win.showHidden ? "1" : "0"]
            stdout: SplitParser {
                onRead: function(line) {
                    try {
                        var d = JSON.parse(line);
                        win.p1Entries = d.items || [];
                        if (!d.ok) win.setFeedback("Ordner konnte nicht geöffnet werden.", true);
                    } catch (e) {}
                }
            }
            onExited: win.p1Loading = false
        }

        // Mounted network shares (GVfs + CIFS/NFS/SSHFS)
        Process {
            id: netListProc
            command: [
                "python3", "-c",
                "import json, os\n" +
                "out = []\n" +
                "seen = set()\n" +
                "gvfs = os.path.join(os.environ.get('XDG_RUNTIME_DIR', f'/run/user/{os.getuid()}'), 'gvfs')\n" +
                "if os.path.isdir(gvfs):\n" +
                "    for name in sorted(os.listdir(gvfs)):\n" +
                "        p = os.path.join(gvfs, name)\n" +
                "        if os.path.isdir(p):\n" +
                "            seen.add(p)\n" +
                "            out.append({'name': name, 'path': p, 'kind': 'GVfs'})\n" +
                "try:\n" +
                "    for ln in open('/proc/mounts', encoding='utf-8', errors='ignore'):\n" +
                "        parts = ln.split()\n" +
                "        if len(parts) >= 3 and parts[2] in ('cifs', 'nfs', 'nfs4', 'fuse.sshfs', 'smb3'):\n" +
                "            mp = parts[1].replace('\\\\040', ' ')\n" +
                "            if mp not in seen:\n" +
                "                seen.add(mp)\n" +
                "                out.append({'name': parts[0] + '  →  ' + mp, 'path': mp, 'kind': parts[2].upper()})\n" +
                "except Exception: pass\n" +
                "print(json.dumps(out))\n"
            ]
            stdout: SplitParser {
                onRead: function(line) {
                    try { win.netMounts = JSON.parse(line) || []; } catch (e) {}
                }
            }
            onExited: win.netLoading = false
        }

        Process {
            id: netMountProc
            command: ["gio", "mount", win.pendingNetUri]
            onExited: function(code) {
                win.netConnecting = false;
                if (code === 0) {
                    win.setFeedback("Verbunden mit " + win.pendingNetUri, false);
                    win.refreshNetwork();
                } else {
                    win.setFeedback("Verbindung fehlgeschlagen (Code " + code + "). Prüfe Adresse oder gvfs-smb.", true);
                }
            }
        }

        Process {
            id: diskProc
            command: ["sh", "-c", "df -h / 2>/dev/null | awk 'NR==2{print $3 \" / \" $2 \" (\" $5 \")\"}'"]
            stdout: SplitParser {
                onRead: function(line) {
                    var s = line.trim();
                    if (s.length > 0) win.diskUsage = s;
                }
            }
        }

        Process {
            id: opProc
            command: {
                if (win.pendingOp === "mkdir") return ["mkdir", "-p", win.pendingArg1];
                if (win.pendingOp === "rename") return ["mv", "-n", win.pendingArg1, win.pendingArg2];
                if (win.pendingOp === "trash") return ["gio", "trash", win.pendingArg1];
                if (win.pendingOp === "copy") return ["cp", "-a", win.pendingArg1, win.pendingArg2];
                return ["true"];
            }
            onExited: function(code) {
                if (code === 0) {
                    if (win.pendingOp === "mkdir") {
                        win.showMkdir = false;
                        mkdirInput.text = "";
                        win.setFeedback("Ordner erstellt.", false);
                    } else if (win.pendingOp === "rename") {
                        win.showRename = false;
                        renameInput.text = "";
                        win.setFeedback("Umbenannt.", false);
                    } else if (win.pendingOp === "trash") {
                        win.confirmTrash = false;
                        win.setPaneSelected(win.activePane, null);
                        win.setFeedback("In den Papierkorb verschoben.", false);
                    } else if (win.pendingOp === "copy") {
                        win.setFeedback("In das zweite Fenster kopiert.", false);
                    }
                    win.refreshAll();
                } else {
                    win.setFeedback("Aktion fehlgeschlagen (Code " + code + ").", true);
                }
            }
        }

        // Reusable pane component (supports normal folder view + Netzwerk view)
        component FilePane: Item {
            id: pane
            required property int paneIndex
            readonly property bool isActive: win.activePane === paneIndex
            readonly property string panePath: paneIndex === 0 ? win.p0Path : win.p1Path
            readonly property var paneEntries: paneIndex === 0 ? win.p0Entries : win.p1Entries
            readonly property var paneSelected: paneIndex === 0 ? win.p0Selected : win.p1Selected
            readonly property bool paneLoading: paneIndex === 0 ? win.p0Loading : win.p1Loading
            readonly property bool isNet: panePath === "network://"

            Rectangle {
                anchors.fill: parent
                color: "transparent"

                // Subtle active-pane top indicator when split view is active
                Rectangle {
                    visible: win.splitView
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 2
                    color: pane.isActive ? Theme.accent : "transparent"
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: function(mouse) {
                        win.activePane = pane.paneIndex;
                        mouse.accepted = false;
                    }
                }

                // === NETWORK VIEW ===
                ColumnLayout {
                    visible: pane.isNet
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: 12
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Text {
                                text: "Mit Server verbinden"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 7
                                    color: Theme.bg
                                    border.color: netInput.activeFocus ? Theme.accent : Theme.border
                                    border.width: 1
                                    TextInput {
                                        id: netInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        clip: true
                                        onAccepted: if (!win.netConnecting && text.trim().length > 0) win.connectServer(text)
                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "smb://server/freigabe  oder  sftp://user@host"
                                            color: Theme.textDim
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            visible: netInput.text.length === 0
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: 88
                                    radius: 7
                                    color: Theme.accent
                                    opacity: win.netConnecting ? 0.6 : 1.0
                                    Text { anchors.centerIn: parent; text: win.netConnecting ? "…" : "Verbinden"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        enabled: !win.netConnecting
                                        onClicked: if (netInput.text.trim().length > 0) win.connectServer(netInput.text)
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: "EINGEBUNDENE FREIGABEN"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        Layout.leftMargin: 4
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 5
                        clip: true
                        model: win.netMounts

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            height: 44
                            radius: 10
                            color: nmMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10
                                Icon { name: "globe"; size: 14; color: Theme.accent }
                                Text {
                                    text: modelData.name
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                                Rectangle {
                                    Layout.preferredHeight: 20
                                    Layout.preferredWidth: ntLbl.implicitWidth + 12
                                    radius: 10
                                    color: Theme.bg
                                    border.color: Theme.borderSubtle
                                    border.width: 1
                                    Text { id: ntLbl; anchors.centerIn: parent; text: modelData.kind; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                                }
                            }

                            MouseArea {
                                id: nmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { win.activePane = pane.paneIndex; win.navigatePane(pane.paneIndex, modelData.path, true); }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: win.netMounts.length === 0
                            text: win.netLoading ? "Suche Freigaben …" : "Keine aktiven Netzwerk-Freigaben eingebunden."
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                        }
                    }
                }

                // === FILE LIST / GRID VIEW ===
                ColumnLayout {
                    visible: !pane.isNet
                    anchors.fill: parent
                    spacing: 0

                    // Mini pane path label only in split mode
                    Rectangle {
                        visible: win.splitView
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        color: "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 16
                            spacing: 6
                            Icon { name: "folder"; size: 11; color: pane.isActive ? Theme.accent : Theme.textDim }
                            Text {
                                text: pane.panePath.indexOf(win.homeDir) === 0 ? ("~" + pane.panePath.slice(win.homeDir.length)) : pane.panePath
                                color: pane.isActive ? Theme.text : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                elide: Text.ElideLeft
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // Column Header (List view)
                    RowLayout {
                        visible: win.viewMode === "list"
                        Layout.fillWidth: true
                        Layout.leftMargin: 28
                        Layout.rightMargin: 28
                        Layout.topMargin: win.splitView ? 4 : 12
                        Layout.bottomMargin: 4
                        spacing: 10
                        Text { text: "NAME"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.fillWidth: true }
                        Text { text: "GRÖSSE"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.preferredWidth: 74; horizontalAlignment: Text.AlignRight }
                        Text { visible: !win.splitView; text: "GEÄNDERT"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.8; Layout.preferredWidth: 106; horizontalAlignment: Text.AlignRight }
                    }

                    ListView {
                        id: pList
                        visible: win.viewMode === "list"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 16
                        Layout.rightMargin: 16
                        Layout.bottomMargin: 10
                        spacing: 3
                        clip: true
                        model: win.filteredFor(pane.paneEntries)

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            readonly property bool selected: pane.paneSelected !== null && pane.paneSelected.path === modelData.path
                            width: pList.width
                            height: 36
                            radius: 8
                            color: selected ? Theme.surfaceActive : (rowMa.containsMouse ? Theme.surface : "transparent")
                            border.color: selected ? (pane.isActive ? Theme.accent : Theme.border) : "transparent"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10
                                Icon { name: win.iconFor(row.modelData); size: 14; color: row.modelData.isDir ? Theme.accent : Theme.textMuted }
                                Text {
                                    text: row.modelData.name
                                    color: row.selected ? Theme.text : (row.modelData.isDir ? Theme.text : Theme.textMuted)
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: row.modelData.isDir ? Font.Medium : Font.Normal
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: win.formatSize(row.modelData.size, row.modelData.isDir)
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    Layout.preferredWidth: 74
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    visible: !win.splitView
                                    text: row.modelData.mtime
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    Layout.preferredWidth: 106
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            MouseArea {
                                id: rowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { win.activePane = pane.paneIndex; win.setPaneSelected(pane.paneIndex, row.modelData); }
                                onDoubleClicked: win.openItem(pane.paneIndex, row.modelData)
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: pList.count === 0
                            text: pane.paneLoading ? "Lade Ordner …" : (win.searchQuery.length > 0 ? "Keine Treffer." : "Dieser Ordner ist leer.")
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                        }
                    }

                    GridView {
                        id: pGrid
                        visible: win.viewMode === "grid"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 16
                        cellWidth: 118
                        cellHeight: 96
                        clip: true
                        model: win.filteredFor(pane.paneEntries)

                        delegate: Rectangle {
                            id: gCard
                            required property var modelData
                            readonly property bool selected: pane.paneSelected !== null && pane.paneSelected.path === modelData.path
                            width: 108; height: 86; radius: 10
                            color: selected ? Theme.surfaceActive : (gMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.color: selected ? (pane.isActive ? Theme.accent : Theme.border) : Theme.borderSubtle
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 6
                                Icon { Layout.alignment: Qt.AlignHCenter; name: win.iconFor(gCard.modelData); size: 24; color: gCard.modelData.isDir ? Theme.accent : Theme.textMuted }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: gCard.modelData.name
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    elide: Text.ElideMiddle
                                }
                            }

                            MouseArea {
                                id: gMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { win.activePane = pane.paneIndex; win.setPaneSelected(pane.paneIndex, gCard.modelData); }
                                onDoubleClicked: win.openItem(pane.paneIndex, gCard.modelData)
                            }
                        }
                    }
                }
            }
        }

        // Outer §3.14 rounded card
        Rectangle {
            id: rootCard
            anchors.fill: parent
            radius: 18
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true
            focus: true

            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    if (win.showMkdir) win.showMkdir = false;
                    else if (win.showRename) win.showRename = false;
                    else if (win.searchQuery.length > 0) { win.searchQuery = ""; searchInput.text = ""; }
                    else win.confirmTrash = false;
                } else if (event.key === Qt.Key_F3 || (event.key === Qt.Key_Backslash && (event.modifiers & Qt.ControlModifier))) {
                    win.toggleSplit();
                } else if (event.key === Qt.Key_Tab && win.splitView) {
                    win.activePane = win.activePane === 0 ? 1 : 0;
                    event.accepted = true;
                } else if (event.key === Qt.Key_H && (event.modifiers & Qt.ControlModifier)) {
                    win.showHidden = !win.showHidden;
                    win.refreshAll();
                } else if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
                    searchInput.forceActiveFocus();
                } else if (event.key === Qt.Key_Left && (event.modifiers & Qt.AltModifier)) {
                    win.goBack();
                } else if (event.key === Qt.Key_Right && (event.modifiers & Qt.AltModifier)) {
                    win.goForward();
                } else if (event.key === Qt.Key_F2 && win.selectedItem) {
                    win.showRename = true;
                    win.showMkdir = false;
                    renameInput.text = win.selectedItem.name;
                    renameInput.forceActiveFocus();
                } else if (event.key === Qt.Key_Delete && win.selectedItem) {
                    if (!win.confirmTrash) win.confirmTrash = true;
                    else win.runOp("trash", win.selectedItem.path, "");
                } else if (event.key === Qt.Key_F5) {
                    win.refreshAll();
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 1
                spacing: 0

                // Left Sidebar (§3.14, responsive width)
                Rectangle {
                    Layout.preferredWidth: win.isVeryNarrow ? 156 : (win.isNarrow ? 176 : 214)
                    Layout.fillHeight: true
                    radius: 17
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
                            Icon { name: "folder"; size: 15; color: Theme.accent }
                            Text { text: "Dateien"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 14; font.weight: Font.DemiBold }
                        }

                        Text { text: "ORTE"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.9; Layout.leftMargin: 10 }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Repeater {
                                model: win.places
                                Rectangle {
                                    id: pItem
                                    required property var modelData
                                    readonly property bool active: win.currentPath === modelData.path
                                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: 8
                                    color: active ? Theme.surfaceActive : (pMa.containsMouse ? Theme.surface : "transparent")
                                    border.color: active ? Theme.border : "transparent"; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 9
                                        Icon { name: pItem.modelData.icon; size: 13; color: pItem.active ? Theme.accent : Theme.textMuted }
                                        Text { text: pItem.modelData.label; color: pItem.active ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: pItem.active ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                    }
                                    MouseArea { id: pMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.navigatePane(win.activePane, pItem.modelData.path, true) }
                                }
                            }
                        }

                        Text { text: "SYSTEM"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.9; Layout.leftMargin: 10; Layout.topMargin: 8 }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Repeater {
                                model: win.systemPlaces
                                Rectangle {
                                    id: sItem
                                    required property var modelData
                                    readonly property bool active: win.currentPath === modelData.path
                                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: 8
                                    color: active ? Theme.surfaceActive : (sMa.containsMouse ? Theme.surface : "transparent")
                                    border.color: active ? Theme.border : "transparent"; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 9
                                        Icon { name: sItem.modelData.icon; size: 13; color: sItem.active ? Theme.accent : Theme.textMuted }
                                        Text { text: sItem.modelData.label; color: sItem.active ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: sItem.active ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                    }
                                    MouseArea { id: sMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.navigatePane(win.activePane, sItem.modelData.path, true) }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 62; radius: 10
                            color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 7
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Icon { name: win.showHidden ? "eye" : "eye-off"; size: 12; color: win.showHidden ? Theme.accent : Theme.textDim }
                                    Text { text: "Versteckte"; color: win.showHidden ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; Layout.fillWidth: true }
                                    Rectangle {
                                        width: 28; height: 15; radius: 8
                                        color: win.showHidden ? Theme.accent : Theme.bg
                                        border.color: win.showHidden ? Theme.accent : Theme.border; border.width: 1
                                        Rectangle { width: 11; height: 11; radius: 6; y: 2; x: win.showHidden ? 15 : 2; color: win.showHidden ? Theme.accentText : Theme.textDim }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.showHidden = !win.showHidden; win.refreshAll(); } }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Btrfs /"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 10; Layout.fillWidth: true }
                                    Text { text: win.diskUsage; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                                }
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
                            anchors.leftMargin: 18
                            anchors.rightMargin: 14
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 7
                                color: backMa.containsMouse && win.canGoBack ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1; opacity: win.canGoBack ? 1.0 : 0.4
                                Icon { anchors.centerIn: parent; name: "chevron-left"; size: 13; color: Theme.textMuted }
                                MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: win.canGoBack; onClicked: win.goBack() }
                            }

                            Rectangle {
                                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 7
                                color: fwdMa.containsMouse && win.canGoFwd ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1; opacity: win.canGoFwd ? 1.0 : 0.4
                                Icon { anchors.centerIn: parent; name: "chevron-right"; size: 13; color: Theme.textMuted }
                                MouseArea { id: fwdMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: win.canGoFwd; onClicked: win.goForward() }
                            }

                            // Responsive Breadcrumbs (never push header buttons off-screen)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 48
                                clip: true
                                spacing: 4
                                Repeater {
                                    model: win.isVeryNarrow ? win.breadcrumbsFor(win.currentPath).slice(-1) : (win.isNarrow ? win.breadcrumbsFor(win.currentPath).slice(-2) : win.breadcrumbsFor(win.currentPath))
                                    RowLayout {
                                        required property var modelData
                                        required property int index
                                        readonly property int total: win.isVeryNarrow ? 1 : Math.min(win.isNarrow ? 2 : 4, win.breadcrumbsFor(win.currentPath).length)
                                        spacing: 4
                                        Text { visible: index > 0; text: "›"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 13 }
                                        Text {
                                            text: modelData.label
                                            color: index === total - 1 ? Theme.text : Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: 13
                                            font.weight: index === total - 1 ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.navigatePane(win.activePane, modelData.path, true) }
                                        }
                                    }
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Rectangle {
                                visible: !win.isNetworkActive && !win.isVeryNarrow
                                Layout.preferredWidth: win.isNarrow ? 104 : 150; Layout.preferredHeight: 28; radius: 8
                                color: Theme.surface; border.color: searchInput.activeFocus ? Theme.accent : Theme.border; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                    Icon { name: "search"; size: 12; color: Theme.textDim }
                                    TextInput {
                                        id: searchInput; Layout.fillWidth: true; color: Theme.text
                                        font.family: Theme.fontSans; font.pixelSize: 11; clip: true
                                        onTextChanged: win.searchQuery = text
                                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Filtern …"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 11; visible: searchInput.text.length === 0 }
                                    }
                                }
                            }

                            // View toggle (List / Grid)
                            Rectangle {
                                visible: !win.isNetworkActive
                                Layout.preferredWidth: 54; Layout.preferredHeight: 28; radius: 8
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 2; spacing: 2
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 6
                                        color: win.viewMode === "list" ? Theme.accentSoft : "transparent"
                                        Icon { anchors.centerIn: parent; name: "list"; size: 12; color: win.viewMode === "list" ? Theme.accent : Theme.textDim }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.viewMode = "list" }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 6
                                        color: win.viewMode === "grid" ? Theme.accentSoft : "transparent"
                                        Icon { anchors.centerIn: parent; name: "grid"; size: 12; color: win.viewMode === "grid" ? Theme.accent : Theme.textDim }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.viewMode = "grid" }
                                    }
                                }
                            }

                            // Split-view (2 panes) toggle
                            Rectangle {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                                color: win.splitView ? Theme.accentSoft : (splitMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.color: win.splitView ? Theme.accent : Theme.border; border.width: 1
                                Icon { anchors.centerIn: parent; name: "columns"; size: 13; color: win.splitView ? Theme.accent : Theme.textMuted }
                                MouseArea { id: splitMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.toggleSplit() }
                            }

                            // New Folder (collapses to icon-only on narrow half-screen tiling)
                            Rectangle {
                                visible: !win.isNetworkActive
                                Layout.preferredHeight: 28; Layout.preferredWidth: win.isNarrow ? 28 : 82; radius: 8
                                color: win.showMkdir ? Theme.surfaceActive : Theme.accent
                                RowLayout {
                                    anchors.centerIn: parent; spacing: 4
                                    Icon { name: "plus"; size: 12; color: win.showMkdir ? Theme.text : Theme.accentText }
                                    Text { visible: !win.isNarrow; text: "Ordner"; color: win.showMkdir ? Theme.text : Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.showMkdir = !win.showMkdir; win.showRename = false; if (win.showMkdir) mkdirInput.forceActiveFocus(); }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                                color: refMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1
                                Icon { anchors.centerIn: parent; name: "refresh"; size: 12; color: Theme.textMuted }
                                MouseArea { id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.refreshAll() }
                            }

                            // Circular close button flush right (§3.14)
                            Rectangle {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                                color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                                Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                                MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    // Feedback Banner
                    Rectangle {
                        visible: win.statusMsg.length > 0
                        Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 8
                        implicitHeight: 30; radius: 8
                        color: win.statusIsError ? "#22cf6a62" : Theme.accentSoft
                        border.color: win.statusIsError ? Theme.danger : Theme.accent; border.width: 1
                        Text { anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: Text.AlignVCenter; text: win.statusMsg; color: win.statusIsError ? Theme.danger : Theme.accent; font.family: Theme.fontSans; font.pixelSize: 11; elide: Text.ElideRight }
                    }

                    // Inline New Folder
                    Rectangle {
                        visible: win.showMkdir && !win.isNetworkActive
                        Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 8
                        implicitHeight: 44; radius: 10
                        color: Theme.surface; border.color: Theme.accent; border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
                            TextInput {
                                id: mkdirInput; Layout.fillWidth: true; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 12; clip: true
                                onAccepted: if (text.trim().length > 0) win.runOp("mkdir", win.currentPath + "/" + text.trim(), "")
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Neuer Ordnername …"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: 11; visible: mkdirInput.text.length === 0 }
                            }
                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 76; radius: 7; color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Erstellen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (mkdirInput.text.trim().length > 0) win.runOp("mkdir", win.currentPath + "/" + mkdirInput.text.trim(), "") }
                            }
                        }
                    }

                    // Inline Rename
                    Rectangle {
                        visible: win.showRename && win.selectedItem !== null && !win.isNetworkActive
                        Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 8
                        implicitHeight: 44; radius: 10
                        color: Theme.surface; border.color: Theme.gold; border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
                            TextInput {
                                id: renameInput; Layout.fillWidth: true; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 12; clip: true
                                onAccepted: if (win.selectedItem && text.trim().length > 0) win.runOp("rename", win.selectedItem.path, win.currentPath + "/" + text.trim())
                            }
                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 88; radius: 7; color: Theme.gold
                                Text { anchors.centerIn: parent; text: "Umbenennen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (win.selectedItem && renameInput.text.trim().length > 0) win.runOp("rename", win.selectedItem.path, win.currentPath + "/" + renameInput.text.trim()) }
                            }
                        }
                    }

                    // Dual-pane container
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

                        FilePane {
                            paneIndex: 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }

                        Rectangle {
                            visible: win.splitView
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: Theme.borderSubtle
                        }

                        FilePane {
                            visible: win.splitView
                            paneIndex: 1
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                        }
                    }

                    // Bottom Status / Action Bar
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 14
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: win.isNetworkActive
                                      ? (win.netMounts.length + " Netzwerk-Freigabe(n)")
                                      : (win.selectedItem
                                         ? (win.selectedItem.name + (win.selectedItem.isDir ? "  ·  Ordner" : ("  ·  " + win.formatSize(win.selectedItem.size, false))))
                                         : (win.filteredFor(win.activePane === 0 ? win.p0Entries : win.p1Entries).length + " Element(e)" + (win.splitView ? ("  ·  Fenster " + (win.activePane + 1)) : "")))
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                            }

                            // Copy to other pane (split mode)
                            Rectangle {
                                visible: win.splitView && win.selectedItem !== null && !win.isNetworkActive && win.otherPath !== "network://"
                                Layout.preferredHeight: 26; Layout.preferredWidth: 96; radius: 7
                                color: Theme.accentSoft; border.color: Theme.accent; border.width: 1
                                Text { anchors.centerIn: parent; text: win.activePane === 0 ? "Kopieren →" : "← Kopieren"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.runOp("copy", win.selectedItem.path, win.otherPath + "/") }
                            }

                            Rectangle {
                                visible: win.selectedItem !== null && !win.isNetworkActive
                                Layout.preferredHeight: 26; Layout.preferredWidth: 64; radius: 7
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Öffnen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.openItem(win.activePane, win.selectedItem) }
                            }

                            Rectangle {
                                visible: win.selectedItem !== null && !win.isNetworkActive
                                Layout.preferredHeight: 26; Layout.preferredWidth: 84; radius: 7
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Umbenennen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.showRename = true; win.showMkdir = false; renameInput.text = win.selectedItem.name; renameInput.forceActiveFocus(); } }
                            }

                            Rectangle {
                                visible: !win.isNetworkActive
                                Layout.preferredHeight: 26; Layout.preferredWidth: 74; radius: 7
                                color: Theme.surface; border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Terminal"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["kitty", "--directory", (win.selectedItem && win.selectedItem.isDir) ? win.selectedItem.path : win.currentPath]) }
                            }

                            Rectangle {
                                visible: win.selectedItem !== null && !win.isNetworkActive
                                Layout.preferredHeight: 26; Layout.preferredWidth: win.confirmTrash ? 86 : 78; radius: 7
                                color: win.confirmTrash ? "#28cf6a62" : Theme.surface
                                border.color: win.confirmTrash ? Theme.danger : Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: win.confirmTrash ? "Wirklich?" : "Papierkorb"; color: win.confirmTrash ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { if (!win.confirmTrash) win.confirmTrash = true; else win.runOp("trash", win.selectedItem.path, ""); }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
