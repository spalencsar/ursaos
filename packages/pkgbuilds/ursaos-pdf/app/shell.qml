// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS PDF — lightweight Taiga PDF viewer (Quickshell FloatingWindow + Poppler).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: root

    property string pdfPath: ""
    property int totalPages: 0
    property int currentPage: 1
    property string docTitle: ""
    property string docAuthor: ""
    property string pageSize: ""
    property int fileSize: 0

    property string renderedImage: ""
    property real zoom: 1.0
    property bool fitMode: true
    property int rotationDeg: 0
    property bool showSidebar: false
    property bool showSearch: false
    property bool isFullscreen: false
    property bool busy: false
    property string toastText: ""
    property string homeDir: ""

    property string searchQuery: ""
    property var searchMatches: []
    property int matchIdx: -1

    property bool showOpenModal: false
    property string openModalVal: ""

    property string windowMode: "tiling"
    property bool hyprbarsInstalled: false
    property string pendingReqJson: ""

    readonly property bool hideInnerClose: root.windowMode === "floating" && root.hyprbarsInstalled
    readonly property string fileName: {
        if (!pdfPath) return "";
        var p = pdfPath.split("/");
        return p[p.length - 1] || pdfPath;
    }

    function fileUrl(p) {
        if (!p) return "";
        return "file://" + p.split("/").map(function(s) { return encodeURIComponent(s); }).join("/");
    }

    function formatSize(bytes) {
        var b = Number(bytes || 0);
        if (b <= 0) return "";
        if (b < 1024) return b + " B";
        if (b < 1024 * 1024) return (b / 1024).toFixed(1).replace(".", ",") + " KB";
        return (b / (1024 * 1024)).toFixed(2).replace(".", ",") + " MB";
    }

    function showToast(msg) {
        root.toastText = msg;
        toastTimer.restart();
    }

    function runHelper(req) {
        root.busy = true;
        root.pendingReqJson = JSON.stringify(req);
        helperProc.running = false;
        helperProc.lastOp = req.op || "";
        helperProc.running = true;
    }

    function openPdf(p) {
        if (!p) return;
        root.pdfPath = p;
        root.totalPages = 0;
        root.currentPage = 1;
        root.renderedImage = "";
        root.searchMatches = [];
        root.matchIdx = -1;
        root.rotationDeg = 0;
        root.runHelper({ op: "info", path: p });
    }

    function renderCurrent() {
        if (!root.pdfPath || root.totalPages <= 0) return;
        var dpi = Math.round(Math.max(100, Math.min(260, 150 * Math.max(1.0, root.zoom))));
        root.runHelper({ op: "render", path: root.pdfPath, page: root.currentPage, dpi: dpi });
    }

    function goPage(n) {
        if (root.totalPages <= 0) return;
        var next = Math.max(1, Math.min(root.totalPages, n));
        if (next === root.currentPage && root.renderedImage !== "") return;
        root.currentPage = next;
        root.renderCurrent();
        pageFlick.contentY = 0;
        pageFlick.contentX = 0;
    }

    function setZoom(z) {
        root.fitMode = false;
        root.zoom = Math.max(0.25, Math.min(3.0, z));
        root.renderCurrent();
    }

    function toggleFit() {
        root.fitMode = !root.fitMode;
        if (root.fitMode) root.zoom = 1.0;
    }

    function runSearch() {
        if (!root.pdfPath || !root.searchQuery.trim()) {
            root.searchMatches = [];
            root.matchIdx = -1;
            return;
        }
        root.runHelper({ op: "search", path: root.pdfPath, query: root.searchQuery.trim() });
    }

    function jumpMatch(delta) {
        if (root.searchMatches.length === 0) return;
        var ni = (root.matchIdx + delta + root.searchMatches.length) % root.searchMatches.length;
        root.matchIdx = ni;
        root.goPage(root.searchMatches[ni].page);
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
            if (name === "pdf") {
                ctx.moveTo(4 * u, 2.5 * u); ctx.lineTo(9.8 * u, 2.5 * u); ctx.lineTo(12.5 * u, 5.2 * u);
                ctx.lineTo(12.5 * u, 13.5 * u); ctx.lineTo(4 * u, 13.5 * u); ctx.closePath();
                ctx.moveTo(9.5 * u, 2.5 * u); ctx.lineTo(9.5 * u, 5.5 * u); ctx.lineTo(12.5 * u, 5.5 * u);
                ctx.moveTo(6 * u, 8.8 * u); ctx.lineTo(10.5 * u, 8.8 * u);
                ctx.moveTo(6 * u, 11 * u); ctx.lineTo(9.5 * u, 11 * u);
            } else if (name === "open") {
                ctx.moveTo(2 * u, 5 * u); ctx.lineTo(6 * u, 5 * u); ctx.lineTo(7.5 * u, 6.8 * u);
                ctx.lineTo(14 * u, 6.8 * u); ctx.lineTo(13.2 * u, 13 * u); ctx.lineTo(2.8 * u, 13 * u); ctx.closePath();
            } else if (name === "sidebar") {
                ctx.roundedRect(2 * u, 3 * u, 12 * u, 10 * u, 1.4 * u, 1.4 * u);
                ctx.moveTo(6 * u, 3 * u); ctx.lineTo(6 * u, 13 * u);
            } else if (name === "search") {
                ctx.arc(7 * u, 7 * u, 4.3 * u, 0, Math.PI * 2);
                ctx.moveTo(10.3 * u, 10.3 * u); ctx.lineTo(13.5 * u, 13.5 * u);
            } else if (name === "prev") {
                ctx.moveTo(10 * u, 3 * u); ctx.lineTo(5 * u, 8 * u); ctx.lineTo(10 * u, 13 * u);
            } else if (name === "next") {
                ctx.moveTo(6 * u, 3 * u); ctx.lineTo(11 * u, 8 * u); ctx.lineTo(6 * u, 13 * u);
            } else if (name === "zoomIn") {
                ctx.moveTo(8 * u, 3.5 * u); ctx.lineTo(8 * u, 12.5 * u);
                ctx.moveTo(3.5 * u, 8 * u); ctx.lineTo(12.5 * u, 8 * u);
            } else if (name === "zoomOut") {
                ctx.moveTo(3.5 * u, 8 * u); ctx.lineTo(12.5 * u, 8 * u);
            } else if (name === "rotate") {
                ctx.arc(8 * u, 8 * u, 5 * u, -Math.PI * 0.4, Math.PI * 1.15);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(10.5 * u, 2.2 * u); ctx.lineTo(12.2 * u, 4.6 * u); ctx.lineTo(9.4 * u, 5.2 * u);
            } else if (name === "fullscreen") {
                ctx.moveTo(2.5 * u, 6 * u); ctx.lineTo(2.5 * u, 2.5 * u); ctx.lineTo(6 * u, 2.5 * u);
                ctx.moveTo(10 * u, 2.5 * u); ctx.lineTo(13.5 * u, 2.5 * u); ctx.lineTo(13.5 * u, 6 * u);
                ctx.moveTo(13.5 * u, 10 * u); ctx.lineTo(13.5 * u, 13.5 * u); ctx.lineTo(10 * u, 13.5 * u);
                ctx.moveTo(6 * u, 13.5 * u); ctx.lineTo(2.5 * u, 13.5 * u); ctx.lineTo(2.5 * u, 10 * u);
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

    // Live theme + init PDF path
    Process {
        id: themeProc
        property bool initialized: false
        command: [
            "python3", "-c",
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "out = {'home': home, 'initFile': os.environ.get('URSAOS_PDF_FILE', '').strip()}\n" +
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
                        if (d.initFile) root.openPdf(d.initFile);
                    }
                } catch (e) {}
            }
        }
    }

    // Poppler backend helper (stdin JSON)
    Process {
        id: helperProc
        property string lastOp: ""
        command: ["python3", "/usr/share/ursaos/pdf/pdf_helper.py"]
        stdinEnabled: true
        onStarted: helperProc.write(root.pendingReqJson + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                var d = null;
                try { d = JSON.parse((this.text || "").trim() || "{}"); } catch (e) {
                    root.showToast("Fehler beim Lesen des PDF");
                    return;
                }
                if (!d || !d.ok) {
                    root.showToast((d && d.error) ? d.error : "PDF-Aktion fehlgeschlagen");
                    return;
                }
                if (helperProc.lastOp === "info") {
                    root.totalPages = Number(d.pages || 0);
                    root.docTitle = d.title || "";
                    root.docAuthor = d.author || "";
                    root.pageSize = d.pageSize || "";
                    root.fileSize = Number(d.fileSize || 0);
                    if (root.totalPages > 0) root.renderCurrent();
                } else if (helperProc.lastOp === "render") {
                    root.renderedImage = d.image || "";
                } else if (helperProc.lastOp === "search") {
                    root.searchMatches = Array.isArray(d.matches) ? d.matches : [];
                    if (root.searchMatches.length > 0) {
                        root.matchIdx = 0;
                        root.goPage(root.searchMatches[0].page);
                    } else {
                        root.matchIdx = -1;
                        root.showToast("Keine Treffer gefunden");
                    }
                }
            }
        }
        onExited: root.busy = false
    }

    Timer { id: toastTimer; interval: 2200; repeat: false; onTriggered: root.toastText = "" }
    Timer { id: themePollTimer; interval: 4000; running: true; repeat: true; onTriggered: if (!themeProc.running) themeProc.running = true }

    Component.onCompleted: themeProc.running = true

    FloatingWindow {
        id: pdfWin
        title: root.fileName ? (root.fileName + " — PDF") : "PDF"
        implicitWidth: 960
        implicitHeight: 680
        minimumSize: Qt.size(560, 420)
        color: Theme.bgGlass

        onClosed: Qt.quit()

        Rectangle {
            id: card
            anchors.fill: parent
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: root.hideInnerClose ? 0 : 1
            clip: true

            Shortcut { sequence: "Left"; onActivated: root.goPage(root.currentPage - 1) }
            Shortcut { sequence: "Right"; onActivated: root.goPage(root.currentPage + 1) }
            Shortcut { sequence: "PgUp"; onActivated: root.goPage(root.currentPage - 1) }
            Shortcut { sequence: "PgDown"; onActivated: root.goPage(root.currentPage + 1) }
            Shortcut { sequence: "Ctrl+F"; onActivated: { root.showSearch = true; searchIn.forceActiveFocus(); } }
            Shortcut { sequence: "Ctrl+O"; onActivated: { root.openModalVal = root.pdfPath || ((root.homeDir || "/home") + "/"); root.showOpenModal = true; openIn.forceActiveFocus(); } }
            Shortcut { sequence: "+"; onActivated: root.setZoom(root.zoom + 0.15) }
            Shortcut { sequence: "-"; onActivated: root.setZoom(root.zoom - 0.15) }
            Shortcut { sequence: "0"; onActivated: root.toggleFit() }
            Shortcut { sequence: "R"; onActivated: root.rotationDeg = (root.rotationDeg + 90) % 360 }
            Shortcut { sequence: "F"; onActivated: { root.isFullscreen = !root.isFullscreen; if (root.isFullscreen) pdfWin.showFullScreen(); else pdfWin.showNormal(); } }
            Shortcut {
                sequence: "Escape"
                onActivated: {
                    if (root.showOpenModal) root.showOpenModal = false;
                    else if (root.showSearch) root.showSearch = false;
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
                        anchors.leftMargin: 16; anchors.rightMargin: 12
                        spacing: 7

                        VIcon { name: "pdf"; size: 15; color: Theme.accent }

                        ColumnLayout {
                            spacing: 1
                            Layout.fillWidth: true
                            Text {
                                text: root.fileName || "PDF"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(9, 13 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                elide: Text.ElideMiddle
                                Layout.fillWidth: true
                            }
                            Text {
                                visible: root.totalPages > 0
                                text: "Seite " + root.currentPage + " / " + root.totalPages + (root.pageSize ? ("  ·  " + root.pageSize) : "")
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }

                        ToolBtn { iconName: "open"; tip: "PDF öffnen (Strg+O)"; onClicked: { root.openModalVal = root.pdfPath || ((root.homeDir || "/home") + "/"); root.showOpenModal = true; openIn.forceActiveFocus(); } }
                        ToolBtn { iconName: "sidebar"; tip: "Seitenleiste"; active: root.showSidebar; enabledBtn: root.totalPages > 0; onClicked: root.showSidebar = !root.showSidebar }
                        ToolBtn { iconName: "search"; tip: "Text suchen (Strg+F)"; active: root.showSearch; enabledBtn: root.totalPages > 0; onClicked: { root.showSearch = !root.showSearch; if (root.showSearch) searchIn.forceActiveFocus(); } }

                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; color: Theme.borderSubtle }

                        ToolBtn { iconName: "prev"; tip: "Vorherige Seite (←)"; enabledBtn: root.currentPage > 1; onClicked: root.goPage(root.currentPage - 1) }
                        ToolBtn { iconName: "next"; tip: "Nächste Seite (→)"; enabledBtn: root.currentPage < root.totalPages; onClicked: root.goPage(root.currentPage + 1) }

                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; color: Theme.borderSubtle }

                        ToolBtn { iconName: "zoomOut"; tip: "Verkleinern (-)"; enabledBtn: root.totalPages > 0; onClicked: root.setZoom(root.zoom - 0.15) }
                        Rectangle {
                            visible: root.totalPages > 0
                            Layout.preferredHeight: 26; Layout.preferredWidth: zLbl.implicitWidth + 14; radius: Theme.radiusSm
                            color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                            Text { id: zLbl; anchors.centerIn: parent; text: root.fitMode ? "Passend" : (Math.round(root.zoom * 100) + " %"); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleFit() }
                        }
                        ToolBtn { iconName: "zoomIn"; tip: "Vergrößern (+)"; enabledBtn: root.totalPages > 0; onClicked: root.setZoom(root.zoom + 0.15) }
                        ToolBtn { iconName: "rotate"; tip: "90° drehen (R)"; enabledBtn: root.totalPages > 0; onClicked: root.rotationDeg = (root.rotationDeg + 90) % 360 }
                        ToolBtn {
                            iconName: "fullscreen"; tip: root.isFullscreen ? "Vollbild beenden (F)" : "Vollbild (F)"
                            active: root.isFullscreen
                            onClicked: { root.isFullscreen = !root.isFullscreen; if (root.isFullscreen) pdfWin.showFullScreen(); else pdfWin.showNormal(); }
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

                // Optional search bar
                Rectangle {
                    visible: root.showSearch
                    Layout.fillWidth: true; Layout.preferredHeight: 40; color: Theme.surface
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 8
                        Rectangle {
                            Layout.preferredWidth: 240; Layout.preferredHeight: 28; radius: Theme.radiusSm
                            color: Theme.bg; border.color: searchIn.activeFocus ? Theme.accent : Theme.border; border.width: 1
                            TextInput {
                                id: searchIn; anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter; color: Theme.text
                                font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                text: root.searchQuery; onTextChanged: root.searchQuery = text
                                Keys.onReturnPressed: root.runSearch()
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Im PDF suchen …"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); visible: searchIn.text.length === 0 }
                            }
                        }
                        Rectangle {
                            Layout.preferredHeight: 26; Layout.preferredWidth: sGoLbl.implicitWidth + 16; radius: Theme.radiusSm; color: Theme.accent
                            Text { id: sGoLbl; anchors.centerIn: parent; text: "Suchen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runSearch() }
                        }
                        Text {
                            visible: root.searchMatches.length > 0
                            text: (root.matchIdx + 1) + " / " + root.searchMatches.length + " Seiten"
                            color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                        ToolBtn { iconName: "prev"; tip: "Vorheriger Treffer"; enabledBtn: root.searchMatches.length > 1; onClicked: root.jumpMatch(-1) }
                        ToolBtn { iconName: "next"; tip: "Nächster Treffer"; enabledBtn: root.searchMatches.length > 1; onClicked: root.jumpMatch(1) }
                        Item { Layout.fillWidth: true }
                        ToolBtn { iconName: "close"; tip: "Schließen (Esc)"; onClicked: root.showSearch = false }
                    }
                }
                Rectangle { visible: root.showSearch; Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Body (optional Page Sidebar + Page Canvas)
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0

                    Rectangle {
                        visible: root.showSidebar && root.totalPages > 0
                        Layout.preferredWidth: 148; Layout.fillHeight: true; color: Theme.bg
                        ListView {
                            anchors.fill: parent; anchors.margins: 10; spacing: 4; clip: true
                            model: root.totalPages
                            delegate: Rectangle {
                                required property int index
                                readonly property int pNum: index + 1
                                readonly property bool active: pNum === root.currentPage
                                readonly property bool hasHit: root.searchMatches.some(function(m) { return m.page === pNum; })
                                width: parent ? parent.width : 128; height: 30; radius: Theme.radiusSm
                                color: active ? Theme.surfaceActive : (pMa.containsMouse ? Theme.surfaceHover : "transparent")
                                border.color: active ? Theme.accent : (hasHit ? Theme.gold : "transparent")
                                border.width: (active || hasHit) ? 1 : 0
                                Text {
                                    anchors.centerIn: parent
                                    text: "Seite " + parent.pNum
                                    color: parent.active ? Theme.accent : (parent.hasHit ? Theme.gold : Theme.textMuted)
                                    font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                                MouseArea { id: pMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.goPage(parent.pNum) }
                            }
                        }
                    }

                    Rectangle { visible: root.showSidebar && root.totalPages > 0; Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

                    Item {
                        Layout.fillWidth: true; Layout.fillHeight: true

                        Flickable {
                            id: pageFlick
                            anchors.fill: parent
                            contentWidth: Math.max(width, pageCard.width + 40)
                            contentHeight: Math.max(height, pageCard.height + 40)
                            clip: true
                            visible: root.renderedImage !== ""

                            Rectangle {
                                id: pageCard
                                readonly property real natW: pageImg.sourceSize.width > 0 ? pageImg.sourceSize.width : 1
                                readonly property real natH: pageImg.sourceSize.height > 0 ? pageImg.sourceSize.height : 1
                                readonly property real fitScale: Math.min(1.0, Math.min((Math.max(120, pageFlick.width - 40)) / natW, (Math.max(120, pageFlick.height - 40)) / natH))
                                readonly property real effScale: root.fitMode ? fitScale : root.zoom
                                width: pageImg.sourceSize.width > 0 ? natW * effScale : 0
                                height: pageImg.sourceSize.height > 0 ? natH * effScale : 0
                                x: Math.max(20, (pageFlick.contentWidth - width) / 2)
                                y: Math.max(20, (pageFlick.contentHeight - height) / 2)
                                color: "#ffffff"
                                radius: 4

                                Image {
                                    id: pageImg
                                    anchors.fill: parent
                                    source: root.fileUrl(root.renderedImage)
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    mipmap: true
                                    fillMode: Image.PreserveAspectFit
                                    rotation: root.rotationDeg
                                }
                            }
                        }

                        // Empty state
                        ColumnLayout {
                            anchors.centerIn: parent; visible: root.pdfPath === ""; spacing: 10
                            VIcon { Layout.alignment: Qt.AlignHCenter; name: "pdf"; size: 36; color: Theme.textDim }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "Kein PDF geöffnet"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(10, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "Öffne ein PDF per Strg+O oder aus Dateien"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                        }

                        // Toast pill
                        Rectangle {
                            visible: root.toastText !== ""
                            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                            height: 30; width: toastLbl.implicitWidth + 24; radius: height / 2
                            color: Theme.bg; border.color: Theme.accent; border.width: 1
                            Text { id: toastLbl; anchors.centerIn: parent; text: root.toastText; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                        }

                        // Open modal
                        Rectangle {
                            visible: root.showOpenModal; anchors.fill: parent; color: "#99000000"
                            MouseArea { anchors.fill: parent; onClicked: root.showOpenModal = false }
                            Rectangle {
                                anchors.centerIn: parent; width: Math.min(520, parent.width - 40); height: 124
                                radius: Theme.radiusMd; color: Theme.bg; border.color: Theme.border; border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                                    Text { text: "PDF öffnen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(10, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.accent; border.width: 1
                                        TextInput {
                                            id: openIn; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                            text: root.openModalVal; onTextChanged: root.openModalVal = text
                                            Keys.onReturnPressed: { root.showOpenModal = false; root.openPdf(root.openModalVal.trim()); }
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
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.showOpenModal = false; root.openPdf(root.openModalVal.trim()); } }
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
                            text: root.busy ? "Rendere …" : (root.docTitle || root.fileName || "Bereit")
                            color: root.busy ? Theme.accent : Theme.textDim
                            font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                        Text {
                            visible: root.docAuthor !== ""
                            text: root.docAuthor
                            color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                        Text {
                            visible: root.fileSize > 0
                            text: root.formatSize(root.fileSize)
                            color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                    }
                }
            }
        }
    }
}
