// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga OSD — calm bottom-center volume & brightness pill.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: osd
    required property var shellRoot

    visible: osd.opacityLevel > 0.01
    anchors {
        bottom: true
    }
    margins {
        bottom: 42
    }
    implicitWidth: 268
    implicitHeight: 58
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: -1

    property real opacityLevel: 0

    readonly property bool active: shellRoot.osdVisible
    onActiveChanged: {
        fadeAnim.stop();
        fadeAnim.from = opacityLevel;
        fadeAnim.to = active ? 1 : 0;
        fadeAnim.duration = active ? 130 : 220;
        fadeAnim.start();
    }

    NumberAnimation {
        id: fadeAnim
        target: osd
        property: "opacityLevel"
        easing.type: Easing.OutCubic
    }

    Item {
        anchors.fill: parent
        opacity: osd.opacityLevel

        Rectangle {
            id: pill
            anchors.centerIn: parent
            width: 256
            height: 46
            radius: 14
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                // Vector icon
                Icon {
                    name: shellRoot.osdKind === "mode"
                          ? "grid"
                          : (shellRoot.osdKind === "brightness"
                             ? "sun"
                             : (shellRoot.osdKind === "kbd"
                                ? "keyboard"
                                : (shellRoot.osdMuted ? "volume-off" : (shellRoot.osdValue < 40 ? "volume-low" : "volume"))))
                    size: 16
                    color: (shellRoot.osdKind === "brightness" || shellRoot.osdKind === "kbd")
                           ? Theme.gold
                           : (shellRoot.osdMuted ? Theme.danger : Theme.accent)
                }

                // Mode label (only for window mode cycle)
                Text {
                    visible: shellRoot.osdKind === "mode"
                    Layout.fillWidth: true
                    text: shellRoot.osdLabel
                    color: Theme.text
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(10, 12 + Theme.fontOffset)
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                // Slim rounded progress track
                Rectangle {
                    visible: shellRoot.osdKind !== "mode"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: Theme.borderSubtle

                    Rectangle {
                        height: parent.height
                        width: Math.max(shellRoot.osdValue > 0 ? 6 : 0, parent.width * Math.min(1, Math.max(0, shellRoot.osdValue / 100.0)))
                        radius: 3
                        color: (shellRoot.osdKind === "brightness" || shellRoot.osdKind === "kbd")
                               ? Theme.gold
                               : (shellRoot.osdMuted ? Theme.danger : Theme.accent)
                        Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }
                }

                // Crisp percentage readout
                Text {
                    visible: shellRoot.osdKind !== "mode"
                    text: shellRoot.osdMuted ? "AUS" : (shellRoot.osdValue + "%")
                    color: shellRoot.osdMuted ? Theme.danger : Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    font.weight: Font.Medium
                    Layout.preferredWidth: 34
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }
}
