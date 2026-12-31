// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Keepwell — §3.14 2-column Security, Privacy & System Care overlay.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../shell"

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "keepwell"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property real reveal: 0
    property string activeSection: "security" // "security" | "privacy" | "care"
    property bool loading: false
    property string overall: "ok"
    property var counts: ({ action: 0, review: 0, ok: 0, info: 0 })
    property string checkedAt: ""
    property var checks: []
    property string selectedId: ""
    property var confirmItem: null

    readonly property var sectionChecks: {
        var out = [];
        var src = popup.checks || [];
        for (var i = 0; i < src.length; i++) {
            if (src[i].section === popup.activeSection) out.push(src[i]);
        }
        return out;
    }

    function sectionCount(secId) {
        var act = 0;
        var rev = 0;
        var src = popup.checks || [];
        for (var i = 0; i < src.length; i++) {
            if (src[i].section !== secId) continue;
            if (src[i].state === "action") act++;
            else if (src[i].state === "review") rev++;
        }
        return { action: act, review: rev };
    }

    function sectionTitle(secId) {
        if (secId === "privacy") return "Datenschutz";
        if (secId === "care") return "Systempflege";
        return "Sicherheit";
    }

    function stateLabel(st) {
        if (st === "action") return "HANDELN";
        if (st === "review") return "PRÜFEN";
        if (st === "ok") return "OK";
        return "INFO";
    }

    function stateColor(st) {
        if (st === "action") return Theme.danger;
        if (st === "review") return Theme.gold;
        if (st === "ok") return Theme.accent;
        return Theme.textDim;
    }

    function runCheck() {
        if (checkProc.running) return;
        popup.loading = true;
        checkProc.running = true;
    }

    function runInTerminal(cmd) {
        if (!cmd) return;
        popup.confirmItem = null;
        var wrapped = cmd + "; echo ''; read -p 'Fertig. Enter zum Schliessen ... ' _";
        Quickshell.execDetached(["kitty", "--title", "UrsaOS Keepwell", "sh", "-c", wrapped]);
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
            popup.confirmItem = null;
            runCheck();
            Qt.callLater(function() { keyScope.forceActiveFocus(); });
        }
    }

    NumberAnimation {
        id: openAnim
        target: popup
        property: "reveal"
        from: 0
        to: 1
        duration: 140
        easing.type: Easing.OutCubic
    }

    Process {
        id: checkProc
        command: ["python3", "/usr/share/ursaos/keepwell/keepwell-ctl.py", "check"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var obj = JSON.parse(line);
                    if (obj && obj.ok) {
                        popup.overall = String(obj.overall || "ok");
                        popup.counts = obj.counts || { action: 0, review: 0, ok: 0, info: 0 };
                        popup.checkedAt = String(obj.checkedAt || "");
                        popup.checks = Array.isArray(obj.checks) ? obj.checks : [];
                        popup.shellRoot.keepwellState = popup.overall;
                    }
                } catch (e) {}
            }
        }
        onExited: popup.loading = false
    }

    // Click outside to close
    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    Item {
        id: keyScope
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (popup.confirmItem) popup.confirmItem = null;
            else popup.shellRoot.activePopup = "";
        }
    }

    // Main §3.14 2-column centered window
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(780, popup.width - 48)
        height: Math.min(540, popup.height - 80)
        radius: 18
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: popup.reveal
        scale: 0.97 + 0.03 * popup.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // Left sidebar
            Rectangle {
                Layout.preferredWidth: 204
                Layout.fillHeight: true
                radius: 17
                color: Theme.bg

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Layout.bottomMargin: 8

                        Rectangle {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            radius: 9
                            color: popup.overall === "action" ? Theme.dangerSoft : (popup.overall === "review" ? Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.16) : Theme.accentSoft)
                            border.color: popup.stateColor(popup.overall)
                            border.width: 1
                            Icon {
                                anchors.centerIn: parent
                                name: "pulse"
                                size: 15
                                color: popup.stateColor(popup.overall)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text { text: "Keepwell"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                            Text {
                                text: popup.overall === "action" ? "Handeln nötig" : (popup.overall === "review" ? "Hinweise offen" : "Alles gut")
                                color: popup.stateColor(popup.overall)
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            }
                        }
                    }

                    Repeater {
                        model: [
                            { id: "security", label: "Sicherheit", icon: "shield" },
                            { id: "privacy",  label: "Datenschutz", icon: "lock" },
                            { id: "care",     label: "Systempflege", icon: "gauge" }
                        ]

                        Rectangle {
                            id: navBtn
                            required property var modelData
                            readonly property bool active: popup.activeSection === navBtn.modelData.id
                            readonly property var sc: popup.sectionCount(navBtn.modelData.id)
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: Theme.radiusSm
                            color: navBtn.active ? Theme.surfaceActive : (navMa.containsMouse ? Theme.surfaceHover : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8
                                Icon { name: navBtn.modelData.icon; size: 13; color: navBtn.active ? Theme.accent : Theme.textMuted }
                                Text {
                                    text: navBtn.modelData.label
                                    color: navBtn.active ? Theme.text : Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: navBtn.active ? Font.DemiBold : Font.Normal
                                    Layout.fillWidth: true
                                }
                                Rectangle {
                                    visible: navBtn.sc.action > 0 || navBtn.sc.review > 0
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                    radius: 9
                                    color: navBtn.sc.action > 0 ? Theme.dangerSoft : Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.16)
                                    border.color: navBtn.sc.action > 0 ? Theme.danger : Theme.gold
                                    border.width: 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: String(navBtn.sc.action + navBtn.sc.review)
                                        color: navBtn.sc.action > 0 ? Theme.danger : Theme.gold
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    }
                                }
                            }

                            MouseArea {
                                id: navMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.activeSection = navBtn.modelData.id;
                                    popup.confirmItem = null;
                                    listFlick.contentY = 0;
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Text {
                        text: "NEU STARTEN"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 8 + Theme.fontOffset)
                        font.letterSpacing: 0.6
                        Layout.leftMargin: 4
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 5
                        rowSpacing: 5

                        Repeater {
                            model: [
                                { title: "Audio",     cmd: "systemctl --user restart pipewire pipewire-pulse wireplumber" },
                                { title: "Bluetooth", cmd: "sudo systemctl restart bluetooth" },
                                { title: "WLAN",      cmd: "sudo systemctl restart NetworkManager" },
                                { title: "Shell",     cmd: "pkill -f 'quickshell -p /usr/share/ursaos/shell$'; sleep 0.4; nohup env QS_ICON_THEME=Papirus-Dark QT_ICON_THEME=Papirus-Dark quickshell -p /usr/share/ursaos/shell >/tmp/qs.log 2>&1 &" }
                            ]
                            Rectangle {
                                id: rstBtn
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: Theme.radiusSm
                                color: rstMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: rstMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: rstBtn.modelData.title
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                                MouseArea {
                                    id: rstMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.confirmItem = rstBtn.modelData
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: refreshMa.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { name: "refresh"; size: 12; color: popup.loading ? Theme.accent : Theme.textMuted }
                            Text {
                                text: popup.loading ? "Prüfe …" : "Jetzt prüfen"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }
                        }
                        MouseArea {
                            id: refreshMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.runCheck()
                        }
                    }

                    Text {
                        visible: popup.checkedAt.length > 0
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: "Zuletzt: " + popup.checkedAt
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    }
                }
            }

            // 1px vertical divider
            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right content pane
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Header (52px, flush-right circular ×)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 14
                        spacing: 10
                        Text {
                            text: popup.sectionTitle(popup.activeSection)
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 15 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 13
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.activePopup = ""
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Command confirmation bar (shown before running any command)
                Rectangle {
                    visible: popup.confirmItem !== null
                    Layout.fillWidth: true
                    implicitHeight: confCol.implicitHeight + 20
                    color: Theme.surface
                    ColumnLayout {
                        id: confCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        Text {
                            text: popup.confirmItem ? ("Befehl für „" + popup.confirmItem.title + "“:") : ""
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: confCmdTxt.implicitHeight + 12
                            radius: Theme.radiusSm
                            color: Theme.bg
                            border.color: Theme.borderSubtle
                            border.width: 1
                            Text {
                                id: confCmdTxt
                                anchors.fill: parent
                                anchors.margins: 6
                                text: popup.confirmItem ? popup.confirmItem.cmd : ""
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 88
                                Layout.preferredHeight: 28
                                radius: Theme.radiusSm
                                color: Theme.bg
                                border.color: Theme.borderSubtle
                                border.width: 1
                                Text { anchors.centerIn: parent; text: "Abbrechen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: popup.confirmItem = null }
                            }
                            Rectangle {
                                Layout.preferredWidth: 132
                                Layout.preferredHeight: 28
                                radius: Theme.radiusSm
                                color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Im Terminal öffnen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: popup.runInTerminal(popup.confirmItem ? popup.confirmItem.cmd : "") }
                            }
                        }
                    }
                }

                Rectangle { visible: popup.confirmItem !== null; Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Checks list
                Flickable {
                    id: listFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: checksCol.implicitHeight + 28

                    ColumnLayout {
                        id: checksCol
                        x: 16
                        y: 14
                        width: listFlick.width - 32
                        spacing: 8

                        Repeater {
                            model: popup.sectionChecks

                            Rectangle {
                                id: chkRow
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: chkInner.implicitHeight + 20
                                radius: Theme.radiusMd
                                color: Theme.surface
                                border.color: chkRow.modelData.state === "action" ? Theme.danger : (chkRow.modelData.state === "review" ? Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.5) : Theme.borderSubtle)
                                border.width: 1

                                ColumnLayout {
                                    id: chkInner
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Rectangle {
                                            Layout.preferredHeight: 20
                                            Layout.preferredWidth: stLbl.implicitWidth + 12
                                            radius: 10
                                            color: Theme.bg
                                            border.color: popup.stateColor(chkRow.modelData.state)
                                            border.width: 1
                                            Text {
                                                id: stLbl
                                                anchors.centerIn: parent
                                                text: popup.stateLabel(chkRow.modelData.state)
                                                color: popup.stateColor(chkRow.modelData.state)
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 8 + Theme.fontOffset)
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                        Text {
                                            text: chkRow.modelData.title
                                            color: Theme.text
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: chkRow.modelData.summary
                                            color: Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: chkRow.modelData.detail
                                        color: Theme.textDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                        wrapMode: Text.WordWrap
                                    }

                                    RowLayout {
                                        visible: Boolean(chkRow.modelData.cmd && chkRow.modelData.cmd.length > 0)
                                        Layout.fillWidth: true
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            Layout.preferredHeight: 24
                                            Layout.preferredWidth: actTxt.implicitWidth + 16
                                            radius: Theme.radiusSm
                                            color: actMa.containsMouse ? Theme.accentSoft : Theme.bg
                                            border.color: actMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                            border.width: 1
                                            Text {
                                                id: actTxt
                                                anchors.centerIn: parent
                                                text: chkRow.modelData.cmdLabel || "Befehl zeigen"
                                                color: Theme.accent
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                                font.weight: Font.Medium
                                            }
                                            MouseArea {
                                                id: actMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: popup.confirmItem = chkRow.modelData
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
}
