// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Power Menu — calm keyboard-first floating power overlay.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: powerMenu
    required property var shellRoot

    visible: shellRoot.activePopup === "power"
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
    property int selectedIndex: 0

    readonly property var actions: [
        { key: "L", icon: "lock",   label: "Sperren",     danger: false, kind: "lock" },
        { key: "E", icon: "logout", label: "Abmelden",    danger: false, kind: "cmd", cmd: "hyprctl dispatch 'hl.dsp.exit()'" },
        { key: "R", icon: "reboot", label: "Neustart",    danger: false, kind: "cmd", cmd: "systemctl reboot || systemctl reboot -i" },
        { key: "S", icon: "power",  label: "Ausschalten", danger: true,  kind: "cmd", cmd: "systemctl poweroff || systemctl poweroff -i" }
    ]

    function triggerAction(idx) {
        if (idx < 0 || idx >= actions.length) return;
        var a = actions[idx];
        shellRoot.activePopup = "";
        if (a.kind === "lock") {
            shellRoot.locked = true;
        } else if (a.cmd) {
            shellRoot.runCmd(a.cmd);
        }
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            selectedIndex = 0;
            openAnim.restart();
            keyCatcher.forceActiveFocus();
        }
    }

    NumberAnimation {
        id: openAnim
        target: powerMenu
        property: "reveal"
        from: 0
        to: 1
        duration: 140
        easing.type: Easing.OutCubic
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                powerMenu.shellRoot.activePopup = "";
                event.accepted = true;
            } else if (event.key === Qt.Key_Right) {
                powerMenu.selectedIndex = (powerMenu.selectedIndex + 1) % powerMenu.actions.length;
                event.accepted = true;
            } else if (event.key === Qt.Key_Left) {
                powerMenu.selectedIndex = (powerMenu.selectedIndex - 1 + powerMenu.actions.length) % powerMenu.actions.length;
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                powerMenu.triggerAction(powerMenu.selectedIndex);
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                powerMenu.triggerAction(0);
                event.accepted = true;
            } else if (event.key === Qt.Key_E) {
                powerMenu.triggerAction(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                powerMenu.triggerAction(2);
                event.accepted = true;
            } else if (event.key === Qt.Key_S) {
                powerMenu.triggerAction(3);
                event.accepted = true;
            }
        }
    }

    // Dim backdrop — click outside to dismiss
    Rectangle {
        anchors.fill: parent
        color: "#80070a09"
        opacity: powerMenu.reveal

        MouseArea {
            anchors.fill: parent
            onClicked: powerMenu.shellRoot.activePopup = ""
        }
    }

    // Centered Taiga power card
    Item {
        anchors.centerIn: parent
        width: card.width
        height: card.height
        opacity: powerMenu.reveal
        scale: 0.96 + 0.04 * powerMenu.reveal

        Rectangle {
            id: card
            width: cardCol.implicitWidth + 32
            height: cardCol.implicitHeight + 30
            radius: Theme.radiusLg
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: cardCol
                anchors.centerIn: parent
                spacing: 16

                // Title row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle { width: 8; height: 8; radius: 4; color: Theme.gold }
                    Text {
                        text: "Energie"
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "Esc"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                    }
                }

                // 4 balanced action tiles
                RowLayout {
                    spacing: 10

                    Repeater {
                        model: powerMenu.actions

                        Rectangle {
                            required property var modelData
                            required property int index

                            readonly property bool active: index === powerMenu.selectedIndex || tileMa.containsMouse

                            width: 112
                            height: 104
                            radius: 14
                            color: active
                                   ? (modelData.danger ? "#2e1d1c" : "#22322d")
                                   : Theme.surface
                            border.color: active
                                          ? (modelData.danger ? Theme.danger : Theme.accent)
                                          : Theme.borderSubtle
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 10

                                Icon {
                                    Layout.alignment: Qt.AlignHCenter
                                    name: parent.parent.modelData.icon
                                    size: 24
                                    strokeWidth: 1.75
                                    color: parent.parent.active
                                           ? (parent.parent.modelData.danger ? Theme.danger : Theme.accent)
                                           : Theme.textMuted
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: parent.parent.modelData.label
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: parent.parent.active ? Font.DemiBold : Font.Normal
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 20
                                    height: 16
                                    radius: 4
                                    color: "#1c2522"
                                    border.color: "#293631"
                                    border.width: 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: parent.parent.parent.modelData.key
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    }
                                }
                            }

                            MouseArea {
                                id: tileMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: powerMenu.selectedIndex = index
                                onClicked: powerMenu.triggerAction(index)
                            }
                        }
                    }
                }
            }
        }
    }
}
