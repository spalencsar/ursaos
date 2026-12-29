// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Snapshots — linear 2-column Btrfs/Snapper manager with Limine sync.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "snapshots"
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
    property string filterKind: "all" // "all" | "manual" | "updates" | "timeline"
    property bool loading: false
    property bool busy: false
    property bool showCreate: false
    property bool confirmDelete: false
    property bool confirmRollback: false
    property bool showDiff: false
    property bool diffLoading: false
    property string statusMsg: ""
    property bool statusIsError: false

    property var snapshots: []
    property int selectedNum: -1
    property var diffLines: []
    property string limineSyncState: "Prüfe …"
    property string diskUsage: "—"
    property string pendingDesc: ""
    property int pendingActionNum: -1
    property string pendingActionKind: "" // "create" | "delete" | "rollback" | "sync"

    function classify(s) {
        var c = String(s.cleanup || "").toLowerCase();
        var d = String(s.description || "").toLowerCase();
        if (c === "timeline" || d === "timeline") return "timeline";
        if (d.indexOf("snap-pac") !== -1 || s.type === "pre" || s.type === "post" || c === "number") return "updates";
        return "manual";
    }

    function kindLabel(kind) {
        if (kind === "timeline") return "Timeline";
        if (kind === "updates") return "Update";
        return "Manuell";
    }

    function countFor(kind) {
        if (kind === "all") return win.snapshots.length;
        var n = 0;
        for (var i = 0; i < win.snapshots.length; i++) {
            if (win.snapshots[i].kind === kind) n++;
        }
        return n;
    }

    function filteredSnapshots() {
        var out = [];
        for (var i = 0; i < win.snapshots.length; i++) {
            var s = win.snapshots[i];
            if (win.filterKind === "all" || s.kind === win.filterKind) out.push(s);
        }
        return out;
    }

    function currentSnap() {
        for (var i = 0; i < win.snapshots.length; i++) {
            if (win.snapshots[i].num === win.selectedNum) return win.snapshots[i];
        }
        return null;
    }

    function setFeedback(msg, isErr) {
        win.statusMsg = msg;
        win.statusIsError = !!isErr;
        feedbackTimer.restart();
    }

    function refresh() {
        if (!listProc.running) {
            win.loading = true;
            listProc.running = true;
        }
        if (!metaProc.running) {
            metaProc.running = true;
        }
    }

    function loadDiff(num) {
        if (num <= 0 || diffProc.running) return;
        win.pendingActionNum = num;
        win.diffLines = [];
        win.diffLoading = true;
        win.showDiff = true;
        diffProc.running = true;
    }

    function runAdminAction(kind, num, desc) {
        if (win.busy || actionProc.running) return;
        win.pendingActionKind = kind;
        win.pendingActionNum = num;
        win.pendingDesc = String(desc || "").trim();
        win.busy = true;
        win.confirmDelete = false;
        win.confirmRollback = false;
        actionProc.running = true;
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            showCreate = false;
            confirmDelete = false;
            confirmRollback = false;
            showDiff = false;
            openAnim.restart();
            refresh();
        }
    }

    Timer {
        id: feedbackTimer
        interval: 4500
        repeat: false
        onTriggered: win.statusMsg = ""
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

    // Load Snapper snapshots via D-Bus (works directly for ALLOW_USERS)
    Process {
        id: listProc
        command: [
            "python3", "-c",
            "import csv, io, json, os, subprocess\n" +
            "env = {**os.environ, 'LC_ALL': 'C'}\n" +
            "r = subprocess.run(['snapper', '-c', 'root', '--csvout', 'list'], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=10)\n" +
            "out = []\n" +
            "if r.returncode == 0 and r.stdout.strip():\n" +
            "    reader = csv.DictReader(io.StringIO(r.stdout))\n" +
            "    for row in reader:\n" +
            "        try: num = int(row.get('number', '0'))\n" +
            "        except Exception: continue\n" +
            "        if num == 0: continue\n" +
            "        out.append({\n" +
            "            'num': num,\n" +
            "            'type': (row.get('type') or 'single').strip(),\n" +
            "            'date': (row.get('date') or '').strip(),\n" +
            "            'user': (row.get('user') or 'root').strip(),\n" +
            "            'cleanup': (row.get('cleanup') or '').strip(),\n" +
            "            'description': (row.get('description') or 'Snapshot').strip(),\n" +
            "            'default': (row.get('default') or '').strip() == 'yes',\n" +
            "            'active': (row.get('active') or '').strip() == 'yes'\n" +
            "        })\n" +
            "out.sort(key=lambda x: x['num'], reverse=True)\n" +
            "print(json.dumps({'ok': r.returncode == 0, 'items': out}))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    var items = d.items || [];
                    for (var i = 0; i < items.length; i++) {
                        items[i].kind = win.classify(items[i]);
                    }
                    win.snapshots = items;
                    if (!d.ok) {
                        win.setFeedback("Snapper-Liste konnte nicht gelesen werden.", true);
                    }
                    if (items.length > 0 && win.currentSnap() === null) {
                        win.selectedNum = items[0].num;
                    }
                } catch (e) {}
            }
        }
        onExited: win.loading = false
    }

    // Load Limine sync status + Btrfs disk usage
    Process {
        id: metaProc
        command: [
            "sh", "-c",
            "echo LIM=$(systemctl is-enabled ursaos-limine-sync.path 2>/dev/null || echo off);" +
            "echo DF=$(df -h / 2>/dev/null | awk 'NR==2{print $3 \" / \" $2 \" (\" $5 \")\"}')"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                if (s.indexOf("LIM=") === 0) {
                    var st = s.substring(4);
                    win.limineSyncState = (st === "enabled" || st === "static") ? "Auto-Sync aktiv" : "Manuell";
                } else if (s.indexOf("DF=") === 0) {
                    var df = s.substring(3);
                    if (df.length > 0) win.diskUsage = df;
                }
            }
        }
    }

    // Load diff between selected snapshot and current system (0)
    Process {
        id: diffProc
        command: [
            "python3", "-c",
            "import json, os, subprocess, sys\n" +
            "num = sys.argv[1]\n" +
            "env = {**os.environ, 'LC_ALL': 'C'}\n" +
            "r = subprocess.run(['snapper', '-c', 'root', 'status', f'{num}..0'], env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=20)\n" +
            "lines = [ln.strip() for ln in (r.stdout or '').splitlines() if ln.strip()]\n" +
            "out = []\n" +
            "for ln in lines[:120]:\n" +
            "    parts = ln.split(' ', 1)\n" +
            "    if len(parts) == 2:\n" +
            "        out.append({'flag': parts[0], 'path': parts[1]})\n" +
            "print(json.dumps({'ok': r.returncode == 0, 'total': len(lines), 'items': out}))\n",
            String(win.pendingActionNum)
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    win.diffLines = d.items || [];
                    if (!d.ok) win.setFeedback("Diff konnte nicht berechnet werden.", true);
                } catch (e) {}
            }
        }
        onExited: win.diffLoading = false
    }

    // Admin actions (create / delete / rollback / Limine sync)
    Process {
        id: actionProc
        command: {
            var k = win.pendingActionKind;
            var n = String(win.pendingActionNum);
            var desc = win.pendingDesc.length > 0 ? win.pendingDesc : "Manueller Snapshot";
            if (k === "create") {
                return ["sh", "-c", "snapper -c root create -d \"$1\" 2>/dev/null || pkexec snapper -c root create -d \"$1\"", "_", desc];
            }
            if (k === "delete") {
                return ["sh", "-c", "snapper -c root delete " + n + " 2>/dev/null || pkexec snapper -c root delete " + n];
            }
            if (k === "rollback") {
                return ["pkexec", "snapper", "-c", "root", "rollback", n];
            }
            if (k === "sync") {
                return ["pkexec", "/usr/bin/ursaos-limine-sync"];
            }
            return ["true"];
        }
        onExited: function(code) {
            win.busy = false;
            var k = win.pendingActionKind;
            if (code === 0) {
                if (k === "create") {
                    win.showCreate = false;
                    createInput.text = "";
                    win.setFeedback("Snapshot erstellt und für Limine vorbereitet.", false);
                    win.refresh();
                } else if (k === "delete") {
                    win.setFeedback("Snapshot #" + win.pendingActionNum + " gelöscht.", false);
                    win.showDiff = false;
                    win.diffLines = [];
                    win.selectedNum = -1;
                    win.refresh();
                } else if (k === "rollback") {
                    win.setFeedback("Rollback auf #" + win.pendingActionNum + " gesetzt — bitte neu starten.", false);
                    win.refresh();
                } else if (k === "sync") {
                    win.setFeedback("Limine-Bootmenü synchronisiert.", false);
                }
            } else {
                win.setFeedback("Aktion abgebrochen oder fehlgeschlagen (Code " + code + ").", true);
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

    // Centered linear 2-column window
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(860, parent.width - 48)
        height: Math.min(560, parent.height - 64)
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

            // Left Sidebar
            Rectangle {
                Layout.preferredWidth: 218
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
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 6
                        spacing: 8
                        Icon { name: "shield"; size: 15; color: Theme.accent }
                        Text { text: "Snapshots"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                    }

                    Text {
                        text: "FILTER"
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
                                { id: "all", label: "Alle Snapshots", icon: "shield" },
                                { id: "manual", label: "Manuell", icon: "plus" },
                                { id: "updates", label: "System-Updates", icon: "refresh" },
                                { id: "timeline", label: "Timeline", icon: "clock" }
                            ]

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: win.filterKind === modelData.id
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
                                    Icon { name: navItem.modelData.icon; size: 13; color: navItem.selected ? Theme.accent : Theme.textMuted }
                                    Text {
                                        text: navItem.modelData.label
                                        color: navItem.selected ? Theme.text : Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                        font.weight: navItem.selected ? Font.DemiBold : Font.Medium
                                        Layout.fillWidth: true
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 18
                                        Layout.preferredWidth: cntLbl.implicitWidth + 10
                                        radius: 9
                                        color: navItem.selected ? Theme.accentSoft : Theme.surface
                                        Text {
                                            id: cntLbl
                                            anchors.centerIn: parent
                                            text: String(win.countFor(navItem.modelData.id))
                                            color: navItem.selected ? Theme.accent : Theme.textDim
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.filterKind = navItem.modelData.id;
                                        win.confirmDelete = false;
                                        win.confirmRollback = false;
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Compact status card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: statusCol.implicitHeight + 20
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            id: statusCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Rectangle { width: 6; height: 6; radius: 3; color: win.limineSyncState.indexOf("Auto") === 0 ? Theme.accent : Theme.gold }
                                Text { text: "Limine"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true }
                                Text { text: win.limineSyncState; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Btrfs /"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true }
                                Text { text: win.diskUsage; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Panel
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Header
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 14
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: false
                            spacing: 1
                            Text { text: "Snapshots"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                            Text { text: "Btrfs · Snapper · Limine OverlayFS"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                        }

                        Item { Layout.fillWidth: true }

                        // Limine sync button
                        Rectangle {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 96
                            radius: Theme.radiusSm
                            color: syncMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            opacity: win.busy ? 0.5 : 1.0
                            Text { anchors.centerIn: parent; text: "Limine-Sync"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                            MouseArea {
                                id: syncMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                enabled: !win.busy
                                onClicked: win.runAdminAction("sync", -1, "")
                            }
                        }

                        // New Snapshot button
                        Rectangle {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 82
                            radius: Theme.radiusSm
                            color: win.showCreate ? Theme.surfaceActive : Theme.accent
                            opacity: win.busy ? 0.5 : 1.0
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Icon { name: "plus"; size: 12; color: win.showCreate ? Theme.text : Theme.accentText }
                                Text { text: "Neu"; color: win.showCreate ? Theme.text : Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                enabled: !win.busy
                                onClicked: {
                                    win.showCreate = !win.showCreate;
                                    if (win.showCreate) createInput.forceActiveFocus();
                                }
                            }
                        }

                        // Refresh button
                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: Theme.radiusSm
                            color: refMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border; border.width: 1
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Theme.textMuted }
                            MouseArea { id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.refresh() }
                        }

                        // Close button
                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Feedback banner
                Rectangle {
                    visible: win.statusMsg.length > 0
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 10
                    implicitHeight: 32
                    radius: Theme.radiusSm
                    color: win.statusIsError ? "#22cf6a62" : Theme.accentSoft
                    border.color: win.statusIsError ? Theme.danger : Theme.accent
                    border.width: 1
                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: Text.AlignVCenter
                        text: win.statusMsg
                        color: win.statusIsError ? Theme.danger : Theme.accent
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        elide: Text.ElideRight
                    }
                }

                // Inline create snapshot bar
                Rectangle {
                    visible: win.showCreate
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 10
                    implicitHeight: 46
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: Theme.accent
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: Theme.bg
                            border.color: Theme.border
                            border.width: 1

                            TextInput {
                                id: createInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                clip: true
                                onAccepted: if (!win.busy) win.runAdminAction("create", -1, text)

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Beschreibung (z. B. Vor Treiber-Test) …"
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    visible: createInput.text.length === 0
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 30; Layout.preferredWidth: 82; radius: Theme.radiusSm; color: Theme.accent
                            Text { anchors.centerIn: parent; text: "Erstellen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !win.busy; onClicked: win.runAdminAction("create", -1, createInput.text) }
                        }
                    }
                }

                // Snapshot list
                ListView {
                    id: snapList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 16
                    Layout.bottomMargin: 10
                    spacing: 5
                    clip: true
                    model: win.filteredSnapshots()

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        readonly property bool selected: win.selectedNum === modelData.num
                        width: snapList.width
                        height: 44
                        radius: Theme.radiusMd
                        color: selected ? Theme.surfaceActive : (rowMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: selected ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 24
                                radius: Theme.radiusSm
                                color: rowItem.selected ? Theme.accentSoft : Theme.bg
                                border.color: rowItem.selected ? Theme.accent : Theme.border
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "#" + rowItem.modelData.num
                                    color: rowItem.selected ? Theme.accent : Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: rowItem.modelData.description
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: rowItem.selected ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: rowItem.modelData.date
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: kLbl.implicitWidth + 14
                                radius: Theme.radiusMd
                                color: rowItem.modelData.kind === "manual" ? Theme.accentSoft : Theme.bg
                                border.color: rowItem.modelData.kind === "manual" ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                Text {
                                    id: kLbl
                                    anchors.centerIn: parent
                                    text: win.kindLabel(rowItem.modelData.kind)
                                    color: rowItem.modelData.kind === "manual" ? Theme.accent : Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.selectedNum = rowItem.modelData.num;
                                win.confirmDelete = false;
                                win.confirmRollback = false;
                                if (win.showDiff) win.loadDiff(rowItem.modelData.num);
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: snapList.count === 0
                        text: win.loading ? "Lade Snapshots …" : "Keine Snapshots in dieser Kategorie."
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                    }
                }

                // Detail panel for selected snapshot
                Rectangle {
                    id: detailCard
                    readonly property var snap: win.currentSnap()
                    visible: snap !== null
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.bottomMargin: 16
                    implicitHeight: win.showDiff ? 198 : 114
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: detailCard.snap ? ("Snapshot #" + detailCard.snap.num + " · " + detailCard.snap.description) : ""
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: detailCard.snap ? (detailCard.snap.date + "  ·  Typ: " + detailCard.snap.type + "  ·  Cleanup: " + (detailCard.snap.cleanup || "keins")) : ""
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                }
                            }

                            // Diff toggle button
                            Rectangle {
                                Layout.preferredHeight: 26; Layout.preferredWidth: 74; radius: Theme.radiusSm
                                color: win.showDiff ? Theme.accentSoft : Theme.bg
                                border.color: win.showDiff ? Theme.accent : Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: win.diffLoading ? "…" : "Änderungen"; color: win.showDiff ? Theme.accent : Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (win.showDiff) {
                                            win.showDiff = false;
                                        } else if (detailCard.snap) {
                                            win.loadDiff(detailCard.snap.num);
                                        }
                                    }
                                }
                            }

                            // Open folder button
                            Rectangle {
                                Layout.preferredHeight: 26; Layout.preferredWidth: 66; radius: Theme.radiusSm
                                color: Theme.bg; border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Öffnen"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (detailCard.snap) Quickshell.execDetached(["xdg-open", "/.snapshots/" + detailCard.snap.num + "/snapshot"])
                                }
                            }

                            // Delete button (2-step inline confirm)
                            Rectangle {
                                Layout.preferredHeight: 26; Layout.preferredWidth: win.confirmDelete ? 88 : 66; radius: Theme.radiusSm
                                color: win.confirmDelete ? "#28cf6a62" : Theme.bg
                                border.color: win.confirmDelete ? Theme.danger : Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: win.confirmDelete ? "Wirklich?" : "Löschen"; color: win.confirmDelete ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    enabled: !win.busy && detailCard.snap !== null
                                    onClicked: {
                                        if (!win.confirmDelete) {
                                            win.confirmDelete = true;
                                            win.confirmRollback = false;
                                        } else {
                                            win.runAdminAction("delete", detailCard.snap.num, "");
                                        }
                                    }
                                }
                            }
                        }

                        // Rollback bar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: !win.showDiff

                            Text {
                                Layout.fillWidth: true
                                text: "Tipp: Im Limine-Menü unter „Snapshots“ testest du diesen Stand gefahrlos per OverlayFS im RAM."
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                wrapMode: Text.WordWrap
                            }

                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: win.confirmRollback ? 132 : 108; radius: Theme.radiusSm
                                color: win.confirmRollback ? Theme.gold : Theme.bg
                                border.color: Theme.gold; border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: win.confirmRollback ? "Rollback bestätigen" : "Wiederherstellen"
                                    color: win.confirmRollback ? Theme.accentText : Theme.gold
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    enabled: !win.busy && detailCard.snap !== null
                                    onClicked: {
                                        if (!win.confirmRollback) {
                                            win.confirmRollback = true;
                                            win.confirmDelete = false;
                                        } else {
                                            win.runAdminAction("rollback", detailCard.snap.num, "");
                                        }
                                    }
                                }
                            }
                        }

                        // Diff view
                        Rectangle {
                            visible: win.showDiff
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.radiusSm
                            color: Theme.bg
                            border.color: Theme.borderSubtle
                            border.width: 1
                            clip: true

                            ListView {
                                anchors.fill: parent
                                anchors.margins: 8
                                clip: true
                                spacing: 2
                                model: win.diffLines

                                delegate: RowLayout {
                                    required property var modelData
                                    width: ListView.view.width
                                    spacing: 8
                                    Text {
                                        text: modelData.flag
                                        color: modelData.flag.indexOf("+") !== -1 ? Theme.accent : (modelData.flag.indexOf("-") !== -1 ? Theme.danger : Theme.gold)
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        Layout.preferredWidth: 42
                                    }
                                    Text {
                                        text: modelData.path
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        elide: Text.ElideMiddle
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: win.diffLines.length === 0
                                text: win.diffLoading ? "Berechne Änderungen …" : "Keine Unterschiede zum aktuellen System."
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }
                    }
                }
            }
        }
    }
}
