// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Web-Apps — Taiga §3.14 2-column GUI frontend powered by Deskify.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: root

    property string page: "apps" // "apps" | "form" | "doctor"
    property var apps: []
    property var detectedBrowsers: []
    property bool hasChromium: true
    property bool busy: false
    property string toastText: ""
    property string doctorText: ""
    property var doctorChecks: []
    property bool doctorChromiumOk: true
    property var confirmDeleteApp: null

    // Form state (create or edit)
    property bool editing: false
    property string formId: ""
    property string formName: ""
    property string formUrl: "https://"
    property string formIcon: ""
    property string formBackend: "chromium"
    property string formScope: "isolated"
    property string formWidth: ""
    property string formHeight: ""
    property string formUaPreset: "default" // "default" | "win" | "android" | "iphone" | "custom"
    property string formUa: ""
    property bool formFullscreen: false
    property bool formNoDecor: false
    property bool formDark: true

    readonly property var uaPresets: ({
        "default": "",
        "win-chrome": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36",
        "win-firefox": "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:148.0) Gecko/20100101 Firefox/148.0",
        "mac-safari": "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.7 Safari/605.1.15",
        "linux-firefox": "Mozilla/5.0 (X11; Linux x86_64; rv:148.0) Gecko/20100101 Firefox/148.0",
        "android-chrome": "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Mobile Safari/537.36",
        "iphone-safari": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.7 Mobile/15E148 Safari/604.1"
    })

    function detectUaPreset(ua) {
        if (!ua) return "default";
        var keys = Object.keys(root.uaPresets);
        for (var i = 0; i < keys.length; i++) {
            if (keys[i] !== "default" && root.uaPresets[keys[i]] === ua) return keys[i];
        }
        return "custom";
    }

    property string windowMode: "tiling"
    property bool hyprbarsInstalled: false
    property string pendingReqJson: ""

    readonly property bool hideInnerClose: root.windowMode === "floating" && root.hyprbarsInstalled

    function fileUrl(p) {
        if (!p) return "";
        return "file://" + p.split("/").map(function(s) { return encodeURIComponent(s); }).join("/");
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

    function refreshList() {
        root.runHelper({ op: "list" });
    }

    function checkEnv() {
        envProc.running = false;
        envProc.running = true;
    }

    function runFixCommand(cmd, label) {
        if (!cmd) return;
        Quickshell.execDetached([
            "kitty", "-T", label || "Fix ausführen", "-e", "sh", "-c",
            cmd + "; echo; printf 'Fertig. Enter zum Schliessen... '; read _"
        ]);
    }

    function installChromiumInTerminal() {
        root.runFixCommand("sudo pacman -S --needed chromium", "Chromium installieren");
    }

    function startCreate() {
        root.editing = false;
        root.formId = "";
        root.formName = "";
        root.formUrl = "https://";
        root.formIcon = "";
        root.formBackend = "chromium";
        root.formScope = "isolated";
        root.formWidth = "";
        root.formHeight = "";
        root.formUaPreset = "default";
        root.formUa = "";
        root.formFullscreen = false;
        root.formNoDecor = false;
        root.formDark = true;
        root.page = "form";
    }

    function startEdit(app) {
        root.editing = true;
        root.formId = app.id || "";
        root.formName = app.name || "";
        root.formUrl = app.url || "https://";
        root.formIcon = "";
        root.formBackend = app.backend || "chromium";
        root.formScope = app.profile_scope || "isolated";
        root.formWidth = app.width ? String(app.width) : "";
        root.formHeight = app.height ? String(app.height) : "";
        root.formUa = app.user_agent || "";
        root.formUaPreset = root.detectUaPreset(root.formUa);
        root.formFullscreen = Boolean(app.fullscreen);
        root.formNoDecor = Boolean(app.no_decorations);
        root.formDark = Boolean(app.dark_mode);
        root.page = "form";
    }

    function submitForm() {
        var req = {
            op: root.editing ? "update" : "build",
            id: root.formId,
            name: root.formName.trim(),
            url: root.formUrl.trim(),
            icon: root.formIcon.trim(),
            backend: root.formBackend,
            profile_scope: root.formScope,
            width: root.formWidth.trim(),
            height: root.formHeight.trim(),
            user_agent: root.formUa.trim(),
            fullscreen: root.formFullscreen,
            no_decorations: root.formNoDecor,
            dark_mode: root.formDark
        };
        if (!req.name || !req.url || req.url === "https://") {
            root.showToast("Bitte Name und URL angeben.");
            return;
        }
        root.runHelper(req);
    }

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
            if (name === "globe") {
                ctx.arc(8 * u, 8 * u, 5.8 * u, 0, Math.PI * 2);
                ctx.moveTo(2.4 * u, 8 * u); ctx.lineTo(13.6 * u, 8 * u);
                ctx.moveTo(8 * u, 2.2 * u); ctx.quadraticCurveTo(11 * u, 8 * u, 8 * u, 13.8 * u);
                ctx.moveTo(8 * u, 2.2 * u); ctx.quadraticCurveTo(5 * u, 8 * u, 8 * u, 13.8 * u);
            } else if (name === "plus") {
                ctx.moveTo(8 * u, 3 * u); ctx.lineTo(8 * u, 13 * u);
                ctx.moveTo(3 * u, 8 * u); ctx.lineTo(13 * u, 8 * u);
            } else if (name === "check") {
                ctx.moveTo(3 * u, 8.5 * u); ctx.lineTo(6.5 * u, 12 * u); ctx.lineTo(13 * u, 4.5 * u);
            } else if (name === "play") {
                ctx.moveTo(5 * u, 3.5 * u); ctx.lineTo(12.5 * u, 8 * u); ctx.lineTo(5 * u, 12.5 * u); ctx.closePath();
            } else if (name === "edit") {
                ctx.moveTo(10.5 * u, 2.5 * u); ctx.lineTo(13.5 * u, 5.5 * u);
                ctx.lineTo(6 * u, 13 * u); ctx.lineTo(2.5 * u, 13.5 * u); ctx.lineTo(3 * u, 10 * u); ctx.closePath();
            } else if (name === "trash") {
                ctx.moveTo(3 * u, 4.5 * u); ctx.lineTo(13 * u, 4.5 * u);
                ctx.moveTo(6 * u, 4.5 * u); ctx.lineTo(6 * u, 2.8 * u); ctx.lineTo(10 * u, 2.8 * u); ctx.lineTo(10 * u, 4.5 * u);
                ctx.moveTo(4.5 * u, 4.5 * u); ctx.lineTo(5.1 * u, 13 * u); ctx.lineTo(10.9 * u, 13 * u); ctx.lineTo(11.5 * u, 4.5 * u);
            } else if (name === "refresh") {
                ctx.arc(8 * u, 8 * u, 5 * u, -Math.PI * 0.4, Math.PI * 1.15);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(10.5 * u, 2.2 * u); ctx.lineTo(12.2 * u, 4.6 * u); ctx.lineTo(9.4 * u, 5.2 * u);
            } else if (name === "close") {
                ctx.moveTo(4 * u, 4 * u); ctx.lineTo(12 * u, 12 * u);
                ctx.moveTo(12 * u, 4 * u); ctx.lineTo(4 * u, 12 * u);
            }
            ctx.stroke();
        }
    }

    component IconBtn: Rectangle {
        id: ib
        property string iconName: ""
        property string tip: ""
        property color tintColor: Theme.textMuted
        property color baseBg: "transparent"
        property color hoverBg: Theme.surfaceHover
        property bool tipShown: false
        signal clicked()
        implicitWidth: 30; implicitHeight: 30
        width: 30; height: 30
        Layout.preferredWidth: 30; Layout.preferredHeight: 30
        radius: Theme.radiusSm
        z: tipShown ? 50 : 1
        color: ibMa.containsMouse ? ib.hoverBg : ib.baseBg
        VIcon { anchors.centerIn: parent; name: ib.iconName; size: 14; color: ib.tintColor }
        Timer { id: ibTipTimer; interval: 320; repeat: false; onTriggered: ib.tipShown = ibMa.containsMouse && ib.tip !== "" }
        MouseArea {
            id: ibMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onEntered: if (ib.tip !== "") ibTipTimer.restart()
            onExited: { ibTipTimer.stop(); ib.tipShown = false; }
            onClicked: { ibTipTimer.stop(); ib.tipShown = false; ib.clicked(); }
        }
        Rectangle {
            visible: ib.tipShown && ib.tip !== ""
            y: ib.height + 6
            anchors.right: parent.right
            height: 24; width: ibTipLbl.implicitWidth + 16; radius: Theme.radiusSm
            color: Theme.bg; border.color: Theme.border; border.width: 1
            Text { id: ibTipLbl; anchors.centerIn: parent; text: ib.tip; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
        }
    }

    component TogglePill: Rectangle {
        id: tp
        property string label: ""
        property bool checked: false
        signal toggled()
        implicitHeight: 30
        implicitWidth: tpRow.implicitWidth + 22
        width: implicitWidth
        height: implicitHeight
        Layout.preferredHeight: 30
        Layout.preferredWidth: implicitWidth
        radius: Theme.radiusSm
        color: checked ? Theme.accentSoft : (tpMa.containsMouse ? Theme.surfaceHover : Theme.surface)
        border.color: checked ? Theme.accent : (tpMa.containsMouse ? Theme.border : Theme.borderSubtle)
        border.width: 1
        RowLayout {
            id: tpRow; anchors.centerIn: parent; spacing: 6
            Rectangle { width: 8; height: 8; radius: 4; color: tp.checked ? Theme.accent : Theme.textDim }
            Text { text: tp.label; color: tp.checked ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
        }
        MouseArea { id: tpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tp.toggled() }
    }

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

    Process {
        id: envProc
        command: ["python3", "/usr/share/ursaos/webapps/webapps_helper.py"]
        stdinEnabled: true
        onStarted: envProc.write('{"op":"env"}\n')
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d && d.ok) {
                        root.detectedBrowsers = Array.isArray(d.browsers) ? d.browsers : [];
                        root.hasChromium = Boolean(d.hasChromium);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: helperProc
        property string lastOp: ""
        command: ["python3", "/usr/share/ursaos/webapps/webapps_helper.py"]
        stdinEnabled: true
        onStarted: helperProc.write(root.pendingReqJson + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                var d = null;
                try { d = JSON.parse((this.text || "").trim() || "{}"); } catch (e) {
                    root.showToast("Fehler beim Aufruf von Deskify.");
                    return;
                }
                if (!d || !d.ok) {
                    root.showToast((d && d.error) ? d.error : "Aktion fehlgeschlagen.");
                    return;
                }
                if (helperProc.lastOp === "list") {
                    root.apps = Array.isArray(d.apps) ? d.apps : [];
                } else if (helperProc.lastOp === "build" || helperProc.lastOp === "update") {
                    root.showToast(helperProc.lastOp === "build" ? "Web-App erstellt." : "Web-App aktualisiert.");
                    root.page = "apps";
                    root.refreshList();
                } else if (helperProc.lastOp === "remove") {
                    root.showToast("Web-App entfernt.");
                    root.refreshList();
                } else if (helperProc.lastOp === "doctor") {
                    root.doctorText = d.text || "";
                    root.doctorChecks = Array.isArray(d.checks) ? d.checks : [];
                    root.doctorChromiumOk = Boolean(d.chromiumOk);
                }
            }
        }
        onExited: root.busy = false
    }

    Timer { id: toastTimer; interval: 2400; repeat: false; onTriggered: root.toastText = "" }
    Timer { id: themePollTimer; interval: 4000; running: true; repeat: true; onTriggered: if (!themeProc.running) themeProc.running = true }

    Component.onCompleted: {
        themeProc.running = true;
        root.checkEnv();
        root.refreshList();
    }

    FloatingWindow {
        id: win
        title: "Web-Apps"
        implicitWidth: 920
        implicitHeight: 600
        minimumSize: Qt.size(640, 440)
        color: Theme.bgGlass

        onClosed: Qt.quit()

        Rectangle {
            anchors.fill: parent
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: root.hideInnerClose ? 0 : 1
            clip: true

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.hideInnerClose ? 0 : 1
                spacing: 0

                // Left Sidebar (§3.14)
                Rectangle {
                    Layout.preferredWidth: 210
                    Layout.fillHeight: true
                    color: Theme.bg

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 8
                            spacing: 8
                            VIcon { name: "globe"; size: 15; color: Theme.accent }
                            Text { text: "Web-Apps"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(10, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                        }

                        Text {
                            text: "VERWALTUNG"
                            color: Theme.textDim; font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            font.weight: Font.Bold; font.letterSpacing: 0.9
                            Layout.leftMargin: 10
                        }

                        Repeater {
                            model: [
                                { id: "apps", label: "Installierte Apps", icon: "globe" },
                                { id: "form", label: "Neue Web-App", icon: "plus" },
                                { id: "doctor", label: "System-Check", icon: "check" }
                            ]
                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: root.page === modelData.id
                                Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm
                                color: selected ? Theme.surfaceActive : (nMa.containsMouse ? Theme.surface : "transparent")
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                    VIcon { name: navItem.modelData.icon; size: 14; color: navItem.selected ? Theme.accent : Theme.textMuted }
                                    Text { text: navItem.modelData.label; color: navItem.selected ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: navItem.selected ? Font.DemiBold : Font.Normal }
                                }
                                MouseArea {
                                    id: nMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (navItem.modelData.id === "form") { root.checkEnv(); root.startCreate(); }
                                        else if (navItem.modelData.id === "doctor") { root.page = "doctor"; root.runHelper({ op: "doctor" }); }
                                        else { root.page = "apps"; root.refreshList(); }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle
                        }
                        Text {
                            text: "Unterbau: Deskify"
                            color: Theme.textDim; font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            Layout.topMargin: 4
                        }
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

                // Right Column
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0

                    // Header (52px)
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 52; color: Theme.bg
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 12; spacing: 10
                            Text {
                                text: root.page === "apps" ? "Installierte Web-Apps"
                                      : (root.page === "doctor" ? "System-Check (Deskify Doctor)"
                                         : (root.editing ? ("Bearbeiten: " + root.formName) : "Neue Web-App"))
                                color: Theme.text; font.family: Theme.fontSans
                                font.pixelSize: Math.max(10, 15 + Theme.fontOffset); font.weight: Font.DemiBold
                                Layout.fillWidth: true
                            }
                            IconBtn {
                                visible: root.page === "apps"
                                iconName: "refresh"
                                tip: "Liste aktualisieren"
                                tintColor: Theme.textMuted
                                baseBg: Theme.surface
                                border.color: Theme.border; border.width: 1
                                onClicked: root.refreshList()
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

                    // Body
                    Item {
                        Layout.fillWidth: true; Layout.fillHeight: true

                        // Apps list page
                        ListView {
                            visible: root.page === "apps"
                            anchors.fill: parent; anchors.margins: 18; spacing: 8; clip: true
                            model: root.apps

                            delegate: Rectangle {
                                id: appCard
                                required property var modelData
                                width: parent ? parent.width : 600
                                height: 64
                                radius: Theme.radiusMd
                                color: Theme.surface
                                border.color: Theme.borderSubtle
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 38; Layout.preferredHeight: 38; radius: Theme.radiusSm
                                        color: Theme.bg; border.color: Theme.borderSubtle; border.width: 1
                                        Image {
                                            anchors.fill: parent; anchors.margins: 5
                                            visible: appCard.modelData.icon !== ""
                                            source: root.fileUrl(appCard.modelData.icon)
                                            fillMode: Image.PreserveAspectFit; smooth: true
                                        }
                                        VIcon { anchors.centerIn: parent; visible: appCard.modelData.icon === ""; name: "globe"; size: 18; color: Theme.accent }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        RowLayout {
                                            spacing: 8
                                            Text { text: appCard.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(9, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            Rectangle {
                                                Layout.preferredHeight: 18; Layout.preferredWidth: bLbl.implicitWidth + 12; radius: 9
                                                color: Theme.accentSoft
                                                Text { id: bLbl; anchors.centerIn: parent; text: appCard.modelData.backend; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                            }
                                        }
                                        Text { text: appCard.modelData.url; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                    }

                                    IconBtn {
                                        iconName: "play"; tip: "Starten"
                                        tintColor: Theme.accent; hoverBg: Theme.accentSoft
                                        onClicked: root.runHelper({ op: "launch", id: appCard.modelData.id })
                                    }
                                    IconBtn {
                                        iconName: "edit"; tip: "Bearbeiten"
                                        tintColor: Theme.textMuted; hoverBg: Theme.surfaceHover
                                        onClicked: root.startEdit(appCard.modelData)
                                    }
                                    IconBtn {
                                        iconName: "trash"; tip: "Löschen"
                                        tintColor: Theme.danger; hoverBg: Theme.dangerSoft
                                        onClicked: root.confirmDeleteApp = appCard.modelData
                                    }
                                }
                            }
                        }

                        // Empty state on apps page
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: root.page === "apps" && root.apps.length === 0 && !root.busy
                            spacing: 10
                            VIcon { Layout.alignment: Qt.AlignHCenter; name: "globe"; size: 36; color: Theme.textDim }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "Noch keine Web-Apps angelegt"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(10, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "Erstelle eine Website als eigene App — erscheint direkt im Launcher."; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 6
                                Layout.preferredHeight: 34; Layout.preferredWidth: ctaLbl.implicitWidth + 28; radius: Theme.radiusSm
                                color: Theme.accent
                                Text { id: ctaLbl; anchors.centerIn: parent; text: "Neue Web-App erstellen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.startCreate() }
                            }
                        }

                        // Create / Edit Form page
                        Flickable {
                            visible: root.page === "form"
                            anchors.fill: parent; anchors.margins: 20
                            contentHeight: formCol.implicitHeight + 16; clip: true

                            ColumnLayout {
                                id: formCol; width: parent.width; spacing: 12

                                Rectangle {
                                    visible: !root.hasChromium && root.formBackend === "chromium"
                                    Layout.fillWidth: true
                                    implicitHeight: 46
                                    radius: Theme.radiusSm
                                    color: Theme.goldSoft
                                    border.color: Theme.gold
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 10
                                        Text {
                                            Layout.fillWidth: true
                                            text: "Kein Chromium-Browser gefunden. Für das Chromium-Backend bitte Chromium, Chrome oder Brave installieren — oder auf Tauri umschalten."
                                            color: Theme.gold
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            wrapMode: Text.WordWrap
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 28
                                            Layout.preferredWidth: instChrLbl.implicitWidth + 18
                                            radius: Theme.radiusSm
                                            color: Theme.bg
                                            border.color: Theme.gold
                                            border.width: 1
                                            Text {
                                                id: instChrLbl
                                                anchors.centerIn: parent
                                                text: "Chromium installieren"
                                                color: Theme.gold
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                font.weight: Font.DemiBold
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.installChromiumInTerminal()
                                            }
                                        }
                                    }
                                }

                                Text { text: "Name"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.border; border.width: 1
                                    TextInput { anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(9, 12 + Theme.fontOffset); text: root.formName; onTextChanged: root.formName = text }
                                }

                                Text { text: "URL"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.border; border.width: 1
                                    TextInput { anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(9, 11 + Theme.fontOffset); text: root.formUrl; onTextChanged: root.formUrl = text }
                                }

                                Text { text: "Icon-Pfad oder URL (optional — leer = automatisches Favicon)"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.border; border.width: 1
                                    TextInput { anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(9, 11 + Theme.fontOffset); text: root.formIcon; onTextChanged: root.formIcon = text }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        Text { text: "Fensterbreite (optional, px)"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm
                                            color: Theme.surface; border.color: Theme.border; border.width: 1
                                            TextInput {
                                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter
                                                color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                text: root.formWidth; onTextChanged: root.formWidth = text
                                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "z. B. 1280"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); visible: parent.text.length === 0 }
                                            }
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        Text { text: "Fensterhöhe (optional, px)"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm
                                            color: Theme.surface; border.color: Theme.border; border.width: 1
                                            TextInput {
                                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter
                                                color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                text: root.formHeight; onTextChanged: root.formHeight = text
                                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "z. B. 800"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); visible: parent.text.length === 0 }
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    ColumnLayout {
                                        spacing: 6
                                        Text { text: "Backend"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        RowLayout {
                                            spacing: 6
                                            TogglePill { label: "Chromium"; checked: root.formBackend === "chromium"; onToggled: root.formBackend = "chromium" }
                                            TogglePill { label: "Tauri"; checked: root.formBackend === "tauri"; onToggled: root.formBackend = "tauri" }
                                        }
                                    }
                                    Item { Layout.preferredWidth: 16 }
                                    ColumnLayout {
                                        spacing: 6
                                        Text { text: "Profil"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        RowLayout {
                                            spacing: 6
                                            TogglePill { label: "Isoliert"; checked: root.formScope === "isolated"; onToggled: root.formScope = "isolated" }
                                            TogglePill { label: "Geteilt"; checked: root.formScope === "shared"; onToggled: root.formScope = "shared" }
                                        }
                                    }
                                }

                                Text { text: "Browser / OS (User-Agent)"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Repeater {
                                        model: [
                                            { id: "default", label: "Standard" },
                                            { id: "win-chrome", label: "Windows · Chrome" },
                                            { id: "win-firefox", label: "Windows · Firefox" },
                                            { id: "mac-safari", label: "macOS · Safari" },
                                            { id: "linux-firefox", label: "Linux · Firefox" },
                                            { id: "android-chrome", label: "Android · Chrome" },
                                            { id: "iphone-safari", label: "iPhone · Safari" },
                                            { id: "custom", label: "Eigener" }
                                        ]
                                        TogglePill {
                                            required property var modelData
                                            label: modelData.label
                                            checked: root.formUaPreset === modelData.id
                                            onToggled: {
                                                root.formUaPreset = modelData.id;
                                                if (modelData.id !== "custom") root.formUa = root.uaPresets[modelData.id] || "";
                                            }
                                        }
                                    }
                                }
                                Rectangle {
                                    visible: root.formUaPreset === "custom"
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm
                                    color: Theme.surface; border.color: Theme.border; border.width: 1
                                    TextInput {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                        verticalAlignment: TextInput.AlignVCenter; color: Theme.text
                                        font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        clip: true
                                        text: root.formUa; onTextChanged: root.formUa = text
                                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Mozilla/5.0 …"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); visible: parent.text.length === 0 }
                                    }
                                }

                                Text { text: "Optionen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                RowLayout {
                                    spacing: 8
                                    TogglePill { label: "Dark Mode"; checked: root.formDark; onToggled: root.formDark = !root.formDark }
                                    TogglePill { label: "Vollbild"; checked: root.formFullscreen; onToggled: root.formFullscreen = !root.formFullscreen }
                                    TogglePill { label: "Ohne Rahmen"; checked: root.formNoDecor; onToggled: root.formNoDecor = !root.formNoDecor }
                                }

                                RowLayout {
                                    Layout.topMargin: 10; spacing: 10
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        Layout.preferredHeight: 34; Layout.preferredWidth: 104; radius: Theme.radiusSm
                                        color: Theme.surface; border.color: Theme.border; border.width: 1
                                        Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "apps" }
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 34; Layout.preferredWidth: 152; radius: Theme.radiusSm
                                        color: root.busy ? Theme.surfaceActive : Theme.accent
                                        Text { anchors.centerIn: parent; text: root.busy ? "Arbeite …" : (root.editing ? "Speichern" : "App erstellen"); color: root.busy ? Theme.textMuted : Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; enabled: !root.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.submitForm() }
                                    }
                                }
                            }
                        }

                        // Doctor page (structured cards + one-click fix actions)
                        Flickable {
                            visible: root.page === "doctor"
                            anchors.fill: parent; anchors.margins: 20
                            contentHeight: docCol.implicitHeight + 16; clip: true
                            ColumnLayout {
                                id: docCol
                                width: parent.width
                                spacing: 8

                                // Summary banner
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 46
                                    radius: Theme.radiusMd
                                    color: root.doctorChromiumOk ? Theme.accentSoft : Theme.goldSoft
                                    border.color: root.doctorChromiumOk ? Theme.accent : Theme.gold
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.busy ? "Prüfe System …"
                                                  : (root.doctorChromiumOk
                                                     ? "Chromium-Backend einsatzbereit · Tauri-Pakete sind optional."
                                                     : "Kein Chromium-Browser gefunden — bitte Chromium installieren oder Tauri nutzen.")
                                            color: root.doctorChromiumOk ? Theme.accent : Theme.gold
                                            font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold
                                        }
                                        IconBtn {
                                            iconName: "refresh"; tip: "Neu prüfen"
                                            tintColor: root.doctorChromiumOk ? Theme.accent : Theme.gold
                                            onClicked: root.runHelper({ op: "doctor" })
                                        }
                                    }
                                }

                                Repeater {
                                    model: root.doctorChecks
                                    Rectangle {
                                        id: dc
                                        required property var modelData
                                        readonly property color dotColor: modelData.level === "ok" ? Theme.accent
                                                                          : (modelData.level === "warn" ? Theme.gold
                                                                             : (modelData.level === "error" ? Theme.danger : Theme.textDim))
                                        Layout.fillWidth: true
                                        implicitHeight: dcRow.implicitHeight + 20
                                        radius: Theme.radiusSm
                                        color: Theme.surface
                                        border.color: modelData.level === "error" ? Theme.danger : Theme.borderSubtle
                                        border.width: 1

                                        RowLayout {
                                            id: dcRow
                                            anchors.fill: parent; anchors.margins: 12; spacing: 12

                                            Rectangle {
                                                Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4
                                                Layout.alignment: Qt.AlignTop; Layout.topMargin: 5
                                                color: dc.dotColor
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 2
                                                RowLayout {
                                                    spacing: 8
                                                    Text {
                                                        text: dc.modelData.name
                                                        color: Theme.text; font.family: Theme.fontSans
                                                        font.pixelSize: Math.max(9, 12 + Theme.fontOffset); font.weight: Font.DemiBold
                                                    }
                                                    Text {
                                                        visible: dc.modelData.detail !== ""
                                                        text: dc.modelData.detail
                                                        color: Theme.textDim; font.family: Theme.fontMono
                                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                        elide: Text.ElideMiddle; Layout.fillWidth: true
                                                    }
                                                }
                                                Text {
                                                    visible: dc.modelData.hint !== ""
                                                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                    text: dc.modelData.hint
                                                    color: Theme.textMuted; font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                }
                                            }

                                            Rectangle {
                                                visible: Boolean(dc.modelData.fixCmd)
                                                Layout.preferredHeight: 28
                                                Layout.preferredWidth: fixLbl.implicitWidth + 18
                                                radius: Theme.radiusSm
                                                color: fixMa.containsMouse ? Theme.accentSoft : Theme.bg
                                                border.color: Theme.accent; border.width: 1
                                                Text {
                                                    id: fixLbl; anchors.centerIn: parent
                                                    text: dc.modelData.fixLabel || "Beheben"
                                                    color: Theme.accent; font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold
                                                }
                                                MouseArea {
                                                    id: fixMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.runFixCommand(dc.modelData.fixCmd, dc.modelData.fixLabel)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Delete confirmation modal
                        Rectangle {
                            visible: root.confirmDeleteApp !== null
                            anchors.fill: parent
                            color: "#99000000"
                            z: 60
                            MouseArea { anchors.fill: parent; onClicked: root.confirmDeleteApp = null }
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(440, parent.width - 40)
                                height: 156
                                radius: Theme.radiusMd
                                color: Theme.bg
                                border.color: Theme.border
                                border.width: 1
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 18; spacing: 10
                                    Text {
                                        text: root.confirmDeleteApp ? ("„" + root.confirmDeleteApp.name + "“ entfernen?") : ""
                                        color: Theme.text; font.family: Theme.fontSans
                                        font.pixelSize: Math.max(10, 14 + Theme.fontOffset); font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        text: "Desktop-Eintrag, Icon und (bei isoliertem Profil) gespeicherte App-Daten werden entfernt."
                                        color: Theme.textMuted; font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    }
                                    Item { Layout.fillHeight: true }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            Layout.preferredHeight: 30; Layout.preferredWidth: 96; radius: Theme.radiusSm
                                            color: Theme.surface; border.color: Theme.border; border.width: 1
                                            Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.confirmDeleteApp = null }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 30; Layout.preferredWidth: 108; radius: Theme.radiusSm
                                            color: Theme.danger
                                            Text { anchors.centerIn: parent; text: "Entfernen"; color: "#ffffff"; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var id = root.confirmDeleteApp ? root.confirmDeleteApp.id : "";
                                                    root.confirmDeleteApp = null;
                                                    if (id) root.runHelper({ op: "remove", id: id });
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Toast pill
                        Rectangle {
                            visible: root.toastText !== ""
                            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                            height: 30; width: toastLbl.implicitWidth + 24; radius: height / 2
                            color: Theme.bg; border.color: Theme.accent; border.width: 1
                            Text { id: toastLbl; anchors.centerIn: parent; text: root.toastText; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                        }
                    }
                }
            }
        }
    }
}
