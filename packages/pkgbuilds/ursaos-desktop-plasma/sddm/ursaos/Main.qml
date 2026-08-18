import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import SddmComponents 2.0

Item {
    id: root
    width: 1920
    height: 1080

    // Full-bleed UrsaOS wallpaper. Avoid SddmComponents.Background: config.background
    // is often not resolved to a file URL under the Qt6 greeter, leaving a solid color.
    Image {
        id: wallpaper
        anchors.fill: parent
        source: Qt.resolvedUrl("background.jpg")
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        mipmap: true
    }

    // Soft vignette so the card stays readable without burying the landscape.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: "#55051018" }
            GradientStop { position: 0.45; color: "#33051018" }
            GradientStop { position: 1.0; color: "#99050a12" }
        }
    }

    TextConstants {
        id: textConstants
    }

    property int sessionIndex: sessionCombo.currentIndex

    function tryLogin() {
        errorLabel.text = ""
        sddm.login(usernameField.text, passwordField.text, sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            passwordField.text = ""
            passwordField.focus = true
            errorLabel.text = textConstants.loginFailed
        }
        function onLoginSucceeded() {
            errorLabel.text = ""
        }
    }

    // Glass login card
    Rectangle {
        id: cardShell
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 420)
        height: cardColumn.implicitHeight + 56
        radius: 22
        color: "#99101824"
        border.width: 1
        border.color: "#55a8d4e8"
        clip: true

        ColumnLayout {
            id: cardColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 28
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: "UrsaOS"
                color: "#f4f8fb"
                font.pixelSize: 36
                font.weight: Font.DemiBold
                font.family: "Noto Sans"
                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                Layout.fillWidth: true
                text: sddm.hostName
                color: "#9bb6c8"
                font.pixelSize: 13
                font.family: "Noto Sans"
                horizontalAlignment: Text.AlignHCenter
            }

            Item { Layout.preferredHeight: 6 }

            Text {
                Layout.fillWidth: true
                text: textConstants.userName
                color: "#b7cbd8"
                font.pixelSize: 11
                font.family: "Noto Sans"
                font.capitalization: Font.AllUppercase
                opacity: 0.85
            }

            // QQC2.* avoids colliding with SddmComponents.ComboBox / TextBox names.
            QQC2.TextField {
                id: usernameField
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                text: userModel.lastUser
                color: "#f4f8fb"
                placeholderText: textConstants.userName
                placeholderTextColor: "#6f8798"
                font.pixelSize: 15
                font.family: "Noto Sans"
                selectByMouse: true
                leftPadding: 14
                rightPadding: 14
                KeyNavigation.tab: passwordField
                background: Rectangle {
                    radius: 12
                    color: usernameField.activeFocus ? "#40202e3c" : "#33182028"
                    border.width: 1
                    border.color: usernameField.activeFocus ? "#88d7e8" : "#3a5568"
                }
            }

            Text {
                Layout.fillWidth: true
                text: textConstants.password
                color: "#b7cbd8"
                font.pixelSize: 11
                font.family: "Noto Sans"
                font.capitalization: Font.AllUppercase
                opacity: 0.85
            }

            QQC2.TextField {
                id: passwordField
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                echoMode: TextInput.Password
                passwordCharacter: "•"
                color: "#f4f8fb"
                placeholderText: textConstants.password
                placeholderTextColor: "#6f8798"
                font.pixelSize: 15
                font.family: "Noto Sans"
                selectByMouse: true
                leftPadding: 14
                rightPadding: 14
                KeyNavigation.backtab: usernameField
                KeyNavigation.tab: sessionCombo
                Keys.onReturnPressed: root.tryLogin()
                Keys.onEnterPressed: root.tryLogin()
                background: Rectangle {
                    radius: 12
                    color: passwordField.activeFocus ? "#40202e3c" : "#33182028"
                    border.width: 1
                    border.color: passwordField.activeFocus ? "#88d7e8" : "#3a5568"
                }
            }

            Text {
                Layout.fillWidth: true
                text: textConstants.session
                color: "#b7cbd8"
                font.pixelSize: 11
                font.family: "Noto Sans"
                font.capitalization: Font.AllUppercase
                opacity: 0.85
            }

            QQC2.ComboBox {
                id: sessionCombo
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex
                font.pixelSize: 14
                font.family: "Noto Sans"
                KeyNavigation.backtab: passwordField
                KeyNavigation.tab: loginButton
                background: Rectangle {
                    radius: 12
                    color: sessionCombo.activeFocus || sessionCombo.hovered ? "#40202e3c" : "#33182028"
                    border.width: 1
                    border.color: sessionCombo.activeFocus ? "#88d7e8" : "#3a5568"
                }
                contentItem: Text {
                    leftPadding: 14
                    rightPadding: sessionCombo.indicator.width + 12
                    text: sessionCombo.displayText
                    color: "#f4f8fb"
                    font: sessionCombo.font
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                delegate: QQC2.ItemDelegate {
                    width: sessionCombo.width
                    height: 36
                    highlighted: sessionCombo.highlightedIndex === index
                    contentItem: Text {
                        text: model.name !== undefined ? model.name : modelData
                        color: "#f4f8fb"
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 10
                    }
                    background: Rectangle {
                        color: parent.highlighted ? "#4030a0b8" : "transparent"
                        radius: 8
                    }
                }
                popup: QQC2.Popup {
                    y: sessionCombo.height + 4
                    width: sessionCombo.width
                    padding: 4
                    implicitHeight: Math.min(contentItem.implicitHeight + 8, 240)
                    contentItem: ListView {
                        clip: true
                        implicitHeight: contentHeight
                        model: sessionCombo.popup.visible ? sessionCombo.delegateModel : null
                        currentIndex: sessionCombo.highlightedIndex
                    }
                    background: Rectangle {
                        radius: 12
                        color: "#e6101824"
                        border.color: "#55a8d4e8"
                        border.width: 1
                    }
                }
            }

            Text {
                id: errorLabel
                Layout.fillWidth: true
                Layout.preferredHeight: text === "" ? 0 : implicitHeight
                color: "#ff8f9a"
                font.pixelSize: 13
                font.family: "Noto Sans"
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            Item { Layout.preferredHeight: 4 }

            Rectangle {
                id: loginButton
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 13
                activeFocusOnTab: true
                color: {
                    if (loginMouse.pressed || loginButton.activeFocus)
                        return "#3ad0e4"
                    if (loginMouse.containsMouse)
                        return "#45dcf0"
                    return "#29b9d0"
                }
                border.width: 1
                border.color: "#b9a1ff"

                Text {
                    anchors.centerIn: parent
                    text: textConstants.login
                    color: "#071018"
                    font.bold: true
                    font.pixelSize: 16
                    font.family: "Noto Sans"
                }

                MouseArea {
                    id: loginMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.tryLogin()
                }

                Keys.onReturnPressed: root.tryLogin()
                Keys.onEnterPressed: root.tryLogin()
                Keys.onSpacePressed: root.tryLogin()
                KeyNavigation.backtab: sessionCombo
                KeyNavigation.tab: usernameField
            }
        }
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        spacing: 10

        Rectangle {
            width: rebootLabel.implicitWidth + 24
            height: 34
            radius: 17
            color: rebootMouse.containsMouse ? "#55202830" : "#33201820"
            border.width: 1
            border.color: "#446a8498"

            Text {
                id: rebootLabel
                anchors.centerIn: parent
                text: textConstants.reboot
                color: "#c5d8e4"
                font.pixelSize: 12
                font.family: "Noto Sans"
            }

            MouseArea {
                id: rebootMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.reboot()
            }
        }

        Rectangle {
            width: shutdownLabel.implicitWidth + 24
            height: 34
            radius: 17
            color: shutdownMouse.containsMouse ? "#55202830" : "#33201820"
            border.width: 1
            border.color: "#446a8498"

            Text {
                id: shutdownLabel
                anchors.centerIn: parent
                text: textConstants.shutdown
                color: "#c5d8e4"
                font.pixelSize: 12
                font.family: "Noto Sans"
            }

            MouseArea {
                id: shutdownMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.powerOff()
            }
        }
    }

    Component.onCompleted: {
        if (usernameField.text === "")
            usernameField.forceActiveFocus()
        else
            passwordField.forceActiveFocus()
    }
}
