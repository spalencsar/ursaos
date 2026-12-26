// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Lock Screen — native WlSessionLock + PAM (pure QML).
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

    function updateClock() {
        var now = new Date();
        var days = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"];
        var months = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"];
        var hh = String(now.getHours()).padStart(2, "0");
        var mm = String(now.getMinutes()).padStart(2, "0");
        lockScope.timeText = hh + ":" + mm;
        lockScope.dateText = days[now.getDay()] + ", " + now.getDate() + ". " + months[now.getMonth()];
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

            // Taiga wallpaper backdrop
            Image {
                anchors.fill: parent
                source: "file:///usr/share/ursaos/shell/wallpaper/taiga.png"
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }

            // Calm dim overlay
            Rectangle {
                anchors.fill: parent
                color: "#880b0f0e"
            }

            // Centered clock + password card
            ColumnLayout {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -24
                spacing: 26

                // Time & date
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 4

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: lockScope.timeText
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: 78
                        font.weight: Font.Light
                        font.letterSpacing: -1.5
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: lockScope.dateText
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: 16
                        font.weight: Font.Normal
                    }
                }

                // Password pill
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 10

                    Rectangle {
                        width: 286
                        height: 46
                        radius: 23
                        color: "#cc121816"
                        border.color: lockScope.errorText.length > 0
                                      ? Theme.danger
                                      : (pwInput.activeFocus ? Theme.accent : Theme.border)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 8
                            spacing: 10

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: lockScope.unlocking ? Theme.accent : Theme.gold
                            }

                            TextInput {
                                id: pwInput
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: 14
                                focus: true
                                enabled: !lockScope.unlocking
                                selectionColor: Theme.accentSoft

                                Text {
                                    visible: pwInput.text.length === 0
                                    text: lockScope.unlocking ? "Prüfe …" : "Passwort …"
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: 14
                                }

                                onAccepted: {
                                    var pw = pwInput.text;
                                    pwInput.text = "";
                                    lockScope.submitPassword(pw);
                                }
                            }

                            Rectangle {
                                width: 30
                                height: 30
                                radius: 15
                                color: goMa.containsMouse ? Theme.accent : "#24322e"
                                Text {
                                    anchors.centerIn: parent
                                    text: "→"
                                    color: goMa.containsMouse ? Theme.accentText : Theme.text
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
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
                        Layout.alignment: Qt.AlignHCenter
                        visible: lockScope.errorText.length > 0
                        text: lockScope.errorText
                        color: Theme.danger
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }
            }

            // Subtle UrsaOS brand mark at bottom
            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                spacing: 7

                Rectangle { width: 7; height: 7; radius: 4; color: Theme.gold }
                Text {
                    text: "UrsaOS"
                    color: Theme.textDim
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.letterSpacing: 0.4
                }
            }
        }
    }
}
