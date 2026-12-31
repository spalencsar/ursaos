// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Top Bar — clean, razor-sharp, zero borders/clutter.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

PanelWindow {
    id: barWindow
    required property var shellRoot

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Theme.barHeight
    color: Theme.bgBar

    property string clockText: ""

    function updateClock() {
        var now = new Date();
        var days = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"];
        var months = ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"];
        var hh = String(now.getHours()).padStart(2, "0");
        var mm = String(now.getMinutes()).padStart(2, "0");
        barWindow.clockText = hh + ":" + mm + "  ·  " + days[now.getDay()] + " " + now.getDate() + ". " + months[now.getMonth()];
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: barWindow.updateClock()
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18

        // --- Left: UrsaOS brand mark + Hyprland workspaces ---
        RowLayout {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14

            // Brand mark
            Rectangle {
                height: 26
                width: brandRow.implicitWidth + 18
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "about"
                       ? Theme.accentSoft
                       : (brandMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "about" ? Theme.accent : Theme.border
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                RowLayout {
                    id: brandRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 4
                        color: Theme.gold
                    }

                    Text {
                        text: "UrsaOS"
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: Theme.fontSm
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                    }
                }

                MouseArea {
                    id: brandMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("about")
                }
            }

            // Workspaces pill strip (explicit Layout.preferredWidth prevents overlap)
            RowLayout {
                spacing: 7

                Repeater {
                    model: 5

                    Rectangle {
                        readonly property int wsId: index + 1
                        readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) || null
                        readonly property bool isActive: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === wsId
                        readonly property bool hasWindows: ws !== null && ws.toplevels.values.length > 0

                        Layout.preferredHeight: 24
                        Layout.preferredWidth: isActive ? 34 : 24
                        implicitHeight: 24
                        implicitWidth: isActive ? 34 : 24
                        radius: Theme.radiusPill
                        color: isActive ? Theme.accent : (wsMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: isActive ? Theme.accent : (hasWindows ? Theme.gold : Theme.borderSubtle)
                        border.width: 1

                        Behavior on Layout.preferredWidth { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        Text {
                            anchors.centerIn: parent
                            text: String(parent.wsId)
                            color: parent.isActive ? Theme.accentText : (parent.hasWindows ? Theme.text : Theme.textMuted)
                            font.family: Theme.fontSans
                            font.pixelSize: Theme.fontXs
                            font.weight: parent.isActive ? Font.Bold : Font.Medium
                        }

                        MouseArea {
                            id: wsMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + parent.wsId + " })")
                        }
                    }
                }
            }
        }

        // --- Center: crisp readable clock + weather pills ---
        RowLayout {
            anchors.centerIn: parent
            spacing: 10

            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: clockLabel.implicitWidth + 26
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "clock"
                       ? Theme.accentSoft
                       : (clockMa.containsMouse ? Theme.surfaceHover : "transparent")
                border.color: barWindow.shellRoot.activePopup === "clock" ? Theme.accent : "transparent"
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Text {
                    id: clockLabel
                    anchors.centerIn: parent
                    text: barWindow.clockText
                    color: Theme.text
                    font.family: Theme.fontSans
                    font.pixelSize: Theme.fontClock
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: clockMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("clock")
                }
            }

            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: weatherRow.implicitWidth + 20
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "weather"
                       ? Theme.accentSoft
                       : (weatherMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "weather" ? Theme.accent : Theme.borderSubtle
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                RowLayout {
                    id: weatherRow
                    anchors.centerIn: parent
                    spacing: 5

                    Icon {
                        name: barWindow.shellRoot.weatherReady ? barWindow.shellRoot.weatherIcon : "map-pin"
                        size: 15
                        color: !barWindow.shellRoot.weatherReady
                               ? Theme.textMuted
                               : (barWindow.shellRoot.weatherIcon === "sun" ? Theme.gold : Theme.accent)
                    }

                    Text {
                        text: barWindow.shellRoot.weatherReady
                              ? (barWindow.shellRoot.weatherTemp + "°")
                              : "Ort"
                        color: barWindow.shellRoot.weatherReady ? Theme.text : Theme.textMuted
                        font.family: barWindow.shellRoot.weatherReady ? Theme.fontMono : Theme.fontSans
                        font.pixelSize: Theme.fontXs
                        font.weight: Font.Medium
                    }

                    Text {
                        visible: barWindow.shellRoot.weatherReady && barWindow.shellRoot.weatherBarHint.length > 0
                        text: barWindow.shellRoot.weatherBarHint
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: Theme.fontXs
                        font.weight: Font.Normal
                    }
                }

                MouseArea {
                    id: weatherMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("weather")
                }
            }
        }

        // --- Right: System Tray + Agents, Clipboard & Systemmonitor quick-icons + unified status pill ---
        RowLayout {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            // Native Freedesktop StatusNotifierItem tray (BearWave, Nextcloud, KeePassXC, ...)
            RowLayout {
                visible: SystemTray.items.values.length > 0
                spacing: 6

                Repeater {
                    model: SystemTray.items

                    Rectangle {
                        id: trayItem
                        required property var modelData
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 26
                        radius: Theme.radiusPill
                        color: trayMa.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        Image {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            source: trayItem.modelData.icon
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                        }

                        MouseArea {
                            id: trayMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton && trayItem.modelData.hasMenu) {
                                    trayItem.modelData.display(trayItem, 0, trayItem.height + 6);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    trayItem.modelData.secondaryActivate();
                                } else if (trayItem.modelData.onlyMenu && trayItem.modelData.hasMenu) {
                                    trayItem.modelData.display(trayItem, 0, trayItem.height + 6);
                                } else {
                                    trayItem.modelData.activate();
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 30
                radius: Theme.radiusPill
                color: (barWindow.shellRoot.activePopup === "agentsPopup" || barWindow.shellRoot.activePopup === "agents")
                       ? Theme.accentSoft
                       : (agMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: (barWindow.shellRoot.activePopup === "agentsPopup" || barWindow.shellRoot.activePopup === "agents") ? Theme.accent : Theme.border
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Icon {
                    anchors.centerIn: parent
                    name: "bot"
                    size: 15
                    color: (barWindow.shellRoot.activePopup === "agentsPopup" || barWindow.shellRoot.activePopup === "agents") ? Theme.accent : Theme.textMuted
                }

                MouseArea {
                    id: agMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("agentsPopup")
                }
            }

            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 30
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "clipboard"
                       ? Theme.accentSoft
                       : (clipMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "clipboard" ? Theme.accent : Theme.border
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Icon {
                    anchors.centerIn: parent
                    name: "clipboard"
                    size: 15
                    color: barWindow.shellRoot.activePopup === "clipboard" ? Theme.accent : Theme.textMuted
                }

                MouseArea {
                    id: clipMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("clipboard")
                }
            }

            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 30
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "monitor"
                       ? Theme.accentSoft
                       : (monMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "monitor" ? Theme.accent : Theme.border
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Icon {
                    anchors.centerIn: parent
                    name: "gauge"
                    size: 15
                    color: barWindow.shellRoot.activePopup === "monitor" ? Theme.accent : Theme.textMuted
                }

                MouseArea {
                    id: monMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("monitor")
                }
            }

            // Live screen-recording indicator pill (click to stop)
            Rectangle {
                id: recPill
                visible: barWindow.shellRoot.recordingActive
                Layout.preferredHeight: 28
                Layout.preferredWidth: recRow.implicitWidth + 18
                radius: Theme.radiusPill
                color: recMa.containsMouse ? Theme.danger : Theme.dangerSoft
                border.color: Theme.danger
                border.width: 1

                readonly property string elapsedText: {
                    var s = barWindow.shellRoot.recordingElapsed;
                    var m = Math.floor(s / 60);
                    var r = s % 60;
                    return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
                }

                RowLayout {
                    id: recRow
                    anchors.centerIn: parent
                    spacing: 6
                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: 4
                        color: recMa.containsMouse ? "#ffffff" : Theme.danger
                        SequentialAnimation on opacity {
                            running: recPill.visible
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 650 }
                            NumberAnimation { to: 1.0; duration: 650 }
                        }
                    }
                    Text {
                        text: "REC " + recPill.elapsedText
                        color: recMa.containsMouse ? "#ffffff" : Theme.danger
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: recMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.stopRecording()
                }
            }

            Rectangle {
                visible: barWindow.shellRoot.mullvadAvailable
                Layout.preferredHeight: 28
                Layout.preferredWidth: 32
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "mullvad"
                       ? Theme.accentSoft
                       : (mvMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "mullvad"
                              ? Theme.accent
                              : (barWindow.shellRoot.mullvadConnected ? Theme.accent : Theme.border)
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Icon {
                    anchors.centerIn: parent
                    name: "shield"
                    size: 15
                    color: barWindow.shellRoot.mullvadConnected
                           ? Theme.accent
                           : (barWindow.shellRoot.activePopup === "mullvad" ? Theme.accent : Theme.textMuted)
                }

                MouseArea {
                    id: mvMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("mullvad")
                }
            }

            // Subtle updates indicator pill (only visible when updatesCount > 0)
            Rectangle {
                visible: barWindow.shellRoot.updatesCount > 0
                Layout.preferredHeight: 28
                Layout.preferredWidth: updBarMa.containsMouse ? (updBarRow.implicitWidth + 16) : 32
                radius: Theme.radiusPill
                color: updBarMa.containsMouse ? Theme.goldSoft : Theme.surface
                border.color: Theme.gold
                border.width: 1
                clip: true
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                Behavior on Layout.preferredWidth { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                RowLayout {
                    id: updBarRow
                    anchors.centerIn: parent
                    spacing: 5
                    Icon {
                        name: "refresh"
                        size: 15
                        color: Theme.gold
                    }
                    Text {
                        visible: updBarMa.containsMouse
                        text: String(barWindow.shellRoot.updatesCount)
                        color: Theme.gold
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        font.weight: Font.Bold
                    }
                }

                MouseArea {
                    id: updBarMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        barWindow.shellRoot.packagesSource = "updates";
                        barWindow.shellRoot.togglePopup("packages");
                    }
                }
            }

            // Optional package pill -> OpnsensePopup (ursaos-opnsense)
            Rectangle {
                visible: barWindow.shellRoot.opnsenseInstalled
                Layout.preferredHeight: 28
                Layout.preferredWidth: 32
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "opnsense"
                       ? Theme.accentSoft
                       : (opnMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "opnsense"
                              ? Theme.accent
                              : (barWindow.shellRoot.opnsenseState === "ok" ? Theme.accent : (barWindow.shellRoot.opnsenseState === "warning" ? Theme.gold : Theme.border))
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Icon {
                    anchors.centerIn: parent
                    name: "firewall"
                    size: 15
                    color: barWindow.shellRoot.opnsenseState === "ok"
                           ? Theme.accent
                           : (barWindow.shellRoot.opnsenseState === "warning"
                              ? Theme.gold
                              : (barWindow.shellRoot.activePopup === "opnsense" ? Theme.accent : Theme.textMuted))
                }

                MouseArea {
                    id: opnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("opnsense")
                }
            }

            // Dedicated Network quick pill -> NetworkPopup
            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 32
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "networkPopup"
                       ? Theme.accentSoft
                       : (netMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "networkPopup" ? Theme.accent : Theme.border
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Icon {
                    anchors.centerIn: parent
                    name: barWindow.shellRoot.wifiConnected
                          ? "wifi"
                          : (barWindow.shellRoot.ethConnected ? "ethernet" : "wifi-off")
                    size: 15
                    color: (barWindow.shellRoot.wifiConnected || barWindow.shellRoot.ethConnected)
                           ? Theme.accent
                           : Theme.textMuted
                }

                MouseArea {
                    id: netMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.shellRoot.togglePopup("networkPopup")
                }
            }

            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: statusRow.implicitWidth + 24
                radius: Theme.radiusPill
                color: barWindow.shellRoot.activePopup === "control"
                       ? Theme.accentSoft
                       : (statusMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.color: barWindow.shellRoot.activePopup === "control" ? Theme.accent : Theme.border
                border.width: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                RowLayout {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 11

                Icon {
                    visible: barWindow.shellRoot.dndEnabled
                    name: "bell-off"
                    size: 15
                    color: Theme.gold
                }

                RowLayout {
                    spacing: 4
                    Icon {
                        name: barWindow.shellRoot.volumeMuted || barWindow.shellRoot.volumePercent === 0
                              ? "volume-off"
                              : (barWindow.shellRoot.volumePercent < 40 ? "volume-low" : "volume")
                        size: 15
                        color: barWindow.shellRoot.volumeMuted ? Theme.textMuted : Theme.text
                    }
                    Text {
                        text: barWindow.shellRoot.volumeMuted ? "Aus" : (barWindow.shellRoot.volumePercent + "%")
                        color: barWindow.shellRoot.volumeMuted ? Theme.textMuted : Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontXs
                    }
                }

                RowLayout {
                    visible: barWindow.shellRoot.batteryPercent >= 0
                    spacing: 4
                    Icon {
                        name: barWindow.shellRoot.batteryCharging ? "battery-charging" : "battery"
                        size: 15
                        color: barWindow.shellRoot.batteryCharging ? Theme.gold : Theme.text
                    }
                    Text {
                        text: barWindow.shellRoot.batteryPercent + "%"
                        color: barWindow.shellRoot.batteryCharging ? Theme.gold : Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontXs
                        font.weight: Font.Medium
                    }
                }
            }

            MouseArea {
                id: statusMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: barWindow.shellRoot.togglePopup("control")
            }
            }
        }
    }
}
