// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Lock Screen — native WlSessionLock + PAM (pure QML, §3.14 2-column card).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "."

Scope {
    id: lockScope
    required property var shellRoot

    property string enteredPassword: ""
    property string errorText: ""
    property bool unlocking: false
    property string timeText: ""
    property string dateText: ""
    property string userName: Quickshell.env("USER") || "Benutzer"
    property string hostName: Quickshell.env("HOSTNAME") || ""

    function updateClock() {
        var now = new Date();
        var days = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"];
        var months = ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"];
        var hh = String(now.getHours()).padStart(2, "0");
        var mm = String(now.getMinutes()).padStart(2, "0");
        lockScope.timeText = hh + ":" + mm;
        lockScope.dateText = days[now.getDay()] + " · " + now.getDate() + ". " + months[now.getMonth()];
    }

    function submitPassword(pw) {
        if (lockScope.unlocking || pw.length === 0) return;
        lockScope.enteredPassword = pw;
        lockScope.errorText = "";
        lockScope.unlocking = true;
        pam.start();
    }

    Timer {
        interval: 1000
        running: lockScope.shellRoot.locked
        repeat: true
        triggeredOnStart: true
        onTriggered: lockScope.updateClock()
    }

    PamContext {
        id: pam
        config: "login"

        onPamMessage: {
            if (this.responseRequired) {
                this.respond(lockScope.enteredPassword);
            }
        }

        onCompleted: function(result) {
            lockScope.unlocking = false;
            lockScope.enteredPassword = "";
            if (result === PamResult.Success) {
                lockScope.errorText = "";
                lockScope.shellRoot.locked = false;
            } else {
                lockScope.errorText = "Falsches Passwort";
            }
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: lockScope.shellRoot.locked

        WlSessionLockSurface {
            id: surface
            color: Theme.bg

            Component.onCompleted: {
                lockScope.updateClock();
                pwInput.forceActiveFocus();
            }

            // Active Taiga wallpaper (reactive)
            Image {
                anchors.fill: parent
                source: "file://" + lockScope.shellRoot.wallpaperPath
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }

            // Deep calm Taiga veil (matches §3.14 atmosphere)
            Rectangle {
                anchors.fill: parent
                color: Theme.bg
                opacity: 0.72
            }

            // Centered Taiga §3.14 2-column card (exact twin of ursaos-greeter)
            Rectangle {
                anchors.centerIn: parent
                width: 520
                height: 232
                radius: 18
                color: Theme.bgGlass
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 1
                    spacing: 0

                    // Left sidebar (radius 17, Theme.bg)
                    Rectangle {
                        Layout.preferredWidth: 186
                        Layout.fillHeight: true
                        radius: 17
                        color: Theme.bg

                        // Square off right edge against the 1px divider
                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: 17
                            color: Theme.bg
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 20
                            spacing: 0

                            RowLayout {
                                spacing: 10
                                Rectangle {
                                    width: 34; height: 34; radius: 10
                                    color: Theme.surface
                                    border.color: Theme.border; border.width: 1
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
                                        color: Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: 15
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: "Taiga"
                                        color: Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Crisp monospace clock (no giant KDE clock)
                            Text {
                                text: lockScope.timeText
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 30
                                font.weight: Font.Medium
                                font.letterSpacing: -0.5
                            }
                            Text {
                                text: lockScope.dateText
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    // 1px vertical divider
                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: Theme.borderSubtle
                    }

                    // Right unlock panel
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
                                Icon { name: "lock"; size: 14; color: Theme.accent }
                                Text {
                                    text: "Sitzung gesperrt"
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 7; height: 7; radius: 4
                                    color: lockScope.unlocking ? Theme.accent : Theme.gold
                                }
                            }
                        }

                        // 1px horizontal divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderSubtle
                        }

                        // Form body
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.margins: 20
                            spacing: 12

                            // Active user row
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Icon { name: "user"; size: 13; color: Theme.textDim }
                                Text {
                                    text: lockScope.userName
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    visible: lockScope.hostName.length > 0
                                    text: lockScope.hostName
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                }
                            }

                            // Password field (§3.14 flat radius 10)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: 10
                                color: Theme.bg
                                border.color: lockScope.errorText.length > 0
                                              ? Theme.danger
                                              : (pwInput.activeFocus ? Theme.accent : Theme.border)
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
                                        color: Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: 13
                                        focus: true
                                        enabled: !lockScope.unlocking
                                        selectionColor: Theme.accentSoft
                                        clip: true

                                        Text {
                                            visible: pwInput.text.length === 0
                                            text: lockScope.unlocking ? "Prüfe …" : "Passwort eingeben …"
                                            color: Theme.textDim
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                        }

                                        onAccepted: {
                                            var pw = pwInput.text;
                                            pwInput.text = "";
                                            lockScope.submitPassword(pw);
                                        }
                                    }

                                    Rectangle {
                                        width: 28; height: 28; radius: 7
                                        color: goMa.containsMouse ? Theme.accent : Theme.surfaceActive
                                        Text {
                                            anchors.centerIn: parent
                                            text: "→"
                                            color: goMa.containsMouse ? Theme.accentText : Theme.text
                                            font.family: Theme.fontMono
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                        }
                                        MouseArea {
                                            id: goMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var pw = pwInput.text;
                                                pwInput.text = "";
                                                lockScope.submitPassword(pw);
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: lockScope.errorText.length > 0 ? lockScope.errorText : "Enter zum Entsperren"
                                color: lockScope.errorText.length > 0 ? Theme.danger : Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }
        }
    }
}
