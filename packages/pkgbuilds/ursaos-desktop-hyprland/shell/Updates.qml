// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Updates — linear 2-column update overview (manual-only, never auto-installs).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "updates"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1

    property real reveal: 0
    property string activePage: "pending" // "pending" | "history"
    property string filterKind: "all" // "all" | "ursaos" | "system"
    property bool checking: false
    property string checkedAt: ""
    property var pendingList: []
    property var historyList: []

    function pageTitle(id) {
        if (id === "pending") return "Ausstehende Updates";
        if (id === "history") return "Verlauf";
        return "Updates";
    }

    function filteredPending() {
        var out = [];
        for (var i = 0; i < win.pendingList.length; i++) {
            var p = win.pendingList[i];
            if (win.filterKind === "all" || (win.filterKind === "ursaos" && p.isUrsa) || (win.filterKind === "system" && !p.isUrsa)) {
                out.push(p);
            }
        }
        return out;
    }

    function checkNow() {
        if (!checkProc.running) {
            win.checking = true;
            checkProc.running = true;
        }
        if (!histProc.running) {
            histProc.running = true;
        }
    }

    function startManualUpdate() {
        win.shellRoot.activePopup = "";
        Quickshell.execDetached([
            "kitty", "-e", "sh", "-c",
            "if command -v ursaos-update >/dev/null 2>&1; then ursaos-update; else sudo pacman -Syu; fi; echo; printf 'Fertig. Enter zum Schliessen... '; read _"
        ]);
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
            checkNow();
        }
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
        id: checkProc
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "def run(cmd):\n" +
            "    try:\n" +
            "        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=15)\n" +
            "        return (r.stdout or '').splitlines()\n" +
            "    except Exception: return []\n" +
            "lines = run(['checkupdates']) if subprocess.run(['which', 'checkupdates'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0 else run(['pacman', '-Qu'])\n" +
            "out = []\n" +
            "for ln in lines:\n" +
            "    parts = ln.strip().split()\n" +
            "    if len(parts) >= 4 and parts[2] == '->':\n" +
            "        name, old, new = parts[0], parts[1], parts[3]\n" +
            "        out.append({'name': name, 'old': old, 'new': new, 'isUrsa': name.startswith('ursaos-')})\n" +
            "out.sort(key=lambda x: (0 if x['isUrsa'] else 1, x['name']))\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    win.pendingList = JSON.parse(line) || [];
                    var now = new Date();
                    win.checkedAt = String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0");
                } catch (e) {}
            }
        }
        onExited: win.checking = false
    }

    Process {
        id: histProc
        command: [
            "python3", "-c",
            "import json, re\n" +
            "out = []\n" +
            "try:\n" +
            "    lines = open('/var/log/pacman.log', encoding='utf-8', errors='ignore').readlines()[-400:]\n" +
            "    for ln in reversed(lines):\n" +
            "        m = re.match(r'^\\[(\\d{4}-\\d{2}-\\d{2})T(\\d{2}:\\d{2}).*?\\] \\[ALPM\\] upgraded (\\S+) \\(([^)]+) -> ([^)]+)\\)', ln)\n" +
            "        if m:\n" +
            "            out.append({'date': m.group(1) + ' ' + m.group(2), 'name': m.group(3), 'old': m.group(4), 'new': m.group(5), 'isUrsa': m.group(3).startswith('ursaos-')})\n" +
            "            if len(out) >= 40: break\n" +
            "except Exception: pass\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try { win.historyList = JSON.parse(line) || []; } catch (e) {}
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

    // Centered 2-column window
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(760, parent.width - 48)
        height: Math.min(500, parent.height - 64)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar
            Rectangle {
                Layout.preferredWidth: 204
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
                        Icon { name: "refresh"; size: 15; color: Theme.accent }
                        Text { text: "Updates"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                    }

                    Text {
                        text: "ÜBERSICHT"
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
                                { id: "pending", label: "Ausstehend", icon: "bolt" },
                                { id: "history", label: "Verlauf", icon: "clock" }
                            ]

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: win.activePage === modelData.id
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
                                    Icon { name: navItem.modelData.icon; size: 14; color: navItem.selected ? Theme.accent : Theme.textMuted }
                                    Text { text: navItem.modelData.label; color: navItem.selected ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: navItem.selected ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                    Rectangle {
                                        visible: navItem.modelData.id === "pending" && win.pendingList.length > 0
                                        Layout.preferredHeight: 18; Layout.preferredWidth: cntLbl.implicitWidth + 10; radius: 9; color: Theme.accentSoft
                                        Text { id: cntLbl; anchors.centerIn: parent; text: String(win.pendingList.length); color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    }
                                }

                                MouseArea {
                                    id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.activePage = navItem.modelData.id
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 46; radius: 9; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 9; spacing: 2
                            Text {
                                text: win.checking ? "Prüfe …" : (win.pendingList.length === 0 ? "System aktuell" : (win.pendingList.length + " Update(s)"))
                                color: win.pendingList.length === 0 ? Theme.accent : Theme.gold
                                font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold
                            }
                            Text {
                                text: win.checkedAt.length > 0 ? ("Geprüft " + win.checkedAt) : "—"
                                color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Area
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Top Header Bar
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 14
                        spacing: 10

                        Text { text: win.pageTitle(win.activePage); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 16 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: refMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: win.checking ? Theme.accent : Theme.textMuted }
                            MouseArea { id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.checkNow() }
                        }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                Flickable {
                    id: bodyFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: pageStack.implicitHeight + 32
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: pageStack
                        width: bodyFlick.width - 40
                        x: 20
                        y: 16
                        spacing: 8

                        // PAGE 1: PENDING
                        ColumnLayout {
                            visible: win.activePage === "pending"
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                visible: win.pendingList.length > 0
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: [
                                        { id: "all", label: "Alle" },
                                        { id: "ursaos", label: "UrsaOS" },
                                        { id: "system", label: "Arch / System" }
                                    ]
                                    Rectangle {
                                        id: fChip; required property var modelData
                                        readonly property bool active: win.filterKind === modelData.id
                                        Layout.preferredHeight: 26; width: fLbl.implicitWidth + 18; radius: Theme.radiusSm
                                        color: active ? Theme.accentSoft : Theme.surface
                                        border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                        Text { id: fLbl; anchors.centerIn: parent; text: fChip.modelData.label; color: fChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.filterKind = fChip.modelData.id }
                                    }
                                }
                            }

                            Rectangle {
                                visible: !win.checking && win.filteredPending().length === 0
                                Layout.fillWidth: true; implicitHeight: 92; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                ColumnLayout {
                                    anchors.centerIn: parent; spacing: 6
                                    Icon { Layout.alignment: Qt.AlignHCenter; name: "check"; size: 20; color: Theme.accent }
                                    Text { Layout.alignment: Qt.AlignHCenter; text: "Alles auf dem neuesten Stand"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    Text { Layout.alignment: Qt.AlignHCenter; text: "Keine ausstehenden Pakete gefunden."; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                }
                            }

                            Repeater {
                                model: win.filteredPending()
                                Rectangle {
                                    id: uRow; required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 42; radius: 9; color: Theme.surface; border.color: modelData.isUrsa ? Theme.border : Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                                        Text { text: uRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true; elide: Text.ElideRight }
                                        Rectangle {
                                            visible: uRow.modelData.isUrsa
                                            Layout.preferredHeight: 18; Layout.preferredWidth: 48; radius: 5; color: Theme.goldSoft
                                            Text { anchors.centerIn: parent; text: "UrsaOS"; color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        }
                                        Text { text: uRow.modelData.old + "  →  " + uRow.modelData.new; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                    }
                                }
                            }
                        }

                        // PAGE 2: HISTORY
                        ColumnLayout {
                            visible: win.activePage === "history"
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: win.historyList
                                Rectangle {
                                    id: hRow; required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 42; radius: 9; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 1
                                            Text { text: hRow.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                                            Text { text: hRow.modelData.old + " → " + hRow.modelData.new; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                        }
                                        Text { text: hRow.modelData.date; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Footer: manual-only update trigger
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 16
                        spacing: 10

                        Text {
                            text: "Kein Auto-Install · ein vollständiges pacman -Syu"
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 186
                            radius: Theme.radiusSm
                            color: win.pendingList.length > 0 ? Theme.accent : Theme.surface
                            border.color: win.pendingList.length > 0 ? Theme.accent : Theme.border
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "Update im Terminal starten"
                                color: win.pendingList.length > 0 ? Theme.accentText : Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.startManualUpdate()
                            }
                        }
                    }
                }
            }
        }
    }
}
