// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Screenshot — Omarchy-inspired capture & preview overlay.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "screenshot"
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
    property string targetAction: "both" // "copy" | "save" | "both"
    property string lastFile: ""
    property string statusNote: ""
    property bool capturing: false

    function startCapture(mode) {
        win.capturing = true;
        win.statusNote = "";
        // Hide overlay before capturing so it never appears in the shot!
        win.shellRoot.activePopup = "";
        win.pendingMode = mode;
        captureDelay.restart();
    }

    property string pendingMode: "region"

    Timer {
        id: captureDelay
        interval: 260
        repeat: false
        onTriggered: {
            captureProc.running = false;
            captureProc.command = ["/usr/bin/ursaos-screenshot", win.pendingMode, win.targetAction];
            captureProc.running = true;
        }
    }

    Process {
        id: captureProc
        command: ["/usr/bin/ursaos-screenshot", win.pendingMode, win.targetAction]
        stderr: SplitParser {
            onRead: function(line) {
                console.warn("ursaos-screenshot stderr:", line);
            }
        }
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    win.capturing = false;
                    if (d && d.ok) {
                        win.lastFile = d.path || "";
                        win.statusNote = d.note || "";
                        win.shellRoot.activePopup = "screenshot";
                    }
                } catch (e) {
                    win.capturing = false;
                }
            }
        }
        onExited: win.capturing = false
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
        }
    }

    NumberAnimation {
        id: openAnim
        target: win
        property: "reveal"
        from: 0
        to: 1
        duration: 140
        easing.type: Easing.OutCubic
    }

    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: win.reveal
        MouseArea { anchors.fill: parent; onClicked: win.shellRoot.activePopup = "" }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(540, parent.width - 48)
        height: col.implicitHeight
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            width: parent.width
            spacing: 0

            // Header
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 50

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 14
                    spacing: 8

                    Icon { name: "camera"; size: 15; color: Theme.accent }
                    Text { text: "Screenshot"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 15 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }

                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                        Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                        MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: 16
                spacing: 12

                // 3 Capture mode tiles
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { mode: "region", label: "Bereich", sub: "Auswahl ziehen", icon: "grid" },
                            { mode: "window", label: "Fenster", sub: "Fenster wählen", icon: "monitor" },
                            { mode: "screen", label: "Bildschirm", sub: "Vollbild", icon: "camera" }
                        ]

                        Rectangle {
                            id: mTile
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 78
                            radius: Theme.radiusMd
                            color: mMa.containsMouse ? Theme.surfaceActive : Theme.surface
                            border.color: mMa.containsMouse ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Icon { Layout.alignment: Qt.AlignHCenter; name: mTile.modelData.icon; size: 18; color: Theme.accent }
                                Text { Layout.alignment: Qt.AlignHCenter; text: mTile.modelData.label; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                Text { Layout.alignment: Qt.AlignHCenter; text: mTile.modelData.sub; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) }
                            }

                            MouseArea {
                                id: mMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.startCapture(mTile.modelData.mode)
                            }
                        }
                    }
                }

                // Target action chips
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text { text: "Danach:"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                    Repeater {
                        model: [
                            { id: "both", label: "Kopieren & speichern" },
                            { id: "copy", label: "Nur kopieren" },
                            { id: "save", label: "Nur speichern" }
                        ]
                        Rectangle {
                            id: aChip
                            required property var modelData
                            readonly property bool active: win.targetAction === modelData.id
                            Layout.preferredHeight: 26
                            width: aLbl.implicitWidth + 16
                            radius: Theme.radiusSm
                            color: active ? Theme.accentSoft : Theme.surface
                            border.color: active ? Theme.accent : Theme.borderSubtle
                            border.width: 1
                            Text { id: aLbl; anchors.centerIn: parent; text: aChip.modelData.label; color: aChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.targetAction = aChip.modelData.id }
                        }
                    }
                }

                // Last screenshot preview (rounded via MultiEffect)
                ColumnLayout {
                    visible: win.lastFile.length > 0
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 168

                        Item {
                            id: prevMask
                            anchors.fill: parent
                            layer.enabled: true
                            visible: false
                            Rectangle { anchors.fill: parent; radius: Theme.radiusMd; color: "black" }
                        }

                        Image {
                            id: prevImg
                            anchors.fill: parent
                            source: win.lastFile.length > 0 ? ("file://" + win.lastFile) : ""
                            fillMode: Image.PreserveAspectCrop
                            cache: false
                            visible: false
                        }

                        MultiEffect {
                            source: prevImg
                            anchors.fill: parent
                            maskEnabled: true
                            maskSource: prevMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radiusMd
                            color: "transparent"
                            border.color: Theme.border
                            border.width: 1
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { text: win.statusNote; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); elide: Text.ElideMiddle; Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 26; Layout.preferredWidth: 78; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                            Text { anchors.centerIn: parent; text: "Kopieren"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < '" + win.lastFile + "'"]) }
                        }
                        Rectangle {
                            Layout.preferredHeight: 26; Layout.preferredWidth: 96; radius: Theme.radiusSm; color: Theme.surface; border.color: Theme.border; border.width: 1
                            Text { anchors.centerIn: parent; text: "Ordner öffnen"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.shellRoot.activePopup = "";
                                    Quickshell.execDetached(["sh", "-c", "ursaos-files \"$HOME/Bilder/Screenshots\""]);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    Text { text: "~/Bilder/Screenshots"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true }
                    Text { text: "Druck · Super+Shift+S"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                }
            }
        }
    }
}
