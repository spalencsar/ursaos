// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Netzwerk-Laufwerke — Taiga §3.14 2-column GUI for netmount (NFS/SMB)
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "."

ShellRoot {
    id: root

    property string activePage: "drives" // "drives" | "add" | "doctor"
    property var entries: []
    property var envTools: ({ netmount: true, mountNfs: true, mountCifs: true, pkexec: true, gum: true })
    property string userHome: "/home"
    property int userUid: 1000
    property int userGid: 1000

    property bool loading: false
    property bool busy: false
    property string statusMsg: ""
    property bool statusError: false

    // Delete confirmation modal
    property bool confirmDeleteOpen: false
    property string confirmDeleteTarget: ""

    // Add form state
    property string formType: "nfs" // "nfs" | "smb"
    property string formSource: ""
    property string formTarget: ""
    property bool formRo: false
    property string formVers: "" // "" = Auto (Probe)
    property string formIdle: ""
    property string formOptions: ""
    property bool formGuest: false
    property string formUser: ""
    property string formDomain: ""
    property string formPassword: ""

    // Pending stdin payloads
    property string pendingPrivPayload: ""

    // Live theme sync from ~/.config/ursaos/theme.json
    FileView {
        id: themeFile
        path: Quickshell.env("HOME") + "/.config/ursaos/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var data = JSON.parse(text());
                if (data.theme) Theme.applyPalette(data.theme);
                if (data.fontSans) Theme.fontSans = data.fontSans;
                if (data.fontMono) Theme.fontMono = data.fontMono;
                if (typeof data.fontOffset === "number") Theme.fontOffset = data.fontOffset;
                if (typeof data.cornerRadius === "number") Theme.cornerRadius = data.cornerRadius;
            } catch (e) {}
        }
    }

    function showToast(msg, isErr) {
        root.statusMsg = msg;
        root.statusError = !!isErr;
        toastTimer.restart();
    }

    Timer {
        id: toastTimer
        interval: 6000
        onTriggered: root.statusMsg = ""
    }

    function refreshAll() {
        root.loading = true;
        if (listProc.running) listProc.running = false;
        listProc.running = true;
        if (!envProc.running) envProc.running = true;
    }

    function runPrivileged(payload) {
        if (root.busy) return;
        root.busy = true;
        root.pendingPrivPayload = JSON.stringify(payload) + "\n";
        if (privProc.running) privProc.running = false;
        privProc.running = true;
    }

    function resetForm() {
        root.formSource = "";
        root.formTarget = "";
        root.formRo = false;
        root.formVers = "";
        root.formIdle = "";
        root.formOptions = "";
        root.formGuest = false;
        root.formUser = "";
        root.formDomain = "";
        root.formPassword = "";
    }

    function submitAdd() {
        var src = root.formSource.trim();
        var tgt = root.formTarget.trim();
        if (!src || !tgt) {
            showToast("Bitte Quelle und Mountpoint angeben.", true);
            return;
        }
        var payload = {
            sub: "add",
            type: root.formType,
            source: src,
            target: tgt,
            ro: root.formRo,
            vers: root.formVers,
            idleTimeout: root.formIdle.trim(),
            options: root.formOptions.trim(),
            uid: root.userUid,
            gid: root.userGid
        };
        if (root.formType === "smb") {
            payload.guest = root.formGuest;
            payload.username = root.formUser.trim();
            payload.domain = root.formDomain.trim();
            payload.password = root.formPassword;
            if (!root.formGuest && (!payload.username || !payload.password)) {
                showToast("Für SMB bitte Benutzername & Passwort eingeben (oder Gast aktivieren).", true);
                return;
            }
        }
        runPrivileged(payload);
    }

    function openInFiles(target) {
        Quickshell.execDetached(["ursaos-files", target]);
    }

    function openTerminalTui() {
        Quickshell.execDetached(["kitty", "-e", "netmount", "tui"]);
    }

    Process {
        id: listProc
        command: ["python3", "/usr/share/ursaos/netmount/netmount_helper.py"]
        stdinEnabled: true
        onStarted: write(JSON.stringify({ op: "list" }) + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    var res = JSON.parse(text);
                    if (res.ok && res.entries) root.entries = res.entries;
                } catch (e) {}
            }
        }
        onExited: root.loading = false
    }

    Process {
        id: envProc
        command: ["python3", "/usr/share/ursaos/netmount/netmount_helper.py"]
        stdinEnabled: true
        onStarted: write(JSON.stringify({ op: "env" }) + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = JSON.parse(text);
                    if (res.ok) {
                        if (res.tools) root.envTools = res.tools;
                        if (res.home) root.userHome = res.home;
                        if (typeof res.uid === "number") root.userUid = res.uid;
                        if (typeof res.gid === "number") root.userGid = res.gid;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: privProc
        command: ["pkexec", "python3", "/usr/share/ursaos/netmount/netmount_helper.py", "--privileged"]
        stdinEnabled: true
        property string outBuf: ""
        property string errBuf: ""
        onStarted: {
            outBuf = "";
            errBuf = "";
            if (root.pendingPrivPayload.length > 0) {
                write(root.pendingPrivPayload);
                root.pendingPrivPayload = "";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: privProc.outBuf = text
        }
        stderr: StdioCollector {
            onStreamFinished: privProc.errBuf = text
        }
        onExited: function(code) {
            root.busy = false;
            root.formPassword = "";
            var raw = (privProc.outBuf || "").trim();
            if (raw.length > 0) {
                try {
                    var res = JSON.parse(raw.split("\n").pop());
                    if (res.ok) {
                        showToast(res.message || "Aktion abgeschlossen.", false);
                        if (root.activePage === "add") {
                            resetForm();
                            root.activePage = "drives";
                        }
                        refreshAll();
                        return;
                    } else {
                        showToast(res.error || "Aktion fehlgeschlagen.", true);
                        return;
                    }
                } catch (e) {}
            }
            if (code === 126 || code === 127) {
                showToast("Authentifizierung abgebrochen.", true);
            } else {
                var e = (privProc.errBuf || "").trim();
                showToast(e.length > 0 ? e : "Aktion fehlgeschlagen (Code " + code + ").", true);
            }
        }
    }

    Component.onCompleted: refreshAll()

    // Reusable compact icon button with hover tooltip
    component IconBtn: Rectangle {
        id: iconBtn
        property string icon: ""
        property string tip: ""
        property color baseBg: "transparent"
        property color hoverBg: Theme.surfaceHover
        property color iconColor: Theme.textMuted
        property bool circular: false
        signal clicked()

        width: 30
        height: 30
        radius: circular ? 15 : Theme.radiusSm
        color: ma.containsMouse ? hoverBg : baseBg
        border.color: ma.containsMouse && baseBg === "transparent" ? Theme.borderSubtle : "transparent"
        border.width: 1

        Text {
            anchors.centerIn: parent
            text: iconBtn.icon
            color: iconBtn.iconColor
            font.family: Theme.fontSans
            font.pixelSize: Math.max(10, 14 + Theme.fontOffset)
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: iconBtn.clicked()
        }

        ToolTip.visible: ma.containsMouse && iconBtn.tip.length > 0
        ToolTip.delay: 450
        ToolTip.text: iconBtn.tip
    }

    // Reusable pill toggle for Flow containers (explicit width/height/implicit*)
    component TogglePill: Rectangle {
        property string label: ""
        property bool active: false
        signal clicked()

        implicitWidth: pillLbl.implicitWidth + 22
        implicitHeight: 28
        width: implicitWidth
        height: implicitHeight
        radius: 14
        color: active ? Theme.accentSoft : (tpMa.containsMouse ? Theme.surfaceHover : Theme.surface)
        border.color: active ? Theme.accent : Theme.borderSubtle
        border.width: 1

        Text {
            id: pillLbl
            anchors.centerIn: parent
            text: parent.label
            color: parent.active ? Theme.accent : Theme.textMuted
            font.family: Theme.fontSans
            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
            font.weight: parent.active ? Font.DemiBold : Font.Normal
        }

        MouseArea {
            id: tpMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    component NavItem: Rectangle {
        property string pageId: ""
        property string label: ""
        property string badge: ""
        readonly property bool isActive: root.activePage === pageId

        Layout.fillWidth: true
        height: 36
        radius: Theme.radiusSm
        color: isActive ? Theme.surfaceActive : (niMa.containsMouse ? Theme.surfaceHover : "transparent")

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8

            Rectangle {
                width: 3
                height: 16
                radius: 2
                color: parent.parent.isActive ? Theme.accent : "transparent"
            }
            Text {
                text: parent.parent.label
                color: parent.parent.isActive ? Theme.text : Theme.textMuted
                font.family: Theme.fontSans
                font.pixelSize: Math.max(10, 13 + Theme.fontOffset)
                font.weight: parent.parent.isActive ? Font.DemiBold : Font.Normal
                Layout.fillWidth: true
            }
            Rectangle {
                visible: parent.parent.badge.length > 0
                implicitWidth: Math.max(20, bLbl.implicitWidth + 10)
                height: 18
                radius: 9
                color: parent.parent.isActive ? Theme.accentSoft : Theme.bg
                Text {
                    id: bLbl
                    anchors.centerIn: parent
                    text: parent.parent.parent.badge
                    color: parent.parent.parent.isActive ? Theme.accent : Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                }
            }
        }

        MouseArea {
            id: niMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activePage = parent.pageId
        }
    }

    component FormField: ColumnLayout {
        property string label: ""
        property string hint: ""
        property string placeholder: ""
        property string value: ""
        property bool isPassword: false
        signal edited(string val)

        Layout.fillWidth: true
        spacing: 5

        Text {
            text: parent.label
            color: Theme.textMuted
            font.family: Theme.fontSans
            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
            font.weight: Font.Medium
        }
        TextField {
            id: tf
            Layout.fillWidth: true
            implicitHeight: 38
            text: parent.value
            placeholderText: parent.placeholder
            placeholderTextColor: Theme.textDim
            echoMode: parent.isPassword ? TextInput.Password : TextInput.Normal
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: Math.max(10, 12 + Theme.fontOffset)
            leftPadding: 12
            rightPadding: 12
            background: Rectangle {
                radius: Theme.radiusSm
                color: Theme.bg
                border.color: tf.activeFocus ? Theme.accent : Theme.borderSubtle
                border.width: 1
            }
            onTextEdited: parent.edited(text)
        }
        Text {
            visible: parent.hint.length > 0
            text: parent.hint
            color: Theme.textDim
            font.family: Theme.fontSans
            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }

    FloatingWindow {
        id: win
        title: "Netzwerk-Laufwerke"
        implicitWidth: 920
        implicitHeight: 610
        minimumSize: Qt.size(720, 460)
        color: "transparent"

        Rectangle {
            id: shellFrame
            anchors.fill: parent
            radius: 18
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Left Sidebar
                Rectangle {
                    Layout.preferredWidth: 224
                    Layout.fillHeight: true
                    color: Theme.surface
                    radius: 17

                    // Square off right edge of sidebar
                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: 18
                        color: Theme.surface
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 12
                            spacing: 10
                            Rectangle {
                                width: 28
                                height: 28
                                radius: 8
                                color: Theme.accentSoft
                                border.color: Theme.accent
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "⇄"
                                    color: Theme.accent
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                }
                            }
                            ColumnLayout {
                                spacing: 0
                                Text {
                                    text: "Laufwerke"
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(11, 14 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: "NFS & SMB"
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                            }
                        }

                        NavItem {
                            pageId: "drives"
                            label: "Laufwerke"
                            badge: root.entries.length > 0 ? String(root.entries.length) : ""
                        }
                        NavItem {
                            pageId: "add"
                            label: "Hinzufügen"
                        }
                        NavItem {
                            pageId: "doctor"
                            label: "Systemcheck"
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Theme.borderSubtle
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 34
                            radius: Theme.radiusSm
                            color: tuiMa.containsMouse ? Theme.surfaceHover : "transparent"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8
                                Text {
                                    text: ">_"
                                    color: Theme.gold
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                    font.weight: Font.Bold
                                }
                                Text {
                                    text: "Terminal-Assistent"
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                    Layout.fillWidth: true
                                }
                            }
                            MouseArea {
                                id: tuiMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openTerminalTui()
                            }
                        }
                    }
                }

                // 1px vertical divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: Theme.borderSubtle
                }

                // Right Content Column
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Header (52px)
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 14
                            spacing: 10

                            Text {
                                text: root.activePage === "drives" ? "Eingerichtete Freigaben"
                                    : (root.activePage === "add" ? "Freigabe hinzufügen" : "Systemcheck")
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(12, 15 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                            }

                            IconBtn {
                                icon: "↻"
                                tip: "Aktualisieren"
                                onClicked: root.refreshAll()
                            }

                            Rectangle {
                                visible: root.activePage === "drives"
                                implicitWidth: newLbl.implicitWidth + 24
                                height: 30
                                radius: 15
                                color: newMa.containsMouse ? Theme.accent : Theme.accentSoft
                                border.color: Theme.accent
                                border.width: 1
                                Text {
                                    id: newLbl
                                    anchors.centerIn: parent
                                    text: "+ Hinzufügen"
                                    color: newMa.containsMouse ? Theme.accentText : Theme.accent
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    id: newMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activePage = "add"
                                }
                            }

                            IconBtn {
                                icon: "×"
                                tip: "Schließen"
                                circular: true
                                baseBg: Theme.surface
                                hoverBg: Theme.dangerSoft
                                iconColor: Theme.textMuted
                                onClicked: Qt.quit()
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Theme.borderSubtle
                        }
                    }

                    // Toast banner
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.leftMargin: 20
                        Layout.rightMargin: 20
                        Layout.topMargin: 12
                        visible: root.statusMsg.length > 0
                        implicitHeight: toastText.implicitHeight + 18
                        radius: Theme.radiusSm
                        color: root.statusError ? Theme.dangerSoft : Theme.accentSoft
                        border.color: root.statusError ? Theme.danger : Theme.accent
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8
                            Text {
                                id: toastText
                                text: root.statusMsg
                                color: root.statusError ? Theme.danger : Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "×"
                                color: Theme.textMuted
                                font.pixelSize: 14
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.statusMsg = ""
                                }
                            }
                        }
                    }

                    // Pages
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // PAGE: DRIVES
                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 20
                            visible: root.activePage === "drives"
                            contentHeight: drivesCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: drivesCol
                                width: parent.width
                                spacing: 10

                                // Empty state
                                Rectangle {
                                    Layout.fillWidth: true
                                    visible: root.entries.length === 0 && !root.loading
                                    implicitHeight: emptyCol.implicitHeight + 48
                                    radius: Theme.radiusMd
                                    color: Theme.surface
                                    border.color: Theme.borderSubtle
                                    border.width: 1

                                    ColumnLayout {
                                        id: emptyCol
                                        anchors.centerIn: parent
                                        spacing: 8
                                        Text {
                                            text: "Keine Netzwerk-Laufwerke eingerichtet"
                                            color: Theme.text
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(11, 14 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                        Text {
                                            text: "Lege NFS- oder SMB-Freigaben als systemd-Automount in /etc/fstab an."
                                            color: Theme.textDim
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                        Rectangle {
                                            Layout.topMargin: 8
                                            Layout.alignment: Qt.AlignHCenter
                                            implicitWidth: emptyBtnLbl.implicitWidth + 28
                                            height: 34
                                            radius: 17
                                            color: Theme.accent
                                            Text {
                                                id: emptyBtnLbl
                                                anchors.centerIn: parent
                                                text: "+ Erste Freigabe anlegen"
                                                color: Theme.accentText
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                                font.weight: Font.DemiBold
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activePage = "add"
                                            }
                                        }
                                    }
                                }

                                Repeater {
                                    model: root.entries
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: cardCol.implicitHeight + 28
                                        radius: Theme.radiusMd
                                        color: Theme.surface
                                        border.color: modelData.mounted ? Theme.accent : Theme.borderSubtle
                                        border.width: 1

                                        ColumnLayout {
                                            id: cardCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 14
                                            spacing: 10

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                Rectangle {
                                                    implicitWidth: typeLbl.implicitWidth + 14
                                                    height: 22
                                                    radius: 6
                                                    color: modelData.type === "nfs" ? Theme.accentSoft : Theme.goldSoft
                                                    Text {
                                                        id: typeLbl
                                                        anchors.centerIn: parent
                                                        text: (modelData.type || "nfs").toUpperCase()
                                                        color: modelData.type === "nfs" ? Theme.accent : Theme.gold
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                        font.weight: Font.Bold
                                                    }
                                                }

                                                Text {
                                                    text: modelData.target
                                                    color: Theme.text
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: Math.max(11, 13 + Theme.fontOffset)
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideMiddle
                                                    Layout.fillWidth: true
                                                }

                                                RowLayout {
                                                    spacing: 5
                                                    Rectangle {
                                                        width: 7
                                                        height: 7
                                                        radius: 4
                                                        color: modelData.mounted ? Theme.accent : Theme.textDim
                                                    }
                                                    Text {
                                                        text: modelData.mounted ? "Verbunden" : (modelData.automount ? "Automount bereit" : "Getrennt")
                                                        color: modelData.mounted ? Theme.accent : Theme.textMuted
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                    }
                                                }
                                            }

                                            Text {
                                                text: modelData.source
                                                color: Theme.textDim
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                elide: Text.ElideMiddle
                                                Layout.fillWidth: true
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                Rectangle {
                                                    implicitWidth: rwLbl.implicitWidth + 12
                                                    height: 20
                                                    radius: 6
                                                    color: Theme.bg
                                                    Text {
                                                        id: rwLbl
                                                        anchors.centerIn: parent
                                                        text: modelData.ro ? "RO" : "RW"
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                    }
                                                }
                                                Rectangle {
                                                    visible: (modelData.vers || "").length > 0
                                                    implicitWidth: vLbl.implicitWidth + 12
                                                    height: 20
                                                    radius: 6
                                                    color: Theme.bg
                                                    Text {
                                                        id: vLbl
                                                        anchors.centerIn: parent
                                                        text: "v" + (modelData.vers || "")
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                    }
                                                }
                                                Rectangle {
                                                    visible: (modelData.idleTimeout || "").length > 0
                                                    implicitWidth: idlLbl.implicitWidth + 12
                                                    height: 20
                                                    radius: 6
                                                    color: Theme.bg
                                                    Text {
                                                        id: idlLbl
                                                        anchors.centerIn: parent
                                                        text: "Idle " + (modelData.idleTimeout || "")
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    implicitWidth: openLbl.implicitWidth + 18
                                                    height: 28
                                                    radius: 7
                                                    color: openMa.containsMouse ? Theme.surfaceHover : Theme.bg
                                                    border.color: Theme.borderSubtle
                                                    border.width: 1
                                                    Text {
                                                        id: openLbl
                                                        anchors.centerIn: parent
                                                        text: "In Dateien öffnen"
                                                        color: Theme.text
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                    }
                                                    MouseArea {
                                                        id: openMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.openInFiles(modelData.target)
                                                    }
                                                }

                                                Rectangle {
                                                    implicitWidth: mntLbl.implicitWidth + 18
                                                    height: 28
                                                    radius: 7
                                                    color: mntMa.containsMouse ? Theme.accentSoft : Theme.bg
                                                    border.color: Theme.borderSubtle
                                                    border.width: 1
                                                    Text {
                                                        id: mntLbl
                                                        anchors.centerIn: parent
                                                        text: modelData.mounted ? "Aushängen" : "Einhängen"
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                    }
                                                    MouseArea {
                                                        id: mntMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.runPrivileged({
                                                            sub: modelData.mounted ? "unmount" : "mount",
                                                            target: modelData.target
                                                        })
                                                    }
                                                }

                                                IconBtn {
                                                    icon: "×"
                                                    tip: "Freigabe entfernen"
                                                    baseBg: Theme.bg
                                                    hoverBg: Theme.dangerSoft
                                                    iconColor: Theme.danger
                                                    onClicked: {
                                                        root.confirmDeleteTarget = modelData.target;
                                                        root.confirmDeleteOpen = true;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // PAGE: ADD
                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 20
                            visible: root.activePage === "add"
                            contentHeight: addCol.implicitHeight + 20
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: addCol
                                width: parent.width
                                spacing: 14

                                // Protocol toggle
                                ColumnLayout {
                                    spacing: 6
                                    Text {
                                        text: "Protokoll"
                                        color: Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                        font.weight: Font.Medium
                                    }
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        TogglePill {
                                            label: "NFS (Linux / NAS)"
                                            active: root.formType === "nfs"
                                            onClicked: { root.formType = "nfs"; root.formVers = ""; }
                                        }
                                        TogglePill {
                                            label: "SMB / CIFS (Windows / Samba)"
                                            active: root.formType === "smb"
                                            onClicked: { root.formType = "smb"; root.formVers = ""; }
                                        }
                                    }
                                }

                                FormField {
                                    label: "Quelle"
                                    placeholder: root.formType === "nfs" ? "10.10.10.2:/volume1/backup" : "//10.10.10.2/backup"
                                    hint: root.formType === "nfs"
                                        ? "Format: host:/absoluter/pfad (IPv6 in eckigen Klammern)"
                                        : "Format: //host/freigabe (IPv6 in eckigen Klammern)"
                                    value: root.formSource
                                    onEdited: function(v) { root.formSource = v; }
                                }

                                FormField {
                                    label: "Mountpoint"
                                    placeholder: "/mnt/nas"
                                    hint: "Absoluter Pfad. Wird erstellt, falls nicht vorhanden (muss leer sein)."
                                    value: root.formTarget
                                    onEdited: function(v) { root.formTarget = v; }
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    TogglePill {
                                        label: "/mnt/nas"
                                        active: root.formTarget === "/mnt/nas"
                                        onClicked: root.formTarget = "/mnt/nas"
                                    }
                                    TogglePill {
                                        label: "/mnt/backup"
                                        active: root.formTarget === "/mnt/backup"
                                        onClicked: root.formTarget = "/mnt/backup"
                                    }
                                    TogglePill {
                                        label: root.userHome + "/NAS"
                                        active: root.formTarget === root.userHome + "/NAS"
                                        onClicked: root.formTarget = root.userHome + "/NAS"
                                    }
                                }

                                // Access & Version
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 16
                                    ColumnLayout {
                                        spacing: 6
                                        Text {
                                            text: "Zugriff"
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                            font.weight: Font.Medium
                                        }
                                        Flow {
                                            spacing: 8
                                            TogglePill { label: "Lesen & Schreiben"; active: !root.formRo; onClicked: root.formRo = false }
                                            TogglePill { label: "Nur lesen"; active: root.formRo; onClicked: root.formRo = true }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        text: "Version"
                                        color: Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                        font.weight: Font.Medium
                                    }
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        TogglePill { label: "Auto (Probe)"; active: root.formVers === ""; onClicked: root.formVers = "" }
                                        Repeater {
                                            model: root.formType === "nfs" ? ["4.2", "4.1", "4", "3"] : ["3.1.1", "3.0", "2.1"]
                                            delegate: TogglePill {
                                                required property string modelData
                                                label: "v" + modelData
                                                active: root.formVers === modelData
                                                onClicked: root.formVers = modelData
                                            }
                                        }
                                    }
                                }

                                // SMB Auth Section
                                Rectangle {
                                    visible: root.formType === "smb"
                                    Layout.fillWidth: true
                                    implicitHeight: smbCol.implicitHeight + 28
                                    radius: Theme.radiusMd
                                    color: Theme.surface
                                    border.color: Theme.borderSubtle
                                    border.width: 1

                                    ColumnLayout {
                                        id: smbCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 14
                                        spacing: 10

                                        Text {
                                            text: "SMB-Anmeldung"
                                            color: Theme.text
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(10, 13 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                        }

                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: 8
                                            TogglePill { label: "Benutzer & Passwort"; active: !root.formGuest; onClicked: root.formGuest = false }
                                            TogglePill { label: "Gastzugang"; active: root.formGuest; onClicked: root.formGuest = true }
                                        }

                                        RowLayout {
                                            visible: !root.formGuest
                                            Layout.fillWidth: true
                                            spacing: 12
                                            FormField {
                                                label: "Benutzername"
                                                placeholder: "sebastian"
                                                value: root.formUser
                                                onEdited: function(v) { root.formUser = v; }
                                            }
                                            FormField {
                                                label: "Domäne (optional)"
                                                placeholder: "WORKGROUP"
                                                value: root.formDomain
                                                onEdited: function(v) { root.formDomain = v; }
                                            }
                                        }

                                        FormField {
                                            visible: !root.formGuest
                                            label: "Passwort"
                                            isPassword: true
                                            placeholder: "••••••••"
                                            hint: "Wird per stdin an pkexec übergeben und root-geschützt (0600) unter /etc/netmount/credentials gespeichert."
                                            value: root.formPassword
                                            onEdited: function(v) { root.formPassword = v; }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12
                                    FormField {
                                        label: "Idle-Timeout (optional)"
                                        placeholder: "z.B. 10min (leer = dauerhaft)"
                                        value: root.formIdle
                                        onEdited: function(v) { root.formIdle = v; }
                                    }
                                    FormField {
                                        label: "Zusätzliche Optionen (optional)"
                                        placeholder: "kommagetrennt"
                                        value: root.formOptions
                                        onEdited: function(v) { root.formOptions = v; }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 6
                                    spacing: 10
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        implicitWidth: 104
                                        height: 36
                                        radius: 18
                                        color: Theme.surface
                                        border.color: Theme.borderSubtle
                                        border.width: 1
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Abbrechen"
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { resetForm(); root.activePage = "drives"; }
                                        }
                                    }
                                    Rectangle {
                                        implicitWidth: saveLbl.implicitWidth + 32
                                        height: 36
                                        radius: 18
                                        color: root.busy ? Theme.accentSoft : Theme.accent
                                        Text {
                                            id: saveLbl
                                            anchors.centerIn: parent
                                            text: root.busy ? "Teste & speichere …" : "Prüfen & einrichten"
                                            color: root.busy ? Theme.accent : Theme.accentText
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: !root.busy
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.submitAdd()
                                        }
                                    }
                                }
                            }
                        }

                        // PAGE: DOCTOR / SYSTEMCHECK
                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 20
                            visible: root.activePage === "doctor"
                            contentHeight: docCol.implicitHeight
                            clip: true

                            ColumnLayout {
                                id: docCol
                                width: parent.width
                                spacing: 10

                                Repeater {
                                    model: [
                                        { name: "netmount CLI", ok: !!root.envTools.netmount, desc: "Kern-Skript unter /usr/bin/netmount für fstab-Transaktionen & Locking." },
                                        { name: "NFS-Support (nfs-utils)", ok: !!root.envTools.mountNfs, desc: "Wird für NFS v3 / v4 / v4.1 / v4.2 Freigaben benötigt." },
                                        { name: "SMB-Support (cifs-utils)", ok: !!root.envTools.mountCifs, desc: "Wird für Windows-, Samba- und NAS-SMB-Freigaben benötigt." },
                                        { name: "Polkit (pkexec)", ok: !!root.envTools.pkexec, desc: "Grafische Root-Abfrage für Änderungen an /etc/fstab." },
                                        { name: "gum (Terminal-TUI)", ok: !!root.envTools.gum, desc: "Optional für den interaktiven Terminal-Assistenten (netmount tui)." }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: dRow.implicitHeight + 24
                                        radius: Theme.radiusMd
                                        color: Theme.surface
                                        border.color: modelData.ok ? Theme.borderSubtle : Theme.danger
                                        border.width: 1

                                        RowLayout {
                                            id: dRow
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            spacing: 12
                                            Rectangle {
                                                width: 10
                                                height: 10
                                                radius: 5
                                                color: modelData.ok ? Theme.accent : Theme.danger
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text {
                                                    text: modelData.name
                                                    color: Theme.text
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(10, 13 + Theme.fontOffset)
                                                    font.weight: Font.DemiBold
                                                }
                                                Text {
                                                    text: modelData.desc
                                                    color: Theme.textDim
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                    wrapMode: Text.Wrap
                                                    Layout.fillWidth: true
                                                }
                                            }
                                            Text {
                                                text: modelData.ok ? "Bereit" : "Fehlt"
                                                color: modelData.ok ? Theme.accent : Theme.danger
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Delete confirmation modal
            Rectangle {
                anchors.fill: parent
                visible: root.confirmDeleteOpen
                color: "#aa080b0a"
                radius: 18

                MouseArea { anchors.fill: parent }

                Rectangle {
                    anchors.centerIn: parent
                    width: 420
                    implicitHeight: delCol.implicitHeight + 36
                    radius: 16
                    color: Theme.surface
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: delCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 18
                        spacing: 12

                        Text {
                            text: "Freigabe entfernen?"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(12, 15 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: "Der fstab-Eintrag für " + root.confirmDeleteTarget + " wird ausgehängt und entfernt (Backup unter /etc/fstab.netmount-bak). Deine Daten auf dem Server bleiben unberührt."
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            spacing: 10
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                implicitWidth: 100
                                height: 34
                                radius: 17
                                color: Theme.bg
                                border.color: Theme.borderSubtle
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Abbrechen"
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.confirmDeleteOpen = false
                                }
                            }
                            Rectangle {
                                implicitWidth: 112
                                height: 34
                                radius: 17
                                color: Theme.danger
                                Text {
                                    anchors.centerIn: parent
                                    text: "Entfernen"
                                    color: "#fff"
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var tgt = root.confirmDeleteTarget;
                                        root.confirmDeleteOpen = false;
                                        root.runPrivileged({ sub: "remove", target: tgt });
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
