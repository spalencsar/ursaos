// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Editor — lightweight Taiga text & Markdown editor (Quickshell FloatingWindow).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: root

    // Tab model: [{ path, name, content, savedContent, dirty }]
    property var tabs: []
    property int activeTab: -1
    property bool suppressTextSync: false

    property string windowMode: "tiling"
    property bool hyprbarsInstalled: false
    property bool wordWrap: true
    property bool showPreview: false
    property bool showFind: false
    property bool showPathModal: false
    property string pathModalMode: "open" // "open" | "save"
    property string pathModalValue: ""
    property string browserDir: ""
    property string browserParent: ""
    property var browserEntries: []
    property bool browserShowHidden: false
    property string browserPendingDir: ""
    property int editorFontDelta: 0
    readonly property int editorFontSize: Math.max(9, 12 + Theme.fontOffset + root.editorFontDelta)
    property string findQuery: ""
    property string replaceText: ""
    property string toastText: ""

    property string pendingLoadPath: ""
    property int pendingLoadIndex: -1
    property string pendingSavePath: ""
    property string pendingSaveContent: ""
    property int pendingSaveIndex: -1
    property string homeDir: ""
    property bool showContextMenu: false
    property real contextMenuX: 0
    property real contextMenuY: 0
    property int pendingPasteStart: 0
    property int pendingPasteEnd: 0

    readonly property bool hideInnerClose: root.windowMode === "floating" && root.hyprbarsInstalled
    readonly property var currentTab: (activeTab >= 0 && activeTab < tabs.length) ? tabs[activeTab] : null
    readonly property string currentPath: currentTab ? (currentTab.path || "") : ""
    readonly property string currentName: currentTab ? (currentTab.name || "Unbenannt") : "Unbenannt"
    readonly property bool currentDirty: currentTab ? Boolean(currentTab.dirty) : false
    readonly property string currentMode: root.detectMode(root.currentPath)

    readonly property int matchCount: {
        var q = root.findQuery;
        if (!q || !editor) return 0;
        var txt = editor.text;
        var lowT = txt.toLowerCase();
        var lowQ = q.toLowerCase();
        var idx = 0, c = 0;
        while ((idx = lowT.indexOf(lowQ, idx)) !== -1) {
            c++;
            idx += lowQ.length;
        }
        return c;
    }

    function detectMode(p) {
        if (!p) return "Text";
        var m = p.toLowerCase();
        if (m.endsWith(".md") || m.endsWith(".markdown")) return "Markdown";
        if (m.endsWith(".lua")) return "Lua";
        if (m.endsWith(".json") || m.endsWith(".jsonc")) return "JSON";
        if (m.endsWith(".toml")) return "TOML";
        if (m.endsWith(".yaml") || m.endsWith(".yml")) return "YAML";
        if (m.endsWith(".sh") || m.endsWith(".bash") || m.endsWith(".fish")) return "Shell";
        if (m.endsWith(".py")) return "Python";
        if (m.endsWith(".qml")) return "QML";
        if (m.endsWith(".conf") || m.endsWith(".ini")) return "Config";
        if (m.endsWith(".xml") || m.endsWith(".html")) return "Markup";
        return "Text";
    }

    function basename(p) {
        if (!p) return "Unbenannt";
        var parts = p.split("/");
        return parts[parts.length - 1] || p;
    }

    function showToast(msg) {
        root.toastText = msg;
        toastTimer.restart();
    }

    function copySelection() {
        var sel = editor.selectedText;
        if (!sel) return;
        Quickshell.execDetached(["wl-copy", "--", sel]);
        root.showToast("Kopiert");
    }

    function cutSelection() {
        var sel = editor.selectedText;
        if (!sel) return;
        var s = editor.selectionStart;
        var e = editor.selectionEnd;
        Quickshell.execDetached(["wl-copy", "--", sel]);
        editor.remove(s, e);
        editor.cursorPosition = s;
        root.showToast("Ausgeschnitten");
    }

    function pasteClipboard() {
        if (pasteProc.running) return;
        root.pendingPasteStart = editor.selectionStart;
        root.pendingPasteEnd = editor.selectionEnd;
        pasteProc.running = true;
    }

    function syncEditorFromTab() {
        root.suppressTextSync = true;
        editor.text = root.currentTab ? (root.currentTab.content || "") : "";
        editor.cursorPosition = 0;
        root.suppressTextSync = false;
    }

    function updateTab(idx, patch) {
        if (idx < 0 || idx >= root.tabs.length) return;
        var next = root.tabs.slice();
        var obj = Object.assign({}, next[idx], patch);
        next[idx] = obj;
        root.tabs = next;
    }

    function newTab(path, content) {
        var p = path || "";
        var txt = content || "";
        var next = root.tabs.slice();
        next.push({
            path: p,
            name: basename(p),
            content: txt,
            savedContent: txt,
            dirty: false
        });
        root.tabs = next;
        root.activeTab = next.length - 1;
        root.syncEditorFromTab();
        if (detectMode(p) === "Markdown" && txt.length > 0) root.showPreview = true;
        editor.forceActiveFocus();
    }

    function selectTab(idx) {
        if (idx < 0 || idx >= root.tabs.length) return;
        root.activeTab = idx;
        root.syncEditorFromTab();
        editor.forceActiveFocus();
    }

    function closeTab(idx) {
        if (idx < 0 || idx >= root.tabs.length) return;
        var next = root.tabs.slice();
        next.splice(idx, 1);
        if (next.length === 0) {
            root.tabs = [{ path: "", name: "Unbenannt", content: "", savedContent: "", dirty: false }];
            root.activeTab = 0;
        } else {
            root.tabs = next;
            if (root.activeTab >= next.length) root.activeTab = next.length - 1;
            else if (idx < root.activeTab) root.activeTab -= 1;
        }
        root.syncEditorFromTab();
        editor.forceActiveFocus();
    }

    function formatSize(bytes) {
        if (bytes < 1024) return bytes + " B";
        if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB";
        return (bytes / (1024 * 1024)).toFixed(1) + " MB";
    }

    function browseTo(dir) {
        var target = (dir || "").trim();
        if (!target) target = root.homeDir || "/home";
        root.browserPendingDir = target;
        listDirProc.running = false;
        listDirProc.running = true;
    }

    function openPathModal(mode) {
        root.pathModalMode = mode;
        var startDir = root.homeDir || "/home";
        if (root.currentPath) {
            var slash = root.currentPath.lastIndexOf("/");
            if (slash > 0) startDir = root.currentPath.substring(0, slash);
        }
        if (mode === "save") {
            root.pathModalValue = root.currentPath ? root.basename(root.currentPath) : "Unbenannt.md";
        } else {
            root.pathModalValue = "";
        }
        root.showPathModal = true;
        root.browseTo(startDir);
        if (mode === "save") pathInput.forceActiveFocus();
    }

    function submitPathModal() {
        var raw = root.pathModalValue.trim();
        if (!raw) return;
        var p = raw.startsWith("/") ? raw : ((root.browserDir || root.homeDir || "/home").replace(/\/+$/, "") + "/" + raw);
        root.showPathModal = false;
        if (root.pathModalMode === "save") {
            root.saveToPath(p);
        } else {
            root.loadFileIntoNewTab(p);
        }
    }

    function loadFileIntoNewTab(p) {
        for (var i = 0; i < root.tabs.length; i++) {
            if (root.tabs[i].path === p) {
                root.selectTab(i);
                return;
            }
        }
        root.pendingLoadPath = p;
        root.pendingLoadIndex = -1;
        loadProc.running = false;
        loadProc.running = true;
    }

    function saveCurrent() {
        if (!root.currentTab) return;
        if (!root.currentPath) {
            root.openPathModal("save");
            return;
        }
        root.saveToPath(root.currentPath);
    }

    function saveToPath(p) {
        if (!root.currentTab) return;
        root.pendingSavePath = p;
        root.pendingSaveContent = editor.text;
        root.pendingSaveIndex = root.activeTab;
        saveProc.running = false;
        saveProc.running = true;
    }

    function findNext(backwards) {
        var q = root.findQuery;
        if (!q) return;
        var lowT = editor.text.toLowerCase();
        var lowQ = q.toLowerCase();
        var pos = -1;
        if (backwards) {
            var from = Math.max(0, editor.selectionStart - 1);
            pos = lowT.lastIndexOf(lowQ, from);
            if (pos === -1) pos = lowT.lastIndexOf(lowQ);
        } else {
            pos = lowT.indexOf(lowQ, editor.selectionEnd);
            if (pos === -1) pos = lowT.indexOf(lowQ, 0);
        }
        if (pos !== -1) {
            editor.select(pos, pos + q.length);
            editor.forceActiveFocus();
        }
    }

    function replaceOne() {
        var q = root.findQuery;
        if (!q) return;
        if (editor.selectedText.toLowerCase() === q.toLowerCase()) {
            var start = editor.selectionStart;
            editor.remove(start, editor.selectionEnd);
            editor.insert(start, root.replaceText);
            editor.select(start, start + root.replaceText.length);
            root.findNext(false);
        } else {
            root.findNext(false);
        }
    }

    function replaceAll() {
        var q = root.findQuery;
        if (!q) return;
        var re = new RegExp(q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "gi");
        var count = root.matchCount;
        if (count === 0) return;
        var cur = editor.cursorPosition;
        editor.text = editor.text.replace(re, root.replaceText);
        editor.cursorPosition = Math.min(cur, editor.text.length);
        root.showToast(count + " Ersetzungen durchgeführt");
    }

    // Inline crisp vector icons (§3.14)
    component VIcon: Canvas {
        property string name: ""
        property color color: Theme.textMuted
        property real size: 15
        width: size
        height: size
        onNameChanged: requestPaint()
        onColorChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = color;
            ctx.fillStyle = color;
            ctx.lineWidth = 1.6;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            var u = width / 16;
            ctx.beginPath();
            if (name === "edit") {
                ctx.moveTo(10.5 * u, 2.5 * u); ctx.lineTo(13.5 * u, 5.5 * u);
                ctx.lineTo(6 * u, 13 * u); ctx.lineTo(2.5 * u, 13.5 * u);
                ctx.lineTo(3 * u, 10 * u); ctx.closePath();
            } else if (name === "save") {
                ctx.roundedRect(2.5 * u, 2.5 * u, 11 * u, 11 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(5 * u, 2.5 * u); ctx.lineTo(5 * u, 6.2 * u); ctx.lineTo(10.5 * u, 6.2 * u); ctx.lineTo(10.5 * u, 2.5 * u);
                ctx.moveTo(5 * u, 13.5 * u); ctx.lineTo(5 * u, 9.2 * u); ctx.lineTo(11 * u, 9.2 * u); ctx.lineTo(11 * u, 13.5 * u);
            } else if (name === "open") {
                ctx.moveTo(2 * u, 5 * u); ctx.lineTo(6 * u, 5 * u); ctx.lineTo(7.5 * u, 6.8 * u);
                ctx.lineTo(14 * u, 6.8 * u); ctx.lineTo(13.2 * u, 13 * u); ctx.lineTo(2.8 * u, 13 * u); ctx.closePath();
            } else if (name === "search") {
                ctx.arc(7 * u, 7 * u, 4.3 * u, 0, Math.PI * 2);
                ctx.moveTo(10.3 * u, 10.3 * u); ctx.lineTo(13.5 * u, 13.5 * u);
            } else if (name === "wrap") {
                ctx.moveTo(2.5 * u, 4 * u); ctx.lineTo(13.5 * u, 4 * u);
                ctx.moveTo(2.5 * u, 8 * u); ctx.lineTo(11.5 * u, 8 * u);
                ctx.arc(11.5 * u, 10.2 * u, 2.2 * u, -Math.PI / 2, Math.PI / 2);
                ctx.lineTo(6 * u, 12.4 * u);
                ctx.moveTo(7.6 * u, 10.8 * u); ctx.lineTo(5.8 * u, 12.4 * u); ctx.lineTo(7.6 * u, 14 * u);
            } else if (name === "preview") {
                ctx.roundedRect(2 * u, 3 * u, 12 * u, 10 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(8 * u, 3 * u); ctx.lineTo(8 * u, 13 * u);
                ctx.moveTo(4 * u, 6.5 * u); ctx.lineTo(6.3 * u, 6.5 * u);
                ctx.moveTo(4 * u, 9.5 * u); ctx.lineTo(6.3 * u, 9.5 * u);
                ctx.moveTo(9.8 * u, 6.5 * u); ctx.lineTo(12.2 * u, 6.5 * u);
            } else if (name === "plus") {
                ctx.moveTo(8 * u, 3.2 * u); ctx.lineTo(8 * u, 12.8 * u);
                ctx.moveTo(3.2 * u, 8 * u); ctx.lineTo(12.8 * u, 8 * u);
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

        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        radius: Theme.radiusSm
        opacity: enabledBtn ? 1.0 : 0.4
        z: tipShown ? 50 : 1
        color: active ? Theme.accentSoft : (tMa.containsMouse && enabledBtn ? Theme.surfaceHover : "transparent")
        border.color: active ? Theme.accent : "transparent"
        border.width: active ? 1 : 0

        VIcon {
            anchors.centerIn: parent
            name: tb.iconName
            size: 14
            color: tb.active ? Theme.accent : Theme.textMuted
        }

        Timer {
            id: tipTimer
            interval: 320
            repeat: false
            onTriggered: tb.tipShown = tMa.containsMouse && tb.tip !== ""
        }

        MouseArea {
            id: tMa
            anchors.fill: parent
            hoverEnabled: true
            enabled: tb.enabledBtn
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: if (tb.tip !== "") tipTimer.restart()
            onExited: { tipTimer.stop(); tb.tipShown = false; }
            onClicked: { tipTimer.stop(); tb.tipShown = false; tb.clicked(); }
        }

        Rectangle {
            visible: tb.tipShown && tb.tip !== ""
            y: tb.height + 6
            x: Math.min(Math.max(tb.width / 2 - width / 2, -tb.x + 8), (tb.parent ? tb.parent.width - tb.x - width - 8 : 0))
            height: 24
            width: tipLbl.implicitWidth + 16
            radius: Theme.radiusSm
            color: Theme.bg
            border.color: Theme.border
            border.width: 1
            Text {
                id: tipLbl
                anchors.centerIn: parent
                text: tb.tip
                color: Theme.text
                font.family: Theme.fontSans
                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
            }
        }
    }

    // Safe directory listing for native Open / Save-As file browser
    Process {
        id: listDirProc
        command: [
            "python3", "-c",
            "import json, os, sys\n" +
            "d = os.path.expanduser(sys.argv[1] or '~')\n" +
            "show_hidden = sys.argv[2] == '1'\n" +
            "if not os.path.isdir(d):\n" +
            "    d = os.path.expanduser('~')\n" +
            "d = os.path.abspath(d)\n" +
            "parent = os.path.dirname(d)\n" +
            "entries = []\n" +
            "try:\n" +
            "    for name in os.listdir(d):\n" +
            "        if not show_hidden and name.startswith('.'):\n" +
            "            continue\n" +
            "        full = os.path.join(d, name)\n" +
            "        try:\n" +
            "            is_dir = os.path.isdir(full)\n" +
            "            sz = 0 if is_dir else os.path.getsize(full)\n" +
            "        except OSError:\n" +
            "            continue\n" +
            "        entries.append({'name': name, 'path': full, 'isDir': is_dir, 'size': sz})\n" +
            "except OSError:\n" +
            "    pass\n" +
            "entries.sort(key=lambda e: (0 if e['isDir'] else 1, e['name'].lower()))\n" +
            "print(json.dumps({'dir': d, 'parent': parent, 'entries': entries}))\n",
            root.browserPendingDir || root.homeDir || "/home",
            root.browserShowHidden ? "1" : "0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = JSON.parse((this.text || "").trim() || "{}");
                    root.browserDir = res.dir || "";
                    root.browserParent = res.parent || "";
                    root.browserEntries = res.entries || [];
                } catch (e) {}
            }
        }
    }

    // Wayland clipboard paste helper (reliable inside Quickshell FloatingWindow)
    Process {
        id: pasteProc
        command: ["wl-paste", "--no-newline"]
        stdout: StdioCollector {
            onStreamFinished: {
                var txt = this.text || "";
                if (!txt) return;
                var s = Math.min(root.pendingPasteStart, editor.text.length);
                var e = Math.min(root.pendingPasteEnd, editor.text.length);
                if (e > s) editor.remove(s, e);
                editor.insert(s, txt);
                editor.cursorPosition = s + txt.length;
                editor.forceActiveFocus();
            }
        }
    }

    // Theme + initial env sync
    Process {
        id: themeProc
        command: [
            "python3", "-c",
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "out = {'home': home, 'initFile': os.environ.get('URSAOS_EDIT_FILE', '').strip()}\n" +
            "for k, p in [('theme', '/.config/ursaos/theme.json'), ('hypr', '/.config/ursaos/hypr-settings.json')]:\n" +
            "    try:\n" +
            "        with open(home + p) as f: out[k] = json.load(f)\n" +
            "    except Exception:\n" +
            "        out[k] = {}\n" +
            "out['hyprbars'] = os.path.exists('/usr/lib/libhyprbars.so')\n" +
            "print(json.dumps(out))\n"
        ]
        property bool initialized: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.home) root.homeDir = d.home;
                    var t = d.theme || {};
                    if (t.theme) Theme.applyPalette(t.theme);
                    if (t.fontSans) Theme.fontSans = t.fontSans;
                    if (t.fontMono) Theme.fontMono = t.fontMono;
                    if (typeof t.fontOffset === "number") Theme.fontOffset = t.fontOffset;
                    if (typeof t.cornerRadius === "number") Theme.cornerRadius = t.cornerRadius;
                    var h = d.hypr || {};
                    if (h.windowMode) root.windowMode = h.windowMode;
                    root.hyprbarsInstalled = Boolean(d.hyprbars);

                    if (!themeProc.initialized) {
                        themeProc.initialized = true;
                        if (d.initFile) {
                            root.loadFileIntoNewTab(d.initFile);
                        } else {
                            root.newTab("", "");
                        }
                    }
                } catch (e) {}
            }
        }
    }

    // Safe UTF-8 file read
    Process {
        id: loadProc
        command: [
            "python3", "-c",
            "import json, os, sys\n" +
            "p = sys.argv[1]\n" +
            "if not os.path.exists(p):\n" +
            "    print(json.dumps({'ok': True, 'path': p, 'content': '', 'created': True}))\n" +
            "    sys.exit(0)\n" +
            "try:\n" +
            "    with open(p, 'r', encoding='utf-8', errors='replace') as f:\n" +
            "        print(json.dumps({'ok': True, 'path': p, 'content': f.read(), 'created': False}))\n" +
            "except Exception as e:\n" +
            "    print(json.dumps({'ok': False, 'error': str(e)}))\n",
            root.pendingLoadPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        root.newTab(d.path, d.content || "");
                        if (d.created) root.showToast("Neue Datei: " + root.basename(d.path));
                    } else {
                        root.showToast("Fehler beim Öffnen: " + (d.error || "unbekannt"));
                        if (root.tabs.length === 0) root.newTab("", "");
                    }
                } catch (e) {
                    if (root.tabs.length === 0) root.newTab("", "");
                }
            }
        }
    }

    // Safe UTF-8 atomic-ish file save (stdin carries content)
    Process {
        id: saveProc
        command: [
            "python3", "-c",
            "import json, os, sys\n" +
            "p, content = sys.argv[1], sys.argv[2]\n" +
            "try:\n" +
            "    d = os.path.dirname(p)\n" +
            "    if d: os.makedirs(d, exist_ok=True)\n" +
            "    with open(p, 'w', encoding='utf-8') as f:\n" +
            "        f.write(content)\n" +
            "    print(json.dumps({'ok': True, 'path': p}))\n" +
            "except Exception as e:\n" +
            "    print(json.dumps({'ok': False, 'error': str(e)}))\n",
            root.pendingSavePath,
            root.pendingSaveContent
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        root.updateTab(root.pendingSaveIndex, {
                            path: root.pendingSavePath,
                            name: root.basename(root.pendingSavePath),
                            content: root.pendingSaveContent,
                            savedContent: root.pendingSaveContent,
                            dirty: false
                        });
                        root.showToast("Gespeichert: " + root.basename(root.pendingSavePath));
                    } else {
                        root.showToast("Speichern fehlgeschlagen: " + (d.error || ""));
                    }
                } catch (e) {
                    root.showToast("Speichern fehlgeschlagen");
                }
            }
        }
    }

    Timer {
        id: toastTimer
        interval: 2200
        repeat: false
        onTriggered: root.toastText = ""
    }

    Timer {
        id: themePollTimer
        interval: 4000
        running: true
        repeat: true
        onTriggered: if (!themeProc.running) themeProc.running = true
    }

    Component.onCompleted: {
        themeProc.running = true;
    }

    FloatingWindow {
        id: editWin
        title: (root.currentDirty ? "● " : "") + root.currentName + " — Editor"
        implicitWidth: 980
        implicitHeight: 660
        minimumSize: Qt.size(560, 380)
        color: Theme.bgGlass

        onClosed: Qt.quit()

        Rectangle {
            id: card
            anchors.fill: parent
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: root.hideInnerClose ? 0 : 1
            clip: true

            // Global shortcuts
            Shortcut { sequence: "Ctrl+S"; onActivated: root.saveCurrent() }
            Shortcut { sequence: "Ctrl+Shift+S"; onActivated: root.openPathModal("save") }
            Shortcut { sequence: "Ctrl+O"; onActivated: root.openPathModal("open") }
            Shortcut { sequence: "Ctrl+N"; onActivated: root.newTab("", "") }
            Shortcut { sequence: "Ctrl+W"; onActivated: root.closeTab(root.activeTab) }
            Shortcut { sequence: "Ctrl+F"; onActivated: { root.showFind = true; findInput.forceActiveFocus(); } }
            Shortcut { sequence: "Ctrl+H"; onActivated: { root.showFind = true; replaceInput.forceActiveFocus(); } }
            Shortcut { sequence: "Ctrl+P"; onActivated: root.showPreview = !root.showPreview }
            Shortcut { sequence: "Ctrl++"; onActivated: root.editorFontDelta = Math.min(12, root.editorFontDelta + 1) }
            Shortcut { sequence: "Ctrl+="; onActivated: root.editorFontDelta = Math.min(12, root.editorFontDelta + 1) }
            Shortcut { sequence: "Ctrl+-"; onActivated: root.editorFontDelta = Math.max(-4, root.editorFontDelta - 1) }
            Shortcut { sequence: "Ctrl+0"; onActivated: root.editorFontDelta = 0 }
            Shortcut { sequence: "Ctrl+Tab"; onActivated: if (root.tabs.length > 1) root.selectTab((root.activeTab + 1) % root.tabs.length) }
            Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: if (root.tabs.length > 1) root.selectTab((root.activeTab - 1 + root.tabs.length) % root.tabs.length) }
            Shortcut {
                sequence: "Escape"
                onActivated: {
                    if (root.showContextMenu) { root.showContextMenu = false; editor.forceActiveFocus(); }
                    else if (root.showPathModal) { root.showPathModal = false; editor.forceActiveFocus(); }
                    else if (root.showFind) { root.showFind = false; editor.forceActiveFocus(); }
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
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 6

                        VIcon { name: "edit"; size: 15; color: Theme.accent }

                        // Scrollable Tabs
                        Flickable {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            contentWidth: tabRow.implicitWidth
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            RowLayout {
                                id: tabRow
                                height: parent.height
                                spacing: 4

                                Repeater {
                                    model: root.tabs
                                    Rectangle {
                                        id: tabPill
                                        required property var modelData
                                        required property int index
                                        readonly property bool isActive: index === root.activeTab
                                        Layout.preferredHeight: 30
                                        Layout.preferredWidth: tabInner.implicitWidth + 18
                                        radius: Theme.radiusSm
                                        color: isActive ? Theme.surfaceActive : (tabMa.containsMouse ? Theme.surfaceHover : "transparent")
                                        border.color: isActive ? Theme.border : "transparent"
                                        border.width: isActive ? 1 : 0

                                        MouseArea {
                                            id: tabMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.selectTab(tabPill.index)
                                        }

                                        RowLayout {
                                            id: tabInner
                                            anchors.centerIn: parent
                                            spacing: 6

                                            Rectangle {
                                                visible: Boolean(tabPill.modelData.dirty)
                                                width: 6; height: 6; radius: 3
                                                color: Theme.gold
                                            }
                                            Text {
                                                text: tabPill.modelData.name || "Unbenannt"
                                                color: tabPill.isActive ? Theme.text : Theme.textMuted
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                font.weight: tabPill.isActive ? Font.DemiBold : Font.Normal
                                            }
                                            Rectangle {
                                                width: 16; height: 16; radius: 8
                                                color: tabCloseMa.containsMouse ? Theme.surface : "transparent"
                                                VIcon { anchors.centerIn: parent; name: "close"; size: 9; color: Theme.textDim }
                                                MouseArea {
                                                    id: tabCloseMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.closeTab(tabPill.index)
                                                }
                                            }
                                        }
                                    }
                                }

                                ToolBtn { iconName: "plus"; tip: "Neuer Tab (Strg+N)"; onClicked: root.newTab("", "") }
                            }
                        }

                        ToolBtn { iconName: "open"; tip: "Datei öffnen (Strg+O)"; onClicked: root.openPathModal("open") }
                        ToolBtn { iconName: "save"; tip: "Speichern (Strg+S)"; active: root.currentDirty; onClicked: root.saveCurrent() }
                        ToolBtn { iconName: "search"; tip: "Suchen & Ersetzen (Strg+F)"; active: root.showFind; onClicked: { root.showFind = !root.showFind; if (root.showFind) findInput.forceActiveFocus(); } }
                        ToolBtn { iconName: "wrap"; tip: root.wordWrap ? "Zeilenumbruch aus" : "Zeilenumbruch an"; active: root.wordWrap; onClicked: root.wordWrap = !root.wordWrap }
                        ToolBtn { iconName: "preview"; tip: "Markdown-Vorschau (Strg+P)"; active: root.showPreview; onClicked: root.showPreview = !root.showPreview }

                        // Font size controls (Strg+- / Strg+0 / Strg++)
                        Rectangle {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: fontCtrlRow.implicitWidth + 6
                            radius: Theme.radiusSm
                            color: Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                id: fontCtrlRow
                                anchors.centerIn: parent
                                spacing: 2

                                Rectangle {
                                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: Theme.radiusSm
                                    color: fDecMa.containsMouse ? Theme.surfaceHover : "transparent"
                                    Text { anchors.centerIn: parent; text: "−"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    MouseArea {
                                        id: fDecMa
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.editorFontDelta = Math.max(-4, root.editorFontDelta - 1)
                                    }
                                }

                                Text {
                                    text: root.editorFontSize + "px"
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    Layout.leftMargin: 2; Layout.rightMargin: 2
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.editorFontDelta = 0
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: Theme.radiusSm
                                    color: fIncMa.containsMouse ? Theme.surfaceHover : "transparent"
                                    Text { anchors.centerIn: parent; text: "+"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    MouseArea {
                                        id: fIncMa
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.editorFontDelta = Math.min(12, root.editorFontDelta + 1)
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: !root.hideInnerClose
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            VIcon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.quit()
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Optional Find & Replace bar
                Rectangle {
                    visible: root.showFind
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    color: Theme.surface

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 200
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSm
                            color: Theme.bg
                            border.color: findInput.activeFocus ? Theme.accent : Theme.border
                            border.width: 1
                            TextInput {
                                id: findInput
                                anchors.fill: parent
                                anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                clip: true
                                text: root.findQuery
                                onTextChanged: root.findQuery = text
                                Keys.onReturnPressed: root.findNext(false)
                                Text {
                                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                    text: "Suchen …"
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    visible: findInput.text.length === 0
                                }
                            }
                        }

                        Text {
                            visible: root.findQuery.length > 0
                            text: root.matchCount + "×"
                            color: root.matchCount > 0 ? Theme.accent : Theme.danger
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }

                        Rectangle {
                            Layout.preferredWidth: 180
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSm
                            color: Theme.bg
                            border.color: replaceInput.activeFocus ? Theme.accent : Theme.border
                            border.width: 1
                            TextInput {
                                id: replaceInput
                                anchors.fill: parent
                                anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                clip: true
                                text: root.replaceText
                                onTextChanged: root.replaceText = text
                                Keys.onReturnPressed: root.replaceOne()
                                Text {
                                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                    text: "Ersetzen durch …"
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    visible: replaceInput.text.length === 0
                                }
                            }
                        }

                        Repeater {
                            model: [
                                { id: "next", label: "Weiter" },
                                { id: "prev", label: "Zurück" },
                                { id: "one", label: "Ersetzen" },
                                { id: "all", label: "Alle" }
                            ]
                            Rectangle {
                                required property var modelData
                                Layout.preferredHeight: 26
                                Layout.preferredWidth: fBtnLbl.implicitWidth + 16
                                radius: Theme.radiusSm
                                color: fBtnMa.containsMouse ? Theme.surfaceHover : Theme.bg
                                border.color: Theme.border
                                border.width: 1
                                Text {
                                    id: fBtnLbl
                                    anchors.centerIn: parent
                                    text: parent.modelData.label
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                                MouseArea {
                                    id: fBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var k = parent.modelData.id;
                                        if (k === "next") root.findNext(false);
                                        else if (k === "prev") root.findNext(true);
                                        else if (k === "one") root.replaceOne();
                                        else if (k === "all") root.replaceAll();
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        ToolBtn { iconName: "close"; tip: "Schließen (Esc)"; onClicked: { root.showFind = false; editor.forceActiveFocus(); } }
                    }
                }

                Rectangle { visible: root.showFind; Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Editor + Optional Markdown Preview Split
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0

                        // Code / Text Editor Pane
                        Flickable {
                            id: editorFlick
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: root.wordWrap ? width : Math.max(width, gutterCol.width + editor.contentWidth + 32)
                            contentHeight: Math.max(height, editor.contentHeight + 36)
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Row {
                                width: editorFlick.contentWidth
                                height: editorFlick.contentHeight

                                // Line number gutter
                                Rectangle {
                                    id: gutterCol
                                    width: Math.max(44, String(Math.max(1, editor.lineCount)).length * 9 + 20)
                                    height: Math.max(editorFlick.height, editor.contentHeight + 36)
                                    color: Theme.bg

                                    Text {
                                        anchors.top: parent.top
                                        anchors.topMargin: 16
                                        anchors.right: parent.right
                                        anchors.rightMargin: 10
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: root.editorFontSize
                                        horizontalAlignment: Text.AlignRight
                                        text: {
                                            var n = Math.max(1, editor.lineCount);
                                            var arr = [];
                                            for (var i = 1; i <= n; i++) arr.push(i);
                                            return arr.join("\n");
                                        }
                                    }

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.right: parent.right
                                        width: 1
                                        color: Theme.borderSubtle
                                    }
                                }

                                Item {
                                    width: editorFlick.contentWidth - gutterCol.width
                                    height: Math.max(editorFlick.height, editor.contentHeight + 36)

                                    TextEdit {
                                        id: editor
                                        anchors.fill: parent
                                        textFormat: TextEdit.PlainText
                                        leftPadding: 16
                                        rightPadding: 16
                                        topPadding: 16
                                        bottomPadding: 20
                                        color: Theme.text
                                        selectionColor: Theme.accentSoft
                                        selectedTextColor: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: root.editorFontSize
                                        wrapMode: root.wordWrap ? TextEdit.Wrap : TextEdit.NoWrap
                                        tabStopDistance: font.pixelSize * 2.4
                                        selectByMouse: true
                                        persistentSelection: true
                                        focus: true

                                        Keys.onPressed: function(event) {
                                            var ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                                            var shift = (event.modifiers & Qt.ShiftModifier) !== 0;
                                            if (ctrl && !shift && event.key === Qt.Key_C) {
                                                root.copySelection();
                                                event.accepted = true;
                                            } else if (ctrl && !shift && event.key === Qt.Key_X) {
                                                root.cutSelection();
                                                event.accepted = true;
                                            } else if (ctrl && !shift && event.key === Qt.Key_V) {
                                                root.pasteClipboard();
                                                event.accepted = true;
                                            } else if (ctrl && !shift && event.key === Qt.Key_A) {
                                                editor.selectAll();
                                                event.accepted = true;
                                            } else if (ctrl && !shift && event.key === Qt.Key_Z) {
                                                editor.undo();
                                                event.accepted = true;
                                            } else if ((ctrl && shift && event.key === Qt.Key_Z) || (ctrl && !shift && event.key === Qt.Key_Y)) {
                                                editor.redo();
                                                event.accepted = true;
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            acceptedButtons: Qt.RightButton
                                            cursorShape: Qt.IBeamCursor
                                            onPressed: function(mouse) {
                                                var pt = mapToItem(card, mouse.x, mouse.y);
                                                root.contextMenuX = Math.min(pt.x, card.width - 196);
                                                root.contextMenuY = Math.min(pt.y, card.height - 220);
                                                root.showContextMenu = true;
                                                mouse.accepted = true;
                                            }
                                        }

                                        onTextChanged: {
                                            if (root.suppressTextSync || !root.currentTab) return;
                                            root.updateTab(root.activeTab, {
                                                content: text,
                                                dirty: text !== root.currentTab.savedContent
                                            });
                                        }

                                        onCursorRectangleChanged: {
                                            if (!editor.activeFocus) return;
                                            var ry = cursorRectangle.y;
                                            var rh = cursorRectangle.height;
                                            var maxY = Math.max(0, editorFlick.contentHeight - editorFlick.height);
                                            if (ry < editorFlick.contentY + 12) {
                                                editorFlick.contentY = Math.max(0, Math.min(maxY, ry - 12));
                                            } else if (ry + rh > editorFlick.contentY + editorFlick.height - 20) {
                                                editorFlick.contentY = Math.max(0, Math.min(maxY, ry + rh - editorFlick.height + 20));
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Divider + Markdown Preview
                        Rectangle {
                            visible: root.showPreview
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: Theme.borderSubtle
                        }

                        Rectangle {
                            visible: root.showPreview
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: Theme.bg

                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 20
                                contentHeight: previewText.implicitHeight + 16
                                clip: true

                                Text {
                                    id: previewText
                                    width: parent.width
                                    text: editor.text
                                    textFormat: Text.MarkdownText
                                    wrapMode: Text.WordWrap
                                    color: Theme.text
                                    linkColor: Theme.accent
                                    font.family: Theme.fontSans
                                    font.pixelSize: root.editorFontSize
                                }
                            }
                        }
                    }

                    // Toast Pill
                    Rectangle {
                        visible: root.toastText !== ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        height: 30
                        width: toastLbl.implicitWidth + 24
                        radius: height / 2
                        color: Theme.bg
                        border.color: Theme.accent
                        border.width: 1
                        Text {
                            id: toastLbl
                            anchors.centerIn: parent
                            text: root.toastText
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        }
                    }

                    // Open / Save-As native Taiga file browser modal
                    Rectangle {
                        visible: root.showPathModal
                        anchors.fill: parent
                        color: "#99000000"
                        z: 60
                        MouseArea { anchors.fill: parent; onClicked: root.showPathModal = false }

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(720, parent.width - 48)
                            height: Math.min(460, parent.height - 48)
                            radius: Theme.radiusMd
                            color: Theme.bg
                            border.color: Theme.border
                            border.width: 1
                            clip: true

                            // Block clicks from closing modal
                            MouseArea { anchors.fill: parent; onClicked: {} }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Left sidebar: quick places
                                Rectangle {
                                    Layout.preferredWidth: 158
                                    Layout.fillHeight: true
                                    color: Theme.surface

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 4

                                        Text {
                                            text: "Orte"
                                            color: Theme.textDim
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                            Layout.leftMargin: 8
                                            Layout.bottomMargin: 4
                                        }

                                        Repeater {
                                            model: [
                                                { label: "Home",      sub: "" },
                                                { label: "Dokumente", sub: "/Dokumente" },
                                                { label: "Projekte",  sub: "/Projekte" },
                                                { label: "Downloads", sub: "/Downloads" },
                                                { label: "Schreibtisch", sub: "/Schreibtisch" }
                                            ]
                                            Rectangle {
                                                id: placeBtn
                                                required property var modelData
                                                readonly property string targetPath: (root.homeDir || "/home") + modelData.sub
                                                readonly property bool isCurrent: root.browserDir === targetPath
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: Theme.radiusSm
                                                color: isCurrent ? Theme.accentSoft : (placeMa.containsMouse ? Theme.surfaceHover : "transparent")

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 10
                                                    text: placeBtn.modelData.label
                                                    color: placeBtn.isCurrent ? Theme.accent : Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                }

                                                MouseArea {
                                                    id: placeMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.browseTo(placeBtn.targetPath)
                                                }
                                            }
                                        }

                                        Item { Layout.fillHeight: true }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            radius: Theme.radiusSm
                                            color: root.browserShowHidden ? Theme.accentSoft : (hidMa.containsMouse ? Theme.surfaceHover : "transparent")
                                            border.color: root.browserShowHidden ? Theme.accent : "transparent"
                                            border.width: root.browserShowHidden ? 1 : 0
                                            Text {
                                                anchors.centerIn: parent
                                                text: root.browserShowHidden ? "● Versteckte an" : "○ Versteckte aus"
                                                color: root.browserShowHidden ? Theme.accent : Theme.textDim
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            }
                                            MouseArea {
                                                id: hidMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.browserShowHidden = !root.browserShowHidden;
                                                    root.browseTo(root.browserDir);
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

                                // Right pane: header, file list, filename bar
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 0

                                    // Header
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 48
                                        color: Theme.bg

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredWidth: 26; Layout.preferredHeight: 26
                                                radius: Theme.radiusSm
                                                color: upMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                                border.color: Theme.borderSubtle; border.width: 1
                                                Text { anchors.centerIn: parent; text: "↑"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 12 }
                                                MouseArea {
                                                    id: upMa
                                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.browserParent) root.browseTo(root.browserParent)
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0
                                                Text {
                                                    text: root.pathModalMode === "save" ? "Speichern unter" : "Datei öffnen"
                                                    color: Theme.text
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                                    font.weight: Font.DemiBold
                                                }
                                                Text {
                                                    text: root.browserDir || ""
                                                    color: Theme.textDim
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                    elide: Text.ElideLeft
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            Rectangle {
                                                Layout.preferredWidth: 26; Layout.preferredHeight: 26
                                                radius: 13
                                                color: mbCloseMa.containsMouse ? Theme.surfaceHover : "transparent"
                                                VIcon { anchors.centerIn: parent; name: "close"; size: 12; color: Theme.textMuted }
                                                MouseArea {
                                                    id: mbCloseMa
                                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.showPathModal = false
                                                }
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                                    // Scrollable entries list
                                    Flickable {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        contentHeight: entryCol.implicitHeight + 12
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        ColumnLayout {
                                            id: entryCol
                                            width: parent.width - 12
                                            x: 6
                                            y: 6
                                            spacing: 2

                                            Repeater {
                                                model: root.browserEntries
                                                Rectangle {
                                                    id: entryRow
                                                    required property var modelData
                                                    readonly property bool selected: !modelData.isDir && root.pathModalValue === modelData.name
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 30
                                                    radius: Theme.radiusSm
                                                    color: selected ? Theme.accentSoft : (eMa.containsMouse ? Theme.surfaceHover : "transparent")

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 10
                                                        anchors.rightMargin: 10
                                                        spacing: 8

                                                        Rectangle {
                                                            width: 7; height: 7; radius: entryRow.modelData.isDir ? 2 : 3.5
                                                            color: entryRow.modelData.isDir ? Theme.accent : Theme.textDim
                                                        }

                                                        Text {
                                                            text: entryRow.modelData.name + (entryRow.modelData.isDir ? "/" : "")
                                                            color: entryRow.modelData.isDir ? Theme.text : (entryRow.selected ? Theme.accent : Theme.textMuted)
                                                            font.family: Theme.fontSans
                                                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                            font.weight: entryRow.modelData.isDir ? Font.DemiBold : Font.Normal
                                                            elide: Text.ElideRight
                                                            Layout.fillWidth: true
                                                        }

                                                        Text {
                                                            visible: !entryRow.modelData.isDir
                                                            text: root.formatSize(entryRow.modelData.size || 0)
                                                            color: Theme.textDim
                                                            font.family: Theme.fontMono
                                                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: eMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (entryRow.modelData.isDir) {
                                                                root.browseTo(entryRow.modelData.path);
                                                            } else {
                                                                root.pathModalValue = entryRow.modelData.name;
                                                                if (root.pathModalMode === "open") {
                                                                    root.showPathModal = false;
                                                                    root.loadFileIntoNewTab(entryRow.modelData.path);
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            Text {
                                                visible: root.browserEntries.length === 0
                                                text: "Leerer Ordner"
                                                color: Theme.textDim
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                Layout.alignment: Qt.AlignHCenter
                                                Layout.topMargin: 24
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                                    // Bottom filename + action buttons
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 50
                                        color: Theme.bg

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 8

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: Theme.radiusSm
                                                color: Theme.surface
                                                border.color: pathInput.activeFocus ? Theme.accent : Theme.border
                                                border.width: 1
                                                TextInput {
                                                    id: pathInput
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10; anchors.rightMargin: 10
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    color: Theme.text
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                    clip: true
                                                    text: root.pathModalValue
                                                    onTextChanged: root.pathModalValue = text
                                                    Keys.onReturnPressed: root.submitPathModal()
                                                    Keys.onEscapePressed: root.showPathModal = false
                                                    Text {
                                                        anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                                        text: root.pathModalMode === "save" ? "Dateiname (z. B. Notiz.md)" : "Dateiname oder Pfad …"
                                                        color: Theme.textDim
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                        visible: pathInput.text.length === 0
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                Layout.preferredHeight: 30; Layout.preferredWidth: 82
                                                radius: Theme.radiusSm; color: Theme.surface
                                                border.color: Theme.border; border.width: 1
                                                Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPathModal = false }
                                            }

                                            Rectangle {
                                                Layout.preferredHeight: 30; Layout.preferredWidth: 82
                                                radius: Theme.radiusSm; color: Theme.accent
                                                opacity: root.pathModalValue.trim().length > 0 ? 1.0 : 0.45
                                                Text { anchors.centerIn: parent; text: root.pathModalMode === "save" ? "Speichern" : "Öffnen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.submitPathModal() }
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
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    color: Theme.bg

                    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.borderSubtle }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 14

                        Text {
                            text: {
                                var before = editor.text.substring(0, editor.cursorPosition);
                                var lines = before.split("\n");
                                return "Z " + lines.length + " · S " + (lines[lines.length - 1].length + 1);
                            }
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }

                        Text {
                            text: editor.lineCount + " Zeilen · " + editor.length + " Zeichen"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: root.currentDirty ? "Ungespeichert" : "Gespeichert"
                            color: root.currentDirty ? Theme.gold : Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }

                        Text {
                            text: "UTF-8"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }

                        Text {
                            text: root.detectMode(root.currentPath)
                            color: Theme.accent
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                    }
                }
            }

            // Right-click context menu (§3.14)
            Item {
                    visible: root.showContextMenu
                    anchors.fill: parent
                    z: 80

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                        onPressed: { root.showContextMenu = false; editor.forceActiveFocus(); }
                    }

                    Rectangle {
                        x: Math.max(8, root.contextMenuX)
                        y: Math.max(8, root.contextMenuY)
                        width: 192
                        height: ctxCol.implicitHeight + 12
                        radius: Theme.radiusMd
                        color: Theme.bg
                        border.color: Theme.border
                        border.width: 1

                        ColumnLayout {
                            id: ctxCol
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 2

                            Repeater {
                                model: [
                                    { id: "undo",   label: "Rückgängig",      hint: "Strg+Z", enabled: editor.canUndo },
                                    { id: "redo",   label: "Wiederholen",     hint: "Strg+Y", enabled: editor.canRedo },
                                    { id: "sep",    label: "",                hint: "",       enabled: false },
                                    { id: "cut",    label: "Ausschneiden",    hint: "Strg+X", enabled: editor.selectionEnd > editor.selectionStart },
                                    { id: "copy",   label: "Kopieren",        hint: "Strg+C", enabled: editor.selectionEnd > editor.selectionStart },
                                    { id: "paste",  label: "Einfügen",        hint: "Strg+V", enabled: true },
                                    { id: "sep2",   label: "",                hint: "",       enabled: false },
                                    { id: "select", label: "Alles auswählen", hint: "Strg+A", enabled: editor.length > 0 }
                                ]
                                Item {
                                    id: ctxRow
                                    required property var modelData
                                    readonly property bool isSep: modelData.label === ""
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: isSep ? 7 : 28

                                    Rectangle {
                                        visible: ctxRow.isSep
                                        anchors.centerIn: parent
                                        width: parent.width - 10
                                        height: 1
                                        color: Theme.borderSubtle
                                    }

                                    Rectangle {
                                        visible: !ctxRow.isSep
                                        anchors.fill: parent
                                        radius: Theme.radiusSm
                                        color: (ctxMa.containsMouse && ctxRow.modelData.enabled) ? Theme.surfaceHover : "transparent"
                                        opacity: ctxRow.modelData.enabled ? 1.0 : 0.4

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            Text {
                                                text: ctxRow.modelData.label
                                                color: Theme.text
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                text: ctxRow.modelData.hint
                                                color: Theme.textDim
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                            }
                                        }

                                        MouseArea {
                                            id: ctxMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: ctxRow.modelData.enabled
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: {
                                                var id = ctxRow.modelData.id;
                                                root.showContextMenu = false;
                                                if (id === "undo") editor.undo();
                                                else if (id === "redo") editor.redo();
                                                else if (id === "cut") root.cutSelection();
                                                else if (id === "copy") root.copySelection();
                                                else if (id === "paste") root.pasteClipboard();
                                                else if (id === "select") editor.selectAll();
                                                editor.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
