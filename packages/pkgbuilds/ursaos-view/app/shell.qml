// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Bilder — lightweight Taiga image viewer (Quickshell FloatingWindow).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: root

    // Runtime state
    property var files: []
    property int currentIndex: -1
    readonly property string currentPath: (currentIndex >= 0 && currentIndex < files.length) ? files[currentIndex] : ""
    readonly property string currentName: {
        if (!currentPath) return "";
        var parts = currentPath.split("/");
        return parts[parts.length - 1] || currentPath;
    }

    property string windowMode: "tiling"
    property bool hyprbarsInstalled: false
    property bool showInfo: false
    property bool isFullscreen: false
    property bool showChecker: false
    property real zoom: 1.0
    property bool fitMode: true
    property int rotationDeg: 0
    property real panX: 0
    property real panY: 0

    property var meta: ({})
    property string toastText: ""

    readonly property bool hideInnerClose: root.windowMode === "floating" && root.hyprbarsInstalled

    function showToast(msg) {
        root.toastText = msg;
        toastTimer.restart();
    }

    function fileUrl(p) {
        if (!p) return "";
        return "file://" + p.split("/").map(function(seg) { return encodeURIComponent(seg); }).join("/");
    }

    function resetView() {
        root.fitMode = true;
        root.zoom = 1.0;
        root.panX = 0;
        root.panY = 0;
        root.rotationDeg = 0;
    }

    function stepImage(delta) {
        if (root.files.length === 0) return;
        var next = (root.currentIndex + delta + root.files.length) % root.files.length;
        root.currentIndex = next;
        root.resetView();
        root.loadMeta();
    }

    function toggleFit() {
        if (root.fitMode) {
            root.fitMode = false;
            root.zoom = 1.0;
            root.panX = 0;
            root.panY = 0;
        } else {
            root.fitMode = true;
            root.zoom = 1.0;
            root.panX = 0;
            root.panY = 0;
        }
    }

    function adjustZoom(factor) {
        var base = root.fitMode ? viewWin.computedFitScale : root.zoom;
        root.fitMode = false;
        var nz = Math.max(0.05, Math.min(12.0, base * factor));
        root.zoom = nz;
        if (nz <= viewWin.computedFitScale * 1.01) {
            root.panX = 0;
            root.panY = 0;
        }
    }

    function rotate90() {
        root.rotationDeg = (root.rotationDeg + 90) % 360;
    }

    function loadMeta() {
        if (!root.currentPath) {
            root.meta = ({});
            return;
        }
        metaProc.running = false;
        metaProc.running = true;
    }

    function copyImage() {
        if (!root.currentPath) return;
        copyProc.running = false;
        copyProc.running = true;
    }

    function setWallpaper() {
        if (!root.currentPath) return;
        wallProc.running = false;
        wallProc.running = true;
    }

    function trashCurrent() {
        if (!root.currentPath) return;
        trashProc.running = false;
        trashProc.running = true;
    }

    function formatSize(bytes) {
        var b = Number(bytes || 0);
        if (b < 1024) return b + " B";
        if (b < 1024 * 1024) return (b / 1024).toFixed(1).replace(".", ",") + " KB";
        return (b / (1024 * 1024)).toFixed(2).replace(".", ",") + " MB";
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
            var s = width;
            var u = s / 16;
            ctx.beginPath();
            if (name === "prev") {
                ctx.moveTo(10 * u, 3 * u); ctx.lineTo(5 * u, 8 * u); ctx.lineTo(10 * u, 13 * u);
            } else if (name === "next") {
                ctx.moveTo(6 * u, 3 * u); ctx.lineTo(11 * u, 8 * u); ctx.lineTo(6 * u, 13 * u);
            } else if (name === "rotate") {
                ctx.arc(8 * u, 8 * u, 5 * u, -Math.PI * 0.4, Math.PI * 1.15);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(10.5 * u, 2.2 * u); ctx.lineTo(12.2 * u, 4.6 * u); ctx.lineTo(9.4 * u, 5.2 * u);
            } else if (name === "info") {
                ctx.arc(8 * u, 8 * u, 6 * u, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(8 * u, 7.2 * u); ctx.lineTo(8 * u, 11.4 * u);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(8 * u, 4.8 * u, 0.7 * u, 0, Math.PI * 2);
                ctx.fill();
                return;
            } else if (name === "copy") {
                ctx.roundedRect(5.5 * u, 5.5 * u, 8 * u, 8 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(3 * u, 10.5 * u); ctx.lineTo(3 * u, 3.8 * u);
                ctx.quadraticCurveTo(3 * u, 2.5 * u, 4.3 * u, 2.5 * u);
                ctx.lineTo(10.5 * u, 2.5 * u);
            } else if (name === "wallpaper") {
                ctx.roundedRect(2 * u, 3 * u, 12 * u, 10 * u, 1.5 * u, 1.5 * u);
                ctx.moveTo(2.5 * u, 11 * u); ctx.lineTo(6 * u, 7.5 * u);
                ctx.lineTo(9 * u, 10.5 * u); ctx.lineTo(11.5 * u, 8.2 * u);
                ctx.lineTo(13.8 * u, 11 * u);
            } else if (name === "trash") {
                ctx.moveTo(3 * u, 4.5 * u); ctx.lineTo(13 * u, 4.5 * u);
                ctx.moveTo(6 * u, 4.5 * u); ctx.lineTo(6 * u, 2.8 * u); ctx.lineTo(10 * u, 2.8 * u); ctx.lineTo(10 * u, 4.5 * u);
                ctx.moveTo(4.5 * u, 4.5 * u); ctx.lineTo(5.1 * u, 13 * u); ctx.lineTo(10.9 * u, 13 * u); ctx.lineTo(11.5 * u, 4.5 * u);
            } else if (name === "fullscreen") {
                ctx.moveTo(2.5 * u, 6 * u); ctx.lineTo(2.5 * u, 2.5 * u); ctx.lineTo(6 * u, 2.5 * u);
                ctx.moveTo(10 * u, 2.5 * u); ctx.lineTo(13.5 * u, 2.5 * u); ctx.lineTo(13.5 * u, 6 * u);
                ctx.moveTo(13.5 * u, 10 * u); ctx.lineTo(13.5 * u, 13.5 * u); ctx.lineTo(10 * u, 13.5 * u);
                ctx.moveTo(6 * u, 13.5 * u); ctx.lineTo(2.5 * u, 13.5 * u); ctx.lineTo(2.5 * u, 10 * u);
            } else if (name === "close") {
                ctx.moveTo(4 * u, 4 * u); ctx.lineTo(12 * u, 12 * u);
                ctx.moveTo(12 * u, 4 * u); ctx.lineTo(4 * u, 12 * u);
            } else if (name === "grid") {
                ctx.roundedRect(2.5 * u, 2.5 * u, 11 * u, 11 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(8 * u, 2.5 * u); ctx.lineTo(8 * u, 13.5 * u);
                ctx.moveTo(2.5 * u, 8 * u); ctx.lineTo(13.5 * u, 8 * u);
            } else if (name === "image") {
                ctx.roundedRect(2 * u, 3 * u, 12 * u, 10 * u, 1.5 * u, 1.5 * u);
                ctx.moveTo(3 * u, 11.5 * u); ctx.lineTo(6.5 * u, 8 * u);
                ctx.lineTo(9.5 * u, 11 * u); ctx.lineTo(11.5 * u, 9 * u);
                ctx.lineTo(13.5 * u, 11.5 * u);
            }
            ctx.stroke();
        }
    }

    component ToolBtn: Rectangle {
        id: tb
        property string iconName: ""
        property string tip: ""
        property bool active: false
        property bool danger: false
        property bool enabledBtn: true
        property bool tipShown: false
        signal clicked()

        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        radius: Theme.radiusSm
        opacity: enabledBtn ? 1.0 : 0.4
        z: tipShown ? 50 : 1
        color: active ? Theme.accentSoft : (tMa.containsMouse && enabledBtn ? (danger ? Theme.dangerSoft : Theme.surfaceHover) : "transparent")
        border.color: active ? Theme.accent : "transparent"
        border.width: active ? 1 : 0

        VIcon {
            anchors.centerIn: parent
            name: tb.iconName
            size: 14
            color: tb.active ? Theme.accent : (tb.danger && tMa.containsMouse ? Theme.danger : Theme.textMuted)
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

    // Live theme & windowMode sync
    Process {
        id: themeProc
        command: [
            "python3", "-c",
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "out = {}\n" +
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
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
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
            }
        }
    }

    // Scan sibling images in folder
    Process {
        id: scanProc
        command: [
            "python3", "-c",
            "import json, os, sys\n" +
            "EXTS = {'.png', '.jpg', '.jpeg', '.webp', '.gif', '.svg', '.avif', '.bmp', '.tif', '.tiff'}\n" +
            "target = os.environ.get('URSAOS_VIEW_FILE', '').strip()\n" +
            "tdir = os.environ.get('URSAOS_VIEW_DIR', '').strip()\n" +
            "if target and os.path.isfile(target):\n" +
            "    folder = os.path.dirname(target)\n" +
            "elif tdir and os.path.isdir(tdir):\n" +
            "    folder = tdir\n" +
            "else:\n" +
            "    home = os.path.expanduser('~')\n" +
            "    folder = ''\n" +
            "    for cand in ('Bilder', 'Pictures', 'Downloads'):\n" +
            "        p = os.path.join(home, cand)\n" +
            "        if os.path.isdir(p): folder = p; break\n" +
            "items = []\n" +
            "if folder and os.path.isdir(folder):\n" +
            "    for name in sorted(os.listdir(folder), key=lambda s: s.lower()):\n" +
            "        full = os.path.join(folder, name)\n" +
            "        if os.path.isfile(full) and os.path.splitext(name)[1].lower() in EXTS:\n" +
            "            items.append(full)\n" +
            "if target and target not in items and os.path.isfile(target):\n" +
            "    items.insert(0, target)\n" +
            "idx = items.index(target) if target in items else (0 if items else -1)\n" +
            "print(json.dumps({'files': items, 'index': idx}))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    root.files = Array.isArray(d.files) ? d.files : [];
                    root.currentIndex = (typeof d.index === "number") ? d.index : (root.files.length > 0 ? 0 : -1);
                    root.loadMeta();
                } catch (e) {}
            }
        }
    }

    // Metadata + optional EXIF (safe pure Python / Pillow if present)
    Process {
        id: metaProc
        command: [
            "python3", "-c",
            "import datetime, json, mimetypes, os, sys\n" +
            "p = sys.argv[1]\n" +
            "if not os.path.isfile(p):\n" +
            "    print('{}'); sys.exit(0)\n" +
            "st = os.stat(p)\n" +
            "mime, _ = mimetypes.guess_type(p)\n" +
            "info = {\n" +
            "    'path': p,\n" +
            "    'name': os.path.basename(p),\n" +
            "    'size': st.st_size,\n" +
            "    'mime': mime or 'image/*',\n" +
            "    'ext': os.path.splitext(p)[1].lstrip('.').upper(),\n" +
            "    'mtime': datetime.datetime.fromtimestamp(st.st_mtime).strftime('%d.%m.%Y · %H:%M'),\n" +
            "    'camera': '', 'date': '', 'iso': '', 'exposure': ''\n" +
            "}\n" +
            "try:\n" +
            "    from PIL import Image, ExifTags\n" +
            "    with Image.open(p) as im:\n" +
            "        ex = im.getexif()\n" +
            "        if ex:\n" +
            "            tags = {ExifTags.TAGS.get(k, k): v for k, v in ex.items()}\n" +
            "            mk = str(tags.get('Make', '')).strip()\n" +
            "            md = str(tags.get('Model', '')).strip()\n" +
            "            info['camera'] = (mk + ' ' + md).strip()\n" +
            "            info['date'] = str(tags.get('DateTimeOriginal', tags.get('DateTime', ''))).strip()\n" +
            "            if 'ISOSpeedRatings' in tags: info['iso'] = str(tags['ISOSpeedRatings'])\n" +
            "            if 'ExposureTime' in tags: info['exposure'] = str(tags['ExposureTime']) + ' s'\n" +
            "except Exception:\n" +
            "    pass\n" +
            "print(json.dumps(info))\n",
            root.currentPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.meta = JSON.parse((this.text || "").trim() || "{}"); } catch (e) {}
            }
        }
    }

    Process {
        id: copyProc
        command: [
            "sh", "-c",
            "mime=$(file --mime-type -b \"$1\" 2>/dev/null || printf 'image/png'); wl-copy -t \"$mime\" < \"$1\"",
            "_", root.currentPath
        ]
        onExited: function(code) {
            if (code === 0) root.showToast("Bild in Zwischenablage kopiert");
            else root.showToast("Kopieren fehlgeschlagen");
        }
    }

    Process {
        id: wallProc
        command: [
            "sh", "-c",
            "if quickshell ipc -p /usr/share/ursaos/shell call ursaos setWallpaper \"$1\" >/dev/null 2>&1; then exit 0; fi; mkdir -p \"$HOME/.config/ursaos\" && printf '%s\\n' \"$1\" > \"$HOME/.config/ursaos/wallpaper.txt\"",
            "_", root.currentPath
        ]
        onExited: function(code) {
            if (code === 0) root.showToast("Als Wallpaper gesetzt");
            else root.showToast("Wallpaper konnte nicht gesetzt werden");
        }
    }

    Process {
        id: trashProc
        command: ["gio", "trash", root.currentPath]
        onExited: function(code) {
            if (code !== 0) {
                root.showToast("Löschen fehlgeschlagen");
                return;
            }
            var arr = root.files.slice();
            arr.splice(root.currentIndex, 1);
            root.files = arr;
            if (arr.length === 0) {
                root.currentIndex = -1;
                root.meta = ({});
            } else if (root.currentIndex >= arr.length) {
                root.currentIndex = arr.length - 1;
            }
            root.resetView();
            root.loadMeta();
            root.showToast("In den Papierkorb verschoben");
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
        scanProc.running = true;
    }

    FloatingWindow {
        id: viewWin
        title: root.currentName ? (root.currentName + " — Bilder") : "Bilder"
        implicitWidth: 1020
        implicitHeight: 680
        minimumSize: Qt.size(560, 400)
        color: Theme.bgGlass

        onClosed: Qt.quit()

        readonly property real imgNatW: img.sourceSize.width > 0 ? img.sourceSize.width : 1
        readonly property real imgNatH: img.sourceSize.height > 0 ? img.sourceSize.height : 1
        readonly property bool rotated90: root.rotationDeg % 180 !== 0
        readonly property real effW: rotated90 ? imgNatH : imgNatW
        readonly property real effH: rotated90 ? imgNatW : imgNatH
        readonly property real stageW: Math.max(1, stage.width - 28)
        readonly property real stageH: Math.max(1, stage.height - 28)
        readonly property real computedFitScale: Math.min(1.0, Math.min(stageW / effW, stageH / effH))
        readonly property real displayScale: root.fitMode ? computedFitScale : root.zoom
        readonly property int zoomPercent: Math.round(displayScale * 100)

        Rectangle {
            id: card
            anchors.fill: parent
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: root.hideInnerClose ? 0 : 1
            clip: true

            focus: true
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                    Qt.quit();
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Space) {
                    root.stepImage(1);
                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
                    root.stepImage(-1);
                } else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
                    root.adjustZoom(1.2);
                } else if (event.key === Qt.Key_Minus) {
                    root.adjustZoom(1 / 1.2);
                } else if (event.key === Qt.Key_0) {
                    root.toggleFit();
                } else if (event.key === Qt.Key_R) {
                    root.rotate90();
                } else if (event.key === Qt.Key_I) {
                    root.showInfo = !root.showInfo;
                } else if (event.key === Qt.Key_F) {
                    root.isFullscreen = !root.isFullscreen;
                    if (root.isFullscreen) viewWin.showFullScreen();
                    else viewWin.showNormal();
                } else if (event.key === Qt.Key_W) {
                    root.setWallpaper();
                } else if (event.key === Qt.Key_C && (event.modifiers & Qt.ControlModifier)) {
                    root.copyImage();
                } else if (event.key === Qt.Key_Delete) {
                    root.trashCurrent();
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

                        VIcon { name: "image"; size: 15; color: Theme.accent }

                        ColumnLayout {
                            spacing: 1
                            Layout.fillWidth: true
                            Text {
                                text: root.currentName || "Bilder"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(9, 13 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                elide: Text.ElideMiddle
                                Layout.fillWidth: true
                            }
                            Text {
                                visible: root.files.length > 0
                                text: (root.currentIndex + 1) + " / " + root.files.length
                                      + (img.sourceSize.width > 0 ? ("  ·  " + img.sourceSize.width + "×" + img.sourceSize.height) : "")
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }

                        // Zoom pill
                        Rectangle {
                            id: zoomPill
                            property bool tipShown: false
                            visible: root.currentPath !== ""
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: zoomLbl.implicitWidth + 16
                            radius: Theme.radiusSm
                            z: tipShown ? 50 : 1
                            color: zoomMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1
                            Text {
                                id: zoomLbl
                                anchors.centerIn: parent
                                text: viewWin.zoomPercent + " %"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                            Timer {
                                id: zoomTipTimer
                                interval: 320
                                repeat: false
                                onTriggered: zoomPill.tipShown = zoomMa.containsMouse
                            }
                            MouseArea {
                                id: zoomMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: zoomTipTimer.restart()
                                onExited: { zoomTipTimer.stop(); zoomPill.tipShown = false; }
                                onClicked: { zoomTipTimer.stop(); zoomPill.tipShown = false; root.toggleFit(); }
                            }
                            Rectangle {
                                visible: zoomPill.tipShown
                                y: zoomPill.height + 6
                                x: zoomPill.width / 2 - width / 2
                                height: 24
                                width: zoomTipLbl.implicitWidth + 16
                                radius: Theme.radiusSm
                                color: Theme.bg
                                border.color: Theme.border
                                border.width: 1
                                Text {
                                    id: zoomTipLbl
                                    anchors.centerIn: parent
                                    text: root.fitMode ? "Originalgröße 100 % (0)" : "An Fenster anpassen (0)"
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                            }
                        }

                        ToolBtn { iconName: "prev"; tip: "Vorheriges Bild (←)"; enabledBtn: root.files.length > 1; onClicked: root.stepImage(-1) }
                        ToolBtn { iconName: "next"; tip: "Nächstes Bild (→)"; enabledBtn: root.files.length > 1; onClicked: root.stepImage(1) }

                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; color: Theme.borderSubtle }

                        ToolBtn { iconName: "rotate"; tip: "90° drehen (R)"; enabledBtn: root.currentPath !== ""; onClicked: root.rotate90() }
                        ToolBtn { iconName: "grid"; tip: "Transparenz-Raster"; active: root.showChecker; enabledBtn: root.currentPath !== ""; onClicked: root.showChecker = !root.showChecker }
                        ToolBtn { iconName: "copy"; tip: "In Zwischenablage kopieren (Strg+C)"; enabledBtn: root.currentPath !== ""; onClicked: root.copyImage() }
                        ToolBtn { iconName: "wallpaper"; tip: "Als Wallpaper setzen (W)"; enabledBtn: root.currentPath !== ""; onClicked: root.setWallpaper() }
                        ToolBtn { iconName: "trash"; tip: "In Papierkorb verschieben (Entf)"; danger: true; enabledBtn: root.currentPath !== ""; onClicked: root.trashCurrent() }

                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; color: Theme.borderSubtle }

                        ToolBtn { iconName: "info"; tip: "Details & EXIF (I)"; active: root.showInfo; enabledBtn: root.currentPath !== ""; onClicked: root.showInfo = !root.showInfo }
                        ToolBtn {
                            iconName: "fullscreen"
                            tip: root.isFullscreen ? "Vollbild beenden (F)" : "Vollbild (F)"
                            active: root.isFullscreen
                            onClicked: {
                                root.isFullscreen = !root.isFullscreen;
                                if (root.isFullscreen) viewWin.showFullScreen();
                                else viewWin.showNormal();
                            }
                        }

                        Rectangle {
                            id: closeBtn
                            property bool tipShown: false
                            visible: !root.hideInnerClose
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            z: tipShown ? 50 : 1
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            VIcon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            Timer {
                                id: closeTipTimer
                                interval: 320
                                repeat: false
                                onTriggered: closeBtn.tipShown = closeMa.containsMouse
                            }
                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: closeTipTimer.restart()
                                onExited: { closeTipTimer.stop(); closeBtn.tipShown = false; }
                                onClicked: Qt.quit()
                            }
                            Rectangle {
                                visible: closeBtn.tipShown
                                y: closeBtn.height + 6
                                anchors.right: parent.right
                                height: 24
                                width: closeTipLbl.implicitWidth + 16
                                radius: Theme.radiusSm
                                color: Theme.bg
                                border.color: Theme.border
                                border.width: 1
                                Text {
                                    id: closeTipLbl
                                    anchors.centerIn: parent
                                    text: "Schließen (Esc)"
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Content area (Stage + optional Info sidebar)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    Item {
                        id: stage
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        // Optional transparency checkerboard
                        Canvas {
                            visible: root.showChecker && root.currentPath !== ""
                            width: img.paintedWidth > 0 ? img.paintedWidth : 0
                            height: img.paintedHeight > 0 ? img.paintedHeight : 0
                            x: stage.width / 2 - width / 2 + root.panX
                            y: stage.height / 2 - height / 2 + root.panY
                            onVisibleChanged: if (visible) requestPaint()
                            onWidthChanged: if (visible) requestPaint()
                            onHeightChanged: if (visible) requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                var sz = 12;
                                for (var yy = 0; yy < height; yy += sz) {
                                    for (var xx = 0; xx < width; xx += sz) {
                                        ctx.fillStyle = (((xx / sz) + (yy / sz)) % 2 === 0) ? "#2c3432" : "#1f2624";
                                        ctx.fillRect(xx, yy, sz, sz);
                                    }
                                }
                            }
                        }

                        Image {
                            id: img
                            visible: root.currentPath !== ""
                            source: root.fileUrl(root.currentPath)
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                            fillMode: Image.PreserveAspectFit
                            width: viewWin.imgNatW * viewWin.displayScale
                            height: viewWin.imgNatH * viewWin.displayScale
                            x: stage.width / 2 - width / 2 + root.panX
                            y: stage.height / 2 - height / 2 + root.panY
                            rotation: root.rotationDeg
                            transformOrigin: Item.Center
                        }

                        // Mouse pan / wheel zoom / double-click Fit <-> 100%
                        MouseArea {
                            id: stageMa
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            property real lastX: 0
                            property real lastY: 0
                            cursorShape: (!root.fitMode && pressed) ? Qt.ClosedHandCursor : (root.fitMode ? Qt.ArrowCursor : Qt.OpenHandCursor)

                            onPressed: function(mouse) {
                                lastX = mouse.x;
                                lastY = mouse.y;
                                card.forceActiveFocus();
                            }
                            onPositionChanged: function(mouse) {
                                if (pressed && !root.fitMode) {
                                    root.panX += mouse.x - lastX;
                                    root.panY += mouse.y - lastY;
                                    lastX = mouse.x;
                                    lastY = mouse.y;
                                }
                            }
                            onDoubleClicked: root.toggleFit()
                            onWheel: function(wheel) {
                                if (root.currentPath === "") return;
                                var factor = wheel.angleDelta.y > 0 ? 1.15 : (1 / 1.15);
                                root.adjustZoom(factor);
                            }
                        }

                        // Empty state
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: root.currentPath === ""
                            spacing: 10
                            VIcon {
                                Layout.alignment: Qt.AlignHCenter
                                name: "image"
                                size: 36
                                color: Theme.textDim
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "Keine Bilder gefunden"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(10, 14 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "Öffne ein Bild aus Dateien oder per: ursaos-view /pfad/bild.png"
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }
                        }

                        // Feedback toast pill
                        Rectangle {
                            visible: root.toastText !== ""
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 18
                            height: 32
                            width: toastLbl.implicitWidth + 28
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
                                font.weight: Font.Medium
                            }
                        }
                    }

                    // Divider + Optional Right Info Sidebar (248px)
                    Rectangle {
                        visible: root.showInfo && root.currentPath !== ""
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: Theme.borderSubtle
                    }

                    Rectangle {
                        visible: root.showInfo && root.currentPath !== ""
                        Layout.preferredWidth: 248
                        Layout.fillHeight: true
                        color: Theme.bg

                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 16
                            contentHeight: infoCol.implicitHeight
                            clip: true

                            ColumnLayout {
                                id: infoCol
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "DETAILS"
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.9
                                }

                                Repeater {
                                    model: [
                                        { k: "Auflösung", v: img.sourceSize.width > 0 ? (img.sourceSize.width + " × " + img.sourceSize.height + " px") : "—" },
                                        { k: "Format", v: root.meta.ext || "—" },
                                        { k: "Dateigröße", v: root.meta.size ? root.formatSize(root.meta.size) : "—" },
                                        { k: "Geändert", v: root.meta.mtime || "—" },
                                        { k: "Kamera", v: root.meta.camera || "" },
                                        { k: "Aufnahme", v: root.meta.date || "" },
                                        { k: "ISO", v: root.meta.iso || "" },
                                        { k: "Belichtung", v: root.meta.exposure || "" }
                                    ]
                                    ColumnLayout {
                                        required property var modelData
                                        visible: modelData.v !== ""
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            text: parent.modelData.k
                                            color: Theme.textDim
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        }
                                        Text {
                                            text: parent.modelData.v
                                            color: Theme.text
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                            wrapMode: Text.WrapAnywhere
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: "Pfad"
                                        color: Theme.textDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    }
                                    Text {
                                        text: root.currentPath
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        wrapMode: Text.WrapAnywhere
                                        Layout.fillWidth: true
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
