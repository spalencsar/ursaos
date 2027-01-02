// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Polkit authentication dialog (replaces hyprpolkitagent).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import "."

PanelWindow {
    id: win
    required property var shellRoot

    readonly property var flow: agent.flow
    property bool showPassword: false
    property bool showDetails: false
    property bool submitting: false
    property real reveal: 0

    visible: agent.isActive && flow !== null
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    PolkitAgent {
        id: agent
        onAuthenticationRequestStarted: {
            win.showPassword = false;
            win.showDetails = false;
            win.submitting = false;
            pwInput.text = "";
            win.reveal = 0;
            openAnim.restart();
            Qt.callLater(function() { pwInput.forceActiveFocus(); });
        }
        onIsActiveChanged: {
            if (!isActive) {
                pwInput.text = "";
                win.submitting = false;
            }
        }
    }

    Connections {
        target: win.flow
        ignoreUnknownSignals: true
        function onIsResponseRequiredChanged() {
            if (win.flow && win.flow.isResponseRequired) {
                win.submitting = false;
                pwInput.text = "";
                Qt.callLater(function() { pwInput.forceActiveFocus(); });
            }
        }
        function onFailedChanged() {
            if (win.flow && win.flow.failed) {
                win.submitting = false;
                pwInput.text = "";
                Qt.callLater(function() { pwInput.forceActiveFocus(); });
            }
        }
    }

    function submit() {
        if (!win.flow || win.submitting || pwInput.text.length === 0) return;
        win.submitting = true;
        win.flow.submit(pwInput.text);
    }

    function cancel() {
        if (!win.flow) return;
        win.flow.cancelAuthenticationRequest();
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
        color: "#66000000"
        opacity: win.reveal
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(500, parent.width - 48)
        height: cardCol.implicitHeight + 36
        radius: 18
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        Keys.onEscapePressed: win.cancel()

        ColumnLayout {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 14

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    width: 36; height: 36; radius: 18
                    color: Theme.accentSoft
                    border.color: Theme.accent
                    border.width: 1
                    Icon { anchors.centerIn: parent; name: "lock"; size: 16; color: Theme.accent }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Authentifizierung erforderlich"
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(11, 14 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Text {
                        text: {
                            var idObj = win.flow && win.flow.selectedIdentity ? win.flow.selectedIdentity : null;
                            var uname = idObj && idObj.string ? idObj.string : (idObj && idObj.name ? idObj.name : "");
                            return uname ? ("UrsaOS · " + uname) : "UrsaOS · Administratorrechte";
                        }
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    width: 26; height: 26; radius: 13
                    color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                    Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.cancel()
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

            // Full wrapped Polkit message (never truncated!)
            Text {
                visible: win.flow && (win.flow.message || "").length > 0
                Layout.fillWidth: true
                text: win.flow ? (win.flow.message || "") : ""
                color: Theme.textMuted
                font.family: Theme.fontSans
                font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                wrapMode: Text.WordWrap
                lineHeight: 1.32
            }

            // Supplementary message / wrong password feedback
            Rectangle {
                visible: win.flow && (win.flow.supplementaryMessage || "").length > 0
                Layout.fillWidth: true
                implicitHeight: errLbl.implicitHeight + 14
                radius: 8
                color: (win.flow && win.flow.supplementaryIsError) ? "#2e5a2623" : Theme.surface
                border.color: (win.flow && win.flow.supplementaryIsError) ? Theme.danger : Theme.borderSubtle
                border.width: 1
                Text {
                    id: errLbl
                    anchors.fill: parent
                    anchors.margins: 7
                    text: win.flow ? (win.flow.supplementaryMessage || "") : ""
                    color: (win.flow && win.flow.supplementaryIsError) ? Theme.danger : Theme.textMuted
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                    wrapMode: Text.WordWrap
                }
            }

            // Password field
            ColumnLayout {
                visible: !win.flow || win.flow.isResponseRequired
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: {
                        var p = (win.flow && win.flow.inputPrompt) ? String(win.flow.inputPrompt).replace(/:+$/, "").trim() : "";
                        if (!p || p.toLowerCase() === "password") return "Passwort";
                        return p;
                    }
                    color: Theme.textDim
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    font.weight: Font.Medium
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: 10
                    color: Theme.surface
                    border.color: pwInput.activeFocus ? Theme.accent : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 6
                        spacing: 6

                        TextInput {
                            id: pwInput
                            Layout.fillWidth: true
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(10, 12 + Theme.fontOffset)
                            echoMode: (win.showPassword || (win.flow && win.flow.responseVisible)) ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "•"
                            clip: true
                            enabled: !win.submitting
                            Keys.onReturnPressed: win.submit()
                            Keys.onEnterPressed: win.submit()
                            Keys.onEscapePressed: win.cancel()
                        }

                        Rectangle {
                            width: 30; height: 26; radius: 7
                            color: eyeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: win.showPassword ? "abc" : "•••"
                                color: win.showPassword ? Theme.accent : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: eyeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.showPassword = !win.showPassword;
                                    pwInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // Collapsible details (actionId)
            ColumnLayout {
                visible: win.showDetails && win.flow && (win.flow.actionId || "").length > 0
                Layout.fillWidth: true
                spacing: 4
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: detLbl.implicitHeight + 12
                    radius: 8
                    color: Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1
                    Text {
                        id: detLbl
                        anchors.fill: parent
                        anchors.margins: 6
                        text: "Aktion: " + (win.flow ? (win.flow.actionId || "") : "")
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // Actions row
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 8

                Text {
                    text: win.showDetails ? "Details ausblenden" : "Details anzeigen"
                    color: detMa.containsMouse ? Theme.accent : Theme.textDim
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    MouseArea {
                        id: detMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.showDetails = !win.showDetails
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: 96
                    radius: 10
                    color: cancelMa.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.color: Theme.border
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "Abbrechen"
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                        font.weight: Font.Medium
                    }
                    MouseArea {
                        id: cancelMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.cancel()
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: 126
                    radius: 10
                    color: (win.submitting || pwInput.text.length === 0) ? Theme.surfaceActive : (okMa.containsMouse ? Qt.darker(Theme.accent, 1.08) : Theme.accent)
                    Text {
                        anchors.centerIn: parent
                        text: win.submitting ? "Prüfe …" : "Authentifizieren"
                        color: (win.submitting || pwInput.text.length === 0) ? Theme.textMuted : Theme.accentText
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: okMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        enabled: !win.submitting && pwInput.text.length > 0
                        onClicked: win.submit()
                    }
                }
            }
        }
    }
}
