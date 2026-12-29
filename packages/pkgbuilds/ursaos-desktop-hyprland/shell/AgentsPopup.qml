// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga AgentsPopup — compact topbar dropdown for installed AI agents.
// Shows only real detected tools, sessions & Ollama status (zero fake quotas).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "agentsPopup"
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
    property bool loading: false
    property var installedAgents: []
    property int runningCount: 0
    property var ollamaModels: []

    function refresh() {
        if (!probeProc.running) {
            popup.loading = true;
            probeProc.running = true;
        }
    }

    function launchAgent(cmd) {
        popup.shellRoot.activePopup = "";
        Quickshell.execDetached(["kitty", "-e", "sh", "-c", cmd]);
    }

    function openManager(page) {
        popup.shellRoot.agentsPage = page || "overview";
        popup.shellRoot.activePopup = "agents";
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
            refresh();
        }
    }

    NumberAnimation {
        id: openAnim
        target: popup
        property: "reveal"
        from: 0
        to: 1
        duration: 130
        easing.type: Easing.OutCubic
    }

    Process {
        id: probeProc
        command: ["python3", "/usr/share/ursaos/shell/collect-agents-usage.py"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    popup.installedAgents = d.installed || [];
                    popup.runningCount = d.running || 0;
                    popup.ollamaModels = d.models || [];
                } catch (e) {}
            }
        }
        onExited: popup.loading = false
    }

    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    // Popover anchored cleanly beneath the topbar right icon cluster
    Rectangle {
        id: card
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Theme.barHeight + Theme.gapPopup
        anchors.rightMargin: 18
        width: 340
        height: Math.min(460, bodyCol.implicitHeight + 2)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: popup.reveal
        transform: Translate { y: -6 * (1 - popup.reveal) }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: bodyCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            spacing: 0

            // Header
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 54

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 10

                    Icon { name: "bot"; size: 17; color: Theme.accent }

                    ColumnLayout {
                        Layout.fillWidth: false
                        spacing: 1
                        Text { text: "Agenten"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                        Text {
                            text: popup.installedAgents.length === 0
                                  ? "Noch keine KI-Tools installiert"
                                  : (popup.installedAgents.length + " installiert · " + popup.runningCount + " aktiv")
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: Theme.radiusSm
                        color: refMa.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.color: Theme.border; border.width: 1
                        Icon { anchors.centerIn: parent; name: "refresh"; size: 12; color: Theme.textMuted }
                        MouseArea { id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.refresh() }
                    }

                    Rectangle {
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: Theme.radiusSm
                        color: addMa.containsMouse ? Theme.surfaceHover : Theme.accent
                        Icon { anchors.centerIn: parent; name: "plus"; size: 13; color: addMa.containsMouse ? Theme.text : Theme.accentText }
                        MouseArea { id: addMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.openManager("install") }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

            // Content
            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: 14
                spacing: 8

                // Empty state when no agent CLIs are installed yet
                ColumnLayout {
                    visible: popup.installedAgents.length === 0
                    Layout.fillWidth: true
                    spacing: 10
                    Layout.topMargin: 6
                    Layout.bottomMargin: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4
                            Text { text: "Bereit für KI-Agenten"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                            Text {
                                Layout.fillWidth: true
                                text: "Installiere Gemini CLI, Claude Code, Codex, OpenCode oder Ollama mit klarer Vorschau im Terminal."
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 9
                        color: Theme.accent
                        Text { anchors.centerIn: parent; text: "KI-Tools öffnen"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: popup.openManager("install") }
                    }
                }

                // Installed agents list with clean 3-column usage bars (real data only)
                Repeater {
                    model: popup.installedAgents

                    Rectangle {
                        id: agCard
                        required property var modelData
                        readonly property var lims: agCard.modelData.limits || []
                        Layout.fillWidth: true
                        implicitHeight: agCol.implicitHeight + 20
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: agCard.modelData.running ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            id: agCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 7

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Icon { name: "bot"; size: 15; color: agCard.modelData.running ? Theme.accent : Theme.textMuted }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    RowLayout {
                                        spacing: 6
                                        Text { text: agCard.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                        Text {
                                            text: (agCard.modelData.plan && agCard.modelData.plan.length > 0) ? agCard.modelData.plan : agCard.modelData.tag
                                            color: Theme.textDim
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        }
                                    }
                                    Text {
                                        text: agCard.modelData.id === "ollama"
                                              ? (popup.ollamaModels.length + " lokale(s) Modell(e)")
                                              : (agCard.modelData.running
                                                 ? "Läuft"
                                                 : (agCard.modelData.sessions7d > 0
                                                    ? ("Heute: " + agCard.modelData.sessions24h + "  ·  7 Tage: " + agCard.modelData.sessions7d)
                                                    : (agCard.modelData.configured ? "Eingerichtet" : "Installiert · Login offen")))
                                        color: agCard.modelData.running ? Theme.accent : Theme.textDim
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: Theme.radiusSm
                                    color: goMa.containsMouse ? Theme.surfaceHover : Theme.bg
                                    border.color: Theme.border; border.width: 1
                                    Icon { anchors.centerIn: parent; name: "terminal"; size: 12; color: Theme.text }
                                    MouseArea {
                                        id: goMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: popup.launchAgent(agCard.modelData.cmd + "; exec fish")
                                    }
                                }
                            }

                            // Clean 3-column quota bars (Label | Progress bar | Reset time — zero overlap)
                            Repeater {
                                model: agCard.lims
                                RowLayout {
                                    id: limRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: limRow.modelData.label
                                        color: Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        Layout.preferredWidth: 70
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        radius: 2
                                        color: Theme.bg
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            radius: 2
                                            width: parent.width * Math.max(0, Math.min(1, (limRow.modelData.percent || 0) / 100.0))
                                            color: (limRow.modelData.percent || 0) >= 85 ? Theme.danger : ((limRow.modelData.percent || 0) >= 65 ? Theme.gold : Theme.accent)
                                        }
                                    }

                                    Text {
                                        text: (limRow.modelData.reset && limRow.modelData.reset.length > 0)
                                              ? limRow.modelData.reset
                                              : (Math.round(limRow.modelData.percent || 0) + " %")
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        horizontalAlignment: Text.AlignRight
                                        Layout.preferredWidth: 72
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }

                // Footer button to open full manager
                Rectangle {
                    visible: popup.installedAgents.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: Theme.radiusSm
                    color: mgrMa.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1
                    Text { anchors.centerIn: parent; text: "Agenten-Manager öffnen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                    MouseArea { id: mgrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.openManager("overview") }
                }
            }
        }
    }
}
