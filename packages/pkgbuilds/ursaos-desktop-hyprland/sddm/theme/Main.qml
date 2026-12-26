// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga SDDM Greeter Theme — pure Qt 6, zero KDE dependencies.
import QtQuick
import QtQuick.Layouts
import SddmComponents 2.0

Rectangle {
    id: root
    width: 1440
    height: 900
    color: "#101514"

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property string errorText: ""

    TextConstants { id: textConstants }

    // Taiga wallpaper
    Image {
        anchors.fill: parent
        source: "file:///usr/share/ursaos/shell/wallpaper/taiga.png"
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }

    // Subtle dark veil for crisp legibility
    Rectangle {
        anchors.fill: parent
        color: "#4d101514"
    }

    // Live clock top-center
    Text {
        id: clockText
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 28
        color: "#e8ece9"
        font.family: "Inter"
        font.pixelSize: 13
        font.weight: Font.Medium
        text: Qt.formatDateTime(new Date(), "HH:mm  ·  ddd d. MMM")

        Timer {
            interval: 15000
            running: true
            repeat: true
            onTriggered: clockText.text = Qt.formatDateTime(new Date(), "HH:mm  ·  ddd d. MMM")
        }
    }

    // Centered Taiga Login Card (strict linear style)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 344
        height: cardCol.implicitHeight + 48
        radius: 18
        color: "#eb121816"
        border.color: "#2b3934"
        border.width: 1

        ColumnLayout {
            id: cardCol
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            // Brand header
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    radius: 12
                    color: "#18201e"
                    border.color: "#2b3934"
                    border.width: 1
                    clip: true

                    Image {
                        anchors.fill: parent
                        anchors.margins: 4
                        source: "file:///usr/share/ursaos/branding/ursaos-logo.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                }

                ColumnLayout {
                    spacing: 1
                    Text {
                        text: "UrsaOS"
                        color: "#e8ece9"
                        font.family: "Inter"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "Taiga"
                        color: "#5db89e"
                        font.family: "Fira Code"
                        font.pixelSize: 11
                    }
                }
            }

            // User picker row
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 10
                color: "#18201e"
                border.color: "#2b3934"
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: userModel.count > 0 ? userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1) : "Benutzer"
                        color: "#e8ece9"
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: userModel.count > 1
                        text: "↻"
                        color: "#8fa09a"
                        font.pixelSize: 13
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (userModel.count > 1) {
                            root.userIndex = (root.userIndex + 1) % userModel.count;
                        }
                    }
                }
            }

            // Password field
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                radius: 10
                color: "#101514"
                border.color: pwInput.activeFocus ? "#5db89e" : "#2b3934"
                border.width: 1

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    text: "Passwort …"
                    color: "#5f706a"
                    font.family: "Inter"
                    font.pixelSize: 12
                    visible: pwInput.text.length === 0
                }

                TextInput {
                    id: pwInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: "#e8ece9"
                    font.family: "Inter"
                    font.pixelSize: 13
                    focus: true
                    clip: true
                    onAccepted: doLogin()
                }
            }

            // Error label
            Text {
                visible: root.errorText.length > 0
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.errorText
                color: "#cf6a62"
                font.family: "Inter"
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            // Login button
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 10
                color: loginMa.containsMouse ? "#6ec6ac" : "#5db89e"

                Text {
                    anchors.centerIn: parent
                    text: "Anmelden"
                    color: "#0b1915"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    id: loginMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: doLogin()
                }
            }

            // Session cycler (tiny, calm)
            Text {
                Layout.alignment: Qt.AlignHCenter
                color: "#8fa09a"
                font.family: "Fira Code"
                font.pixelSize: 10
                text: sessionModel.count > 0 ? sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4) : "UrsaOS Hyprland (Taiga)"

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (sessionModel.count > 1) {
                            root.sessionIndex = (root.sessionIndex + 1) % sessionModel.count;
                        }
                    }
                }
            }
        }
    }

    // Bottom-right power controls
    RowLayout {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        spacing: 8

        Rectangle {
            width: 84; height: 28; radius: 8
            color: rbtMa.containsMouse ? "#222d2a" : "#cc18201e"
            border.color: "#2b3934"; border.width: 1
            Text { anchors.centerIn: parent; text: "Neustart"; color: "#8fa09a"; font.family: "Inter"; font.pixelSize: 11 }
            MouseArea { id: rbtMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sddm.reboot() }
        }

        Rectangle {
            width: 96; height: 28; radius: 8
            color: pwrMa.containsMouse ? "#33cf6a62" : "#cc18201e"
            border.color: pwrMa.containsMouse ? "#cf6a62" : "#2b3934"; border.width: 1
            Text { anchors.centerIn: parent; text: "Ausschalten"; color: pwrMa.containsMouse ? "#cf6a62" : "#8fa09a"; font.family: "Inter"; font.pixelSize: 11 }
            MouseArea { id: pwrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sddm.powerOff() }
        }
    }

    function doLogin() {
        root.errorText = "";
        var u = userModel.count > 0 ? userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1) : "";
        sddm.login(u, pwInput.text, root.sessionIndex);
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.errorText = "Anmeldung fehlgeschlagen. Passwort prüfen.";
            pwInput.text = "";
            pwInput.forceActiveFocus();
        }
    }

    Component.onCompleted: pwInput.forceActiveFocus()
}
