// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga SDDM Greeter Theme — pure Qt 6, §3.14 2-column card (twin of LockScreen.qml).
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
    property string timeText: Qt.formatDateTime(new Date(), "HH:mm")
    property string dateText: Qt.formatDateTime(new Date(), "ddd · d. MMM")

    TextConstants { id: textConstants }

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: {
            var now = new Date();
            root.timeText = Qt.formatDateTime(now, "HH:mm");
            root.dateText = Qt.formatDateTime(now, "ddd · d. MMM");
        }
    }

    // Taiga wallpaper
    Image {
        anchors.fill: parent
        source: "file:///usr/share/ursaos/shell/wallpaper/taiga.png"
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }

    // Deep calm Taiga veil (matches LockScreen.qml)
    Rectangle {
        anchors.fill: parent
        color: "#b8101514"
    }

    // Centered Taiga §3.14 2-column login card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 540
        height: 256
        radius: 18
        color: "#eb121816"
        border.color: "#2b3934"
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left sidebar (radius 17, #101514)
            Rectangle {
                Layout.preferredWidth: 192
                Layout.fillHeight: true
                radius: 17
                color: "#101514"

                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: 17
                    color: "#101514"
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 0

                    RowLayout {
                        spacing: 10
                        Rectangle {
                            width: 34; height: 34; radius: 10
                            color: "#18201e"
                            border.color: "#2b3934"; border.width: 1
                            clip: true
                            Image {
                                anchors.fill: parent; anchors.margins: 4
                                source: "file:///usr/share/ursaos/branding/ursaos-logo.png"
                                fillMode: Image.PreserveAspectFit
                                smooth: true; mipmap: true
                            }
                        }
                        ColumnLayout {
                            spacing: 0
                            Text {
                                text: "UrsaOS"
                                color: "#e8ece9"
                                font.family: "Inter"
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "Taiga"
                                color: "#5db89e"
                                font.family: "Fira Code"
                                font.pixelSize: 10
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Text {
                        text: root.timeText
                        color: "#e8ece9"
                        font.family: "Fira Code"
                        font.pixelSize: 30
                        font.weight: Font.Medium
                        font.letterSpacing: -0.5
                    }
                    Text {
                        text: root.dateText
                        color: "#6b7d77"
                        font.family: "Fira Code"
                        font.pixelSize: 10
                    }

                    Item { Layout.preferredHeight: 16 }

                    // Subtle power controls inside sidebar footer
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true; height: 26; radius: 7
                            color: rbtMa.containsMouse ? "#222d2a" : "#18201e"
                            border.color: "#2b3934"; border.width: 1
                            Text { anchors.centerIn: parent; text: "Neustart"; color: "#8fa09a"; font.family: "Inter"; font.pixelSize: 10 }
                            MouseArea { id: rbtMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sddm.reboot() }
                        }

                        Rectangle {
                            Layout.preferredWidth: 46; height: 26; radius: 7
                            color: pwrMa.containsMouse ? "#33cf6a62" : "#18201e"
                            border.color: pwrMa.containsMouse ? "#cf6a62" : "#2b3934"; border.width: 1
                            Text { anchors.centerIn: parent; text: "Aus"; color: pwrMa.containsMouse ? "#cf6a62" : "#8fa09a"; font.family: "Inter"; font.pixelSize: 10 }
                            MouseArea { id: pwrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sddm.powerOff() }
                        }
                    }
                }
            }

            // 1px vertical divider
            Rectangle {
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: "#222e2a"
            }

            // Right login panel
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Header (52px, linear §3.14)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 18
                        spacing: 8
                        Text {
                            text: "Anmelden"
                            color: "#e8ece9"
                            font.family: "Inter"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        Item { Layout.fillWidth: true }
                        // Session pill (click to cycle if multiple)
                        Rectangle {
                            height: 22
                            width: sessText.implicitWidth + 14
                            radius: 6
                            color: sessMa.containsMouse ? "#222d2a" : "#18201e"
                            border.color: "#2b3934"; border.width: 1
                            Text {
                                id: sessText
                                anchors.centerIn: parent
                                color: "#8fa09a"
                                font.family: "Fira Code"
                                font.pixelSize: 9
                                text: sessionModel.count > 0 ? sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4) : "Taiga"
                            }
                            MouseArea {
                                id: sessMa
                                anchors.fill: parent
                                hoverEnabled: true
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

                // 1px horizontal divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#222e2a"
                }

                // Form body
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 20
                    spacing: 12

                    // User selector row
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: 9
                        color: userMa.containsMouse && userModel.count > 1 ? "#202a27" : "#18201e"
                        border.color: "#2b3934"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8
                            Rectangle { width: 7; height: 7; radius: 4; color: "#5db89e" }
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
                                font.pixelSize: 12
                            }
                        }

                        MouseArea {
                            id: userMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: userModel.count > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (userModel.count > 1) {
                                    root.userIndex = (root.userIndex + 1) % userModel.count;
                                }
                            }
                        }
                    }

                    // Password field with inline submit button
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 10
                        color: "#101514"
                        border.color: root.errorText.length > 0
                                      ? "#cf6a62"
                                      : (pwInput.activeFocus ? "#5db89e" : "#2b3934")
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 6
                            spacing: 8

                            TextInput {
                                id: pwInput
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                color: "#e8ece9"
                                font.family: "Inter"
                                font.pixelSize: 13
                                focus: true
                                clip: true
                                onAccepted: doLogin()

                                Text {
                                    visible: pwInput.text.length === 0
                                    text: "Passwort eingeben …"
                                    color: "#5f706a"
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                }
                            }

                            Rectangle {
                                width: 28; height: 28; radius: 7
                                color: loginMa.containsMouse ? "#5db89e" : "#24322e"
                                Text {
                                    anchors.centerIn: parent
                                    text: "→"
                                    color: loginMa.containsMouse ? "#0b1915" : "#e8ece9"
                                    font.family: "Fira Code"
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: loginMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: doLogin()
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.errorText.length > 0 ? root.errorText : "Enter zum Anmelden"
                        color: root.errorText.length > 0 ? "#cf6a62" : "#6b7d77"
                        font.family: "Inter"
                        font.pixelSize: 10
                    }

                    Item { Layout.fillHeight: true }
                }
            }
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
