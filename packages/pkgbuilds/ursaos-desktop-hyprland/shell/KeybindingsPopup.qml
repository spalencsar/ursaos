// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Keybindings cheat-sheet overlay (Super + /).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "keybindings"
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
    property string query: ""

    readonly property var allBindings: [
        { cat: "System",  keys: "Super + Space",         desc: "App-Launcher öffnen" },
        { cat: "System",  keys: "Super + /",             desc: "Diese Tastenkürzel-Übersicht" },
        { cat: "System",  keys: "Super + ,",             desc: "Einstellungen öffnen" },
        { cat: "System",  keys: "Super + L",             desc: "Bildschirm sperren" },
        { cat: "System",  keys: "Super + X",             desc: "Energie-Menü (Abmelden / Neustart / Aus)" },
        { cat: "System",  keys: "Strg + Shift + Esc",    desc: "Systemmonitor öffnen" },
        { cat: "System",  keys: "Super + Shift + V",     desc: "Zwischenablage-Verlauf" },
        { cat: "System",  keys: "Super + Shift + E",     desc: "Hyprland beenden" },
        { cat: "Apps",    keys: "Super + Enter",         desc: "Terminal (Kitty) öffnen" },
        { cat: "Apps",    keys: "Super + E",             desc: "Dateimanager (UrsaOS Files)" },
        { cat: "Capture", keys: "Druck / Super+Shift+S", desc: "Capture (Screenshot, OCR, QR, Aufnahme)" },
        { cat: "Fenster", keys: "Super + W",             desc: "Aktives Fenster schließen" },
        { cat: "Fenster", keys: "Super + M",             desc: "Fenstermodus wechseln (Tiling / Scrolling / Floating)" },
        { cat: "Fenster", keys: "Super + V",             desc: "Fenster schwebend (Floating) umschalten" },
        { cat: "Fenster", keys: "Super + F",             desc: "Vollbild umschalten" },
        { cat: "Fenster", keys: "Super + P",             desc: "Pseudo-Tiling umschalten" },
        { cat: "Fenster", keys: "Super + J",             desc: "Split-Richtung wechseln" },
        { cat: "Fenster", keys: "Super + Tab",           desc: "Nächstes Fenster (Switcher)" },
        { cat: "Fenster", keys: "Super + Shift + Tab",   desc: "Vorheriges Fenster (Switcher)" },
        { cat: "Fenster", keys: "Super + Pfeiltasten",   desc: "Fokus bewegen" },
        { cat: "Fenster", keys: "Super + Linke Maus",    desc: "Fenster verschieben" },
        { cat: "Fenster", keys: "Super + Rechte Maus",   desc: "Fenstergröße ändern" },
        { cat: "Spaces",  keys: "Super + 1–5",           desc: "Arbeitsbereich wechseln" },
        { cat: "Spaces",  keys: "Super + Shift + 1–5",   desc: "Fenster auf Arbeitsbereich verschieben" },
        { cat: "Spaces",  keys: "Super + Mausrad",       desc: "Durch Arbeitsbereiche scrollen" }
    ]

    readonly property var filteredBindings: {
        var q = popup.query.trim().toLowerCase();
        var src = popup.allBindings;
        if (!q) return src;
        var out = [];
        for (var i = 0; i < src.length; i++) {
            var b = src[i];
            if ((b.keys + " " + b.desc + " " + b.cat).toLowerCase().indexOf(q) !== -1) {
                out.push(b);
            }
        }
        return out;
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            popup.query = "";
            kbSearch.text = "";
            openAnim.restart();
            Qt.callLater(function() { kbSearch.forceActiveFocus(); });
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

    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(640, popup.width - 48)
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

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 14
                    spacing: 10
                    Icon { name: "search"; size: 14; color: Theme.accent }
                    Text {
                        text: "Tastenkürzel"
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

            // Search box
            Rectangle {
                Layout.fillWidth: true
                Layout.margins: 14
                Layout.bottomMargin: 8
                Layout.preferredHeight: 36
                radius: Theme.radiusMd
                color: Theme.surface
                border.color: kbSearch.activeFocus ? Theme.accent : Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8
                    Icon { name: "search"; size: 13; color: Theme.textDim }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: kbSearch.text.length === 0
                            text: "Taste oder Aktion suchen …"
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                        }
                        TextInput {
                            id: kbSearch
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                            clip: true
                            onTextChanged: popup.query = text
                            Keys.onEscapePressed: popup.shellRoot.activePopup = ""
                        }
                    }
                }
            }

            Flickable {
                id: kbFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: kbCol.implicitHeight + 28

                ColumnLayout {
                    id: kbCol
                    x: 14
                    y: 4
                    width: kbFlick.width - 28
                    spacing: 5

                    Repeater {
                        model: popup.filteredBindings

                        Rectangle {
                            id: kbRow
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: Theme.radiusSm
                            color: Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 58
                                    Layout.preferredHeight: 20
                                    radius: 6
                                    color: Theme.bg
                                    border.color: Theme.borderSubtle
                                    border.width: 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: kbRow.modelData.cat
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: kbRow.modelData.desc
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    Layout.preferredHeight: 22
                                    Layout.preferredWidth: keyTxt.implicitWidth + 14
                                    radius: 6
                                    color: Theme.bg
                                    border.color: Theme.border
                                    border.width: 1
                                    Text {
                                        id: keyTxt
                                        anchors.centerIn: parent
                                        text: kbRow.modelData.keys
                                        color: Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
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
