// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Top Bar — clean, razor-sharp, zero borders/clutter.
import QtQuick
import QtQuick.Layouts
import Quickshell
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

    // Subtle bottom divider in pine edge
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.borderSubtle
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12

        // --- Left: UrsaOS brand mark + Hyprland workspaces ---
        RowLayout {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            // Brand mark
            Rectangle {
                height: 22
                width: brandRow.implicitWidth + 14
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
                spacing: 6

                Repeater {
                    model: 5

                    Rectangle {
                        readonly property int wsId: index + 1
                        readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) || null
                        readonly property bool isActive: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === wsId
                        readonly property bool hasWindows: ws !== null && ws.toplevels.values.length > 0

                        Layout.preferredHeight: 20
                        Layout.preferredWidth: isActive ? 30 : 22
                        implicitHeight: 20
                        implicitWidth: isActive ? 30 : 22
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
                            onClicked: Hyprland.dispatch("workspace " + parent.wsId)
                        }
                    }
                }
            }
        }

        // --- Center: crisp readable clock + weather pills ---
        RowLayout {
            anchors.centerIn: parent
            spacing: 6

            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: clockLabel.implicitWidth + 22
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
                Layout.preferredHeight: 24
                Layout.preferredWidth: weatherRow.implicitWidth + 16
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
                        size: 13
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

        // --- Right: Clipboard & Systemmonitor quick-icons + unified status pill ---
        RowLayout {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: 28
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
                    size: 13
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
                Layout.preferredHeight: 24
                Layout.preferredWidth: 28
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
                    size: 13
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

            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: statusRow.implicitWidth + 20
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
                    spacing: 9

                Icon {
                    visible: barWindow.shellRoot.dndEnabled
                    name: "bell-off"
                    size: 13
                    color: Theme.gold
                }

                Icon {
                    name: barWindow.shellRoot.wifiConnected
                          ? "wifi"
                          : (barWindow.shellRoot.ethConnected ? "ethernet" : "wifi-off")
                    size: 13
                    color: (barWindow.shellRoot.wifiConnected || barWindow.shellRoot.ethConnected)
                           ? Theme.accent
                           : Theme.textDim
                }

                RowLayout {
                    spacing: 4
                    Icon {
                        name: barWindow.shellRoot.volumeMuted || barWindow.shellRoot.volumePercent === 0
                              ? "volume-off"
                              : (barWindow.shellRoot.volumePercent < 40 ? "volume-low" : "volume")
                        size: 13
                        color: barWindow.shellRoot.volumeMuted ? Theme.textDim : Theme.text
                    }
                    Text {
                        text: barWindow.shellRoot.volumeMuted ? "Aus" : (barWindow.shellRoot.volumePercent + "%")
                        color: barWindow.shellRoot.volumeMuted ? Theme.textDim : Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontXs
                    }
                }

                RowLayout {
                    visible: barWindow.shellRoot.batteryPercent >= 0
                    spacing: 4
                    Icon {
                        name: barWindow.shellRoot.batteryCharging ? "battery-charging" : "battery"
                        size: 14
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
