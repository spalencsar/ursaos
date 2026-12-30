// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Archive — lightweight Taiga archive manager (Quickshell FloatingWindow).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: root

    property string archivePath: ""
    property string archivePassword: ""
    property string errorText: ""
    property var allEntries: []
    property int archiveSize: 0
    property string backendName: ""
    property string currentDir: "" // "" = root, else "foo/bar/"
    property string query: ""
    property var selectedMap: ({})
    property int selectedCount: 0
    property bool busy: false
    property string toastText: ""
    property string homeDir: ""

    property string windowMode: "tiling"
    property bool hyprbarsInstalled: false

    // Inline modals
    property bool showPasswordModal: false
    property bool showPasswordText: false
    property string passwordInputVal: ""
    property string passwordError: ""
    property var pendingRetryReq: null

    property bool showOpenModal: false
    property string openModalVal: ""

    property bool showCreateModal: false
    property string createSrcVal: ""
    property string createDestVal: ""
    property string createFmt: "tar.zst" // "tar.zst" | "zip"

    property string pendingReqJson: ""

    readonly property bool hideInnerClose: root.windowMode === "floating" && root.hyprbarsInstalled
    readonly property string archiveName: {
        if (!archivePath) return "";
        var p = archivePath.split("/");
        return p[p.length - 1] || archivePath;
    }

    readonly property var visibleRows: {
        var rows = [];
        var seenDirs = {};
        var q = root.query.trim().toLowerCase();
        var prefix = root.currentDir;

        for (var i = 0; i < root.allEntries.length; i++) {
            var e = root.allEntries[i];
            var ep = e.path || "";
            if (q.length > 0) {
                if (ep.toLowerCase().indexOf(q) === -1) continue;
                rows.push({
                    name: ep.replace(/\/$/, ""),
                    fullPath: ep,
                    size: e.size || 0,
                    isDir: Boolean(e.isDir)
                });
                continue;
            }
            if (prefix && ep.indexOf(prefix) !== 0) continue;
            var rest = prefix ? ep.substring(prefix.length) : ep;
            if (!rest) continue;
            var slash = rest.indexOf("/");
            if (slash !== -1 && slash < rest.length - 1) {
                var dname = rest.substring(0, slash);
                var dpath = prefix + dname + "/";
                if (!seenDirs[dpath]) {
                    seenDirs[dpath] = true;
                    rows.push({ name: dname, fullPath: dpath, size: 0, isDir: true });
                }
            } else if (slash === rest.length - 1 || e.isDir) {
                var dn = rest.replace(/\/$/, "");
                var dp = prefix + dn + "/";
                if (dn && !seenDirs[dp]) {
                    seenDirs[dp] = true;
                    rows.push({ name: dn, fullPath: dp, size: 0, isDir: true });
                }
            } else {
                rows.push({ name: rest, fullPath: ep, size: e.size || 0, isDir: false });
            }
        }
        rows.sort(function(a, b) {
            if (a.isDir !== b.isDir) return a.isDir ? -1 : 1;
            return a.name.toLowerCase().localeCompare(b.name.toLowerCase());
        });
        return rows;
    }

    function formatSize(bytes) {
        var b = Number(bytes || 0);
        if (b <= 0) return "—";
        if (b < 1024) return b + " B";
        if (b < 1024 * 1024) return (b / 1024).toFixed(1).replace(".", ",") + " KB";
        return (b / (1024 * 1024)).toFixed(2).replace(".", ",") + " MB";
    }

    function fileExt(name, isDir) {
        if (isDir) return "Ordner";
        var idx = name.lastIndexOf(".");
        if (idx <= 0 || idx === name.length - 1) return "Datei";
        return name.substring(idx + 1).toUpperCase();
    }

    function showToast(msg) {
        root.toastText = msg;
        toastTimer.restart();
    }

    function clearSelection() {
        root.selectedMap = ({});
        root.selectedCount = 0;
    }

    function toggleSelect(fullPath) {
        var next = Object.assign({}, root.selectedMap);
        if (next[fullPath]) delete next[fullPath];
        else next[fullPath] = true;
        root.selectedMap = next;
        root.selectedCount = Object.keys(next).length;
    }

    function runHelper(req) {
        root.busy = true;
        root.pendingReqJson = JSON.stringify(req);
        helperProc.lastOp = req.op || "";
        if (helperProc.running) {
            helperProc.running = false;
            Qt.callLater(function() { helperProc.running = true; });
        } else {
            helperProc.running = true;
        }
    }

    function normalizePath(p) {
        var s = String(p || "").trim();
        if (s.indexOf("file://") === 0) {
            try { s = decodeURIComponent(s.slice(7)); } catch (e) { s = s.slice(7); }
        }
        return s;
    }

    function openArchive(path, pw) {
        var p = root.normalizePath(path);
        if (!p) { root.showToast("Kein Archivpfad angegeben."); return; }
        root.archivePath = p;
        root.archivePassword = (pw !== undefined) ? pw : "";
        root.errorText = "";
        root.currentDir = "";
        root.query = "";
        root.clearSelection();
        root.runHelper({ op: "list", path: p, password: root.archivePassword });
    }

    function extractAll() {
        if (!root.archivePath) return;
        root.runHelper({ op: "extract", path: root.archivePath, members: [], password: root.archivePassword });
    }

    function extractSelected() {
        if (!root.archivePath || root.selectedCount === 0) return;
        root.runHelper({
            op: "extract",
            path: root.archivePath,
            members: Object.keys(root.selectedMap),
            password: root.archivePassword
        });
    }

    function openEntry(row) {
        if (!row) return;
        if (row.isDir) {
            root.query = "";
            root.currentDir = row.fullPath;
            return;
        }
        root.runHelper({ op: "preview", path: root.archivePath, member: row.fullPath, password: root.archivePassword });
    }

    function submitPassword() {
        var pw = root.passwordInputVal;
        root.showPasswordModal = false;
        root.archivePassword = pw;
        if (root.pendingRetryReq) {
            var r = Object.assign({}, root.pendingRetryReq, { password: pw });
            root.pendingRetryReq = null;
            root.runHelper(r);
        }
    }

    function goUp() {
        if (!root.currentDir) return;
        var trimmed = root.currentDir.replace(/\/$/, "");
        var idx = trimmed.lastIndexOf("/");
        root.currentDir = idx >= 0 ? (trimmed.substring(0, idx + 1)) : "";
    }

    // Crisp inline vector icons (§3.14)
    component VIcon: Canvas {
        property string name: ""
        property color color: Theme.textMuted
        property real size: 15
        width: size; height: size
        onNameChanged: requestPaint()
        onColorChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = color; ctx.fillStyle = color;
            ctx.lineWidth = 1.6; ctx.lineCap = "round"; ctx.lineJoin = "round";
            var u = width / 16;
            ctx.beginPath();
            if (name === "archive") {
                ctx.roundedRect(2.5 * u, 3 * u, 11 * u, 10.5 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(2.5 * u, 6.2 * u); ctx.lineTo(13.5 * u, 6.2 * u);
                ctx.moveTo(6.5 * u, 9.2 * u); ctx.lineTo(9.5 * u, 9.2 * u);
            } else if (name === "open") {
                ctx.moveTo(2 * u, 5 * u); ctx.lineTo(6 * u, 5 * u); ctx.lineTo(7.5 * u, 6.8 * u);
                ctx.lineTo(14 * u, 6.8 * u); ctx.lineTo(13.2 * u, 13 * u); ctx.lineTo(2.8 * u, 13 * u); ctx.closePath();
            } else if (name === "folder") {
                ctx.moveTo(2 * u, 4.5 * u); ctx.lineTo(6 * u, 4.5 * u); ctx.lineTo(7.5 * u, 6.3 * u);
                ctx.lineTo(14 * u, 6.3 * u); ctx.lineTo(14 * u, 12.8 * u); ctx.lineTo(2 * u, 12.8 * u); ctx.closePath();
            } else if (name === "file") {
                ctx.moveTo(4 * u, 2.5 * u); ctx.lineTo(9.8 * u, 2.5 * u); ctx.lineTo(12.5 * u, 5.2 * u);
                ctx.lineTo(12.5 * u, 13.5 * u); ctx.lineTo(4 * u, 13.5 * u); ctx.closePath();
                ctx.moveTo(9.5 * u, 2.5 * u); ctx.lineTo(9.5 * u, 5.5 * u); ctx.lineTo(12.5 * u, 5.5 * u);
            } else if (name === "extract") {
                ctx.moveTo(8 * u, 2.5 * u); ctx.lineTo(8 * u, 9.8 * u);
                ctx.moveTo(5.2 * u, 7.2 * u); ctx.lineTo(8 * u, 10 * u); ctx.lineTo(10.8 * u, 7.2 * u);
                ctx.moveTo(3 * u, 11.2 * u); ctx.lineTo(3 * u, 13.2 * u); ctx.lineTo(13 * u, 13.2 * u); ctx.lineTo(13 * u, 11.2 * u);
            } else if (name === "extractSel") {
                ctx.roundedRect(2.5 * u, 2.5 * u, 6 * u, 6 * u, 1.2 * u, 1.2 * u);
                ctx.moveTo(11.5 * u, 6.5 * u); ctx.lineTo(11.5 * u, 13 * u);
                ctx.moveTo(9.2 * u, 10.8 * u); ctx.lineTo(11.5 * u, 13.2 * u); ctx.lineTo(13.8 * u, 10.8 * u);
            } else if (name === "plus") {
                ctx.moveTo(8 * u, 3.2 * u); ctx.lineTo(8 * u, 12.8 * u);
                ctx.moveTo(3.2 * u, 8 * u); ctx.lineTo(12.8 * u, 8 * u);
            } else if (name === "up") {
                ctx.moveTo(8 * u, 12.5 * u); ctx.lineTo(8 * u, 4 * u);
                ctx.moveTo(4.5 * u, 7.5 * u); ctx.lineTo(8 * u, 4 * u); ctx.lineTo(11.5 * u, 7.5 * u);
            } else if (name === "search") {
                ctx.arc(7 * u, 7 * u, 4.3 * u, 0, Math.PI * 2);
                ctx.moveTo(10.3 * u, 10.3 * u); ctx.lineTo(13.5 * u, 13.5 * u);
            } else if (name === "lock") {
                ctx.roundedRect(3.5 * u, 7 * u, 9 * u, 6.5 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(5.5 * u, 7 * u); ctx.lineTo(5.5 * u, 5 * u);
                ctx.arc(8 * u, 5 * u, 2.5 * u, Math.PI, 0);
                ctx.lineTo(10.5 * u, 7 * u);
            } else if (name === "close") {
                ctx.moveTo(4 * u, 4 * u); ctx.lineTo(12 * u, 12 * u);
                ctx.moveTo(12 * u, 4 * u); ctx.lineTo(4 * u, 12 * u);
            }
            ctx.stroke();
        }
    }

    component ToolBtn: Rectangle {
        id: tb
        property string iconName: ""
        property string tip: ""
        property bool active: false
        property bool enabledBtn: true
        property bool tipShown: false
        signal clicked()

        Layout.preferredWidth: 30; Layout.preferredHeight: 30
        radius: Theme.radiusSm
        opacity: enabledBtn ? 1.0 : 0.38
        z: tipShown ? 50 : 1
        color: active ? Theme.accentSoft : (tMa.containsMouse && enabledBtn ? Theme.surfaceHover : "transparent")
        border.color: active ? Theme.accent : "transparent"
        border.width: active ? 1 : 0

        VIcon { anchors.centerIn: parent; name: tb.iconName; size: 14; color: tb.active ? Theme.accent : Theme.textMuted }

        Timer { id: tipTimer; interval: 320; repeat: false; onTriggered: tb.tipShown = tMa.containsMouse && tb.tip !== "" }
        MouseArea {
            id: tMa; anchors.fill: parent; hoverEnabled: true; enabled: tb.enabledBtn
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: if (tb.tip !== "") tipTimer.restart()
            onExited: { tipTimer.stop(); tb.tipShown = false; }
            onClicked: { tipTimer.stop(); tb.tipShown = false; tb.clicked(); }
        }
        Rectangle {
            visible: tb.tipShown && tb.tip !== ""
            y: tb.height + 6
            x: Math.min(Math.max(tb.width / 2 - width / 2, -tb.x + 8), (tb.parent ? tb.parent.width - tb.x - width - 8 : 0))
            height: 24; width: tipLbl.implicitWidth + 16; radius: Theme.radiusSm
            color: Theme.bg; border.color: Theme.border; border.width: 1
            Text { id: tipLbl; anchors.centerIn: parent; text: tb.tip; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
        }
    }

    // Live theme + init archive path
    Process {
        id: themeProc
        property bool initialized: false
        command: [
            "python3", "-c",
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "out = {'home': home, 'initFile': os.environ.get('URSAOS_ARCHIVE_FILE', '').strip()}\n" +
            "for k, p in [('theme', '/.config/ursaos/theme.json'), ('hypr', '/.config/ursaos/hypr-settings.json')]:\n" +
            "    try:\n" +
            "        with open(home + p) as f: out[k] = json.load(f)\n" +
            "    except Exception:\n" +
            "        out[k] = {}\n" +
            "out['hyprbars'] = os.path.exists('/usr/lib/libhyprbars.so')\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var initFile = "";
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.home) root.homeDir = d.home;
                    initFile = d.initFile || "";
                    var t = d.theme || {};
                    if (t.theme) Theme.applyPalette(t.theme);
                    if (t.fontSans) Theme.fontSans = t.fontSans;
                    if (t.fontMono) Theme.fontMono = t.fontMono;
                    if (typeof t.fontOffset === "number") Theme.fontOffset = t.fontOffset;
                    if (typeof t.cornerRadius === "number") Theme.cornerRadius = t.cornerRadius;
                    var h = d.hypr || {};
                    if (h.windowMode) root.windowMode = h.windowMode;
                    root.hyprbarsInstalled = Boolean(d.hyprbars);
                } catch (e) {}
                if (!themeProc.initialized) {
                    themeProc.initialized = true;
                    if (initFile) root.openArchive(initFile, "");
                }
            }
        }
    }

    // Safe stdin-JSON archive helper (passwords never appear in argv/ps!)
    Process {
        id: helperProc
        property string lastOp: ""
        command: ["python3", "-u", "/usr/share/ursaos/archive/archive_helper.py"]
        stdinEnabled: true
        onStarted: {
            helperProc.write(root.pendingReqJson + "\n");
        }
        stderr: StdioCollector {
            onStreamFinished: {
                var err = (this.text || "").trim();
                if (err.length > 0 && !root.toastText) {
                    root.showToast(err.split("\n")[0].slice(0, 140));
                }
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                var d = null;
                try { d = JSON.parse((this.text || "").trim() || "{}"); } catch (e) {
                    root.showToast("Fehler bei Archiv-Verarbeitung");
                    return;
                }
                if (!d) return;
                if (d.needPassword) {
                    var retry = null;
                    try { retry = JSON.parse(root.pendingReqJson || "{}"); } catch (e) {}
                    root.pendingRetryReq = retry;
                    root.passwordError = root.passwordInputVal ? "Falsches Passwort — bitte erneut versuchen." : "";
                    root.passwordInputVal = "";
                    root.showPasswordText = false;
                    root.showPasswordModal = true;
                    pwInput.forceActiveFocus();
                    return;
                }
                if (!d.ok) {
                    root.errorText = d.error || "Aktion fehlgeschlagen";
                    root.showToast(root.errorText);
                    return;
                }
                root.errorText = "";
                if (helperProc.lastOp === "list") {
                    root.allEntries = Array.isArray(d.entries) ? d.entries : [];
                    root.archiveSize = Number(d.archiveSize || 0);
                    root.backendName = d.backend || "";
                } else if (helperProc.lastOp === "extract") {
                    root.showToast("Entpackt nach: " + (d.dest || ""));
                } else if (helperProc.lastOp === "preview" && d.file) {
                    Quickshell.execDetached(["xdg-open", d.file]);
                } else if (helperProc.lastOp === "create" && d.path) {
                    root.showToast("Archiv erstellt");
                    root.openArchive(d.path, "");
                }
            }
        }
        onExited: root.busy = false
    }

    Timer { id: toastTimer; interval: 6000; repeat: false; onTriggered: root.toastText = "" }
    Timer { id: themePollTimer; interval: 4000; running: true; repeat: true; onTriggered: if (!themeProc.running) themeProc.running = true }

    Component.onCompleted: themeProc.running = true

    FloatingWindow {
        id: arcWin
        title: root.archiveName ? (root.archiveName + " — Archive") : "Archive"
        implicitWidth: 920
        implicitHeight: 600
        minimumSize: Qt.size(580, 380)
        color: Theme.bgGlass

        onClosed: Qt.quit()

        Rectangle {
            id: card
            anchors.fill: parent
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: root.hideInnerClose ? 0 : 1
            clip: true

            Shortcut { sequence: "Ctrl+O"; onActivated: { root.openModalVal = root.archivePath || ((root.homeDir || "/home") + "/"); root.showOpenModal = true; openInput.forceActiveFocus(); } }
            Shortcut { sequence: "Ctrl+E"; onActivated: root.extractAll() }
            Shortcut {
                sequence: "Escape"
                onActivated: {
                    if (root.showPasswordModal) root.showPasswordModal = false;
                    else if (root.showOpenModal) root.showOpenModal = false;
                    else if (root.showCreateModal) root.showCreateModal = false;
                    else if (root.query) root.query = "";
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.hideInnerClose ? 0 : 1
                spacing: 0

                // Header Bar (§3.14, 52px)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    color: Theme.bg
                    z: 20

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 12
                        spacing: 8

                        VIcon { name: "archive"; size: 15; color: Theme.accent }

                        ColumnLayout {
                            spacing: 1
                            Layout.fillWidth: true
                            Text {
                                text: root.archiveName || "Archive"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(9, 13 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                elide: Text.ElideMiddle
                                Layout.fillWidth: true
                            }
                            Text {
                                visible: root.archivePath !== ""
                                text: root.allEntries.length + " Einträge  ·  " + root.formatSize(root.archiveSize)
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }

                        // Search box
                        Rectangle {
                            visible: root.archivePath !== ""
                            Layout.preferredWidth: 190
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSm
                            color: Theme.surface
                            border.color: searchIn.activeFocus ? Theme.accent : Theme.border
                            border.width: 1
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8; anchors.rightMargin: 8
                                spacing: 6
                                VIcon { name: "search"; size: 12; color: Theme.textDim }
                                TextInput {
                                    id: searchIn
                                    Layout.fillWidth: true
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    clip: true
                                    text: root.query
                                    onTextChanged: root.query = text
                                    Text {
                                        anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                        text: "Filtern …"
                                        color: Theme.textDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                        visible: searchIn.text.length === 0
                                    }
                                }
                            }
                        }

                        ToolBtn {
                            iconName: "open"; tip: "Archiv öffnen (Strg+O)"
                            onClicked: { root.openModalVal = root.archivePath || ((root.homeDir || "/home") + "/"); root.showOpenModal = true; openInput.forceActiveFocus(); }
                        }
                        ToolBtn {
                            iconName: "extractSel"; tip: "Auswahl entpacken"
                            enabledBtn: root.archivePath !== "" && root.selectedCount > 0 && !root.busy
                            onClicked: root.extractSelected()
                        }
                        ToolBtn {
                            iconName: "extract"; tip: "Alles entpacken (Strg+E)"
                            enabledBtn: root.archivePath !== "" && !root.busy
                            onClicked: root.extractAll()
                        }
                        ToolBtn {
                            iconName: "plus"; tip: "Neues Archiv erstellen"
                            onClicked: {
                                root.createSrcVal = (root.homeDir || "/home") + "/";
                                root.createDestVal = (root.homeDir || "/home") + "/archiv";
                                root.showCreateModal = true;
                                createSrcIn.forceActiveFocus();
                            }
                        }

                        Rectangle {
                            visible: !root.hideInnerClose
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            VIcon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Breadcrumb bar (when inside subfolder)
                Rectangle {
                    visible: root.archivePath !== "" && root.currentDir !== "" && root.query === ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    color: Theme.surface

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14; anchors.rightMargin: 14
                        spacing: 8
                        ToolBtn { iconName: "up"; tip: "Eine Ebene hoch"; onClicked: root.goUp() }
                        Text {
                            text: "/ " + root.currentDir
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                    }
                }

                Rectangle { visible: root.archivePath !== "" && root.currentDir !== "" && root.query === ""; Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Main content list
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: entryList
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 3
                        clip: true
                        visible: root.archivePath !== ""
                        model: root.visibleRows

                        delegate: Rectangle {
                            id: rowRect
                            required property var modelData
                            readonly property bool checked: Boolean(root.selectedMap[modelData.fullPath])
                            width: entryList.width
                            height: 36
                            radius: Theme.radiusSm
                            color: checked ? Theme.surfaceActive : (rMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.color: checked ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10; anchors.rightMargin: 12
                                spacing: 10

                                // Checkbox
                                Rectangle {
                                    Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                    radius: 4
                                    color: rowRect.checked ? Theme.accent : "transparent"
                                    border.color: rowRect.checked ? Theme.accent : Theme.textDim
                                    border.width: 1
                                    Text {
                                        visible: rowRect.checked
                                        anchors.centerIn: parent
                                        text: "✓"
                                        color: Theme.accentText
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleSelect(rowRect.modelData.fullPath)
                                    }
                                }

                                VIcon {
                                    name: rowRect.modelData.isDir ? "folder" : "file"
                                    size: 14
                                    color: rowRect.modelData.isDir ? Theme.accent : Theme.textMuted
                                }

                                Text {
                                    text: rowRect.modelData.name
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: rowRect.modelData.isDir ? "" : root.formatSize(rowRect.modelData.size)
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    Layout.preferredWidth: 82
                                    horizontalAlignment: Text.AlignRight
                                }

                                Text {
                                    text: root.fileExt(rowRect.modelData.name, rowRect.modelData.isDir)
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    Layout.preferredWidth: 64
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            MouseArea {
                                id: rMa
                                anchors.fill: parent
                                anchors.leftMargin: 32
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleSelect(rowRect.modelData.fullPath)
                                onDoubleClicked: root.openEntry(rowRect.modelData)
                            }
                        }
                    }

                    // Loading state
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: root.archivePath !== "" && root.busy
                        spacing: 8
                        VIcon { Layout.alignment: Qt.AlignHCenter; name: "archive"; size: 32; color: Theme.accent }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Lese Archiv …"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(10, 14 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Bei großen .tar.gz-Archiven kann das einen Moment dauern."
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        }
                    }

                    // Persistent error state (never disappears before you can read it)
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.min(540, parent.width - 64)
                        visible: !root.busy && root.errorText !== "" && root.allEntries.length === 0
                        spacing: 8
                        VIcon { Layout.alignment: Qt.AlignHCenter; name: "close"; size: 28; color: Theme.danger }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Archiv konnte nicht geöffnet werden"
                            color: Theme.danger
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(10, 14 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WrapAnywhere
                            text: root.errorText
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        }
                    }

                    // Empty state
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: root.archivePath === "" && !root.busy && root.errorText === ""
                        spacing: 10
                        VIcon { Layout.alignment: Qt.AlignHCenter; name: "archive"; size: 36; color: Theme.textDim }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Kein Archiv geöffnet"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(10, 14 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Öffne .zip, .tar.zst, .tar.gz, .7z oder .rar — per Strg+O oder aus Dateien"
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        }
                    }

                    // Toast pill
                    Rectangle {
                        visible: root.toastText !== ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        height: 30; width: toastLbl.implicitWidth + 24; radius: height / 2
                        color: Theme.bg; border.color: Theme.accent; border.width: 1
                        Text { id: toastLbl; anchors.centerIn: parent; text: root.toastText; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                    }

                    // Password Modal (in-memory only!)
                    Rectangle {
                        visible: root.showPasswordModal
                        anchors.fill: parent
                        color: "#99000000"
                        MouseArea { anchors.fill: parent; onClicked: root.showPasswordModal = false }

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(430, parent.width - 40)
                            height: root.passwordError ? 176 : 154
                            radius: Theme.radiusMd
                            color: Theme.bg; border.color: Theme.border; border.width: 1

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 18; spacing: 10
                                RowLayout {
                                    spacing: 8
                                    VIcon { name: "lock"; size: 15; color: Theme.gold }
                                    Text { text: "Passwortgeschütztes Archiv"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(10, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                }
                                Text {
                                    visible: root.passwordError !== ""
                                    text: root.passwordError
                                    color: Theme.danger
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.accent; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                                        TextInput {
                                            id: pwInput
                                            Layout.fillWidth: true
                                            echoMode: root.showPasswordText ? TextInput.Normal : TextInput.Password
                                            color: Theme.text
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                            text: root.passwordInputVal
                                            onTextChanged: root.passwordInputVal = text
                                            Keys.onReturnPressed: root.submitPassword()
                                            Keys.onEscapePressed: root.showPasswordModal = false
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 22; Layout.preferredWidth: pwTogLbl.implicitWidth + 10; radius: 4
                                            color: Theme.bg
                                            Text { id: pwTogLbl; anchors.centerIn: parent; text: root.showPasswordText ? "Verbergen" : "Zeigen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPasswordText = !root.showPasswordText }
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 88; radius: Theme.radiusSm
                                        color: Theme.surface; border.color: Theme.border; border.width: 1
                                        Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPasswordModal = false }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 96; radius: Theme.radiusSm
                                        color: Theme.accent
                                        Text { anchors.centerIn: parent; text: "Entsperren"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.submitPassword() }
                                    }
                                }
                            }
                        }
                    }

                    // Open Archive Modal
                    Rectangle {
                        visible: root.showOpenModal
                        anchors.fill: parent
                        color: "#99000000"
                        MouseArea { anchors.fill: parent; onClicked: root.showOpenModal = false }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(520, parent.width - 40); height: 124
                            radius: Theme.radiusMd; color: Theme.bg; border.color: Theme.border; border.width: 1
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 16; spacing: 10
                                Text { text: "Archiv öffnen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(10, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.accent; border.width: 1
                                    TextInput {
                                        id: openInput; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter; color: Theme.text
                                        font.family: Theme.fontMono; font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                        text: root.openModalVal; onTextChanged: root.openModalVal = text
                                        Keys.onReturnPressed: { root.showOpenModal = false; root.openArchive(root.openModalVal.trim(), ""); }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; Item { Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 88; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                        Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showOpenModal = false }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 88; radius: Theme.radiusSm; color: Theme.accent
                                        Text { anchors.centerIn: parent; text: "Öffnen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.showOpenModal = false; root.openArchive(root.openModalVal.trim(), ""); } }
                                    }
                                }
                            }
                        }
                    }

                    // Create Archive Modal
                    Rectangle {
                        visible: root.showCreateModal
                        anchors.fill: parent
                        color: "#99000000"
                        MouseArea { anchors.fill: parent; onClicked: root.showCreateModal = false }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(540, parent.width - 40); height: 224
                            radius: Theme.radiusMd; color: Theme.bg; border.color: Theme.border; border.width: 1
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 16; spacing: 8
                                Text { text: "Neues Archiv erstellen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(10, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                Text { text: "Quelle (Datei oder Ordner)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 32; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.border; border.width: 1
                                    TextInput { id: createSrcIn; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); text: root.createSrcVal; onTextChanged: root.createSrcVal = text }
                                }
                                Text { text: "Ziel-Archiv (ohne Endung)"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 32; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.border; border.width: 1
                                    TextInput { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); text: root.createDestVal; onTextChanged: root.createDestVal = text }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Repeater {
                                        model: ["tar.zst", "zip"]
                                        Rectangle {
                                            required property string modelData
                                            Layout.preferredHeight: 26; Layout.preferredWidth: 74; radius: Theme.radiusSm
                                            color: root.createFmt === modelData ? Theme.accentSoft : Theme.surface
                                            border.color: root.createFmt === modelData ? Theme.accent : Theme.borderSubtle; border.width: 1
                                            Text { anchors.centerIn: parent; text: "." + parent.modelData; color: root.createFmt === parent.modelData ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.createFmt = parent.modelData }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 88; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                                        Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showCreateModal = false }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 28; Layout.preferredWidth: 96; radius: Theme.radiusSm; color: Theme.accent
                                        Text { anchors.centerIn: parent; text: "Erstellen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.showCreateModal = false;
                                                root.runHelper({ op: "create", src: root.createSrcVal.trim(), dest: root.createDestVal.trim(), format: root.createFmt });
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom Status Bar (26px)
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 26; color: Theme.bg
                    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.borderSubtle }
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 14
                        Text {
                            text: root.busy ? "Arbeite …" : (root.selectedCount > 0 ? (root.selectedCount + " ausgewählt") : (root.visibleRows.length + " angezeigt"))
                            color: root.busy ? Theme.accent : Theme.textDim
                            font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: root.backendName !== ""
                            text: root.backendName
                            color: Theme.textDim
                            font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                    }
                }
            }
        }
    }
}
