// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Pinentry — Taiga §3.14 GPG / OpenPGP password & confirm dialog.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

ShellRoot {
    id: root

    property string mode: "getpin" // "getpin" | "confirm" | "message"
    property string dlgTitle: "OpenPGP-Schlüssel entsperren"
    property string dlgDesc: ""
    property string dlgPrompt: "Passwort"
    property string dlgError: ""
    property string dlgOk: "OK"
    property string dlgCancel: "Abbrechen"
    property string resultFile: ""
    property bool showPassword: false
    property bool submitted: false
    property string pendingOut: ""

    function submit(ok) {
        if (root.submitted) return;
        root.submitted = true;
        var payload = {
            ok: Boolean(ok),
            value: (ok && root.mode === "getpin") ? pwInput.text : ""
        };
        if (root.resultFile) {
            root.pendingOut = JSON.stringify(payload);
            writeProc.running = true;
        } else {
            Qt.quit();
        }
    }

    Process {
        id: initProc
        command: [
            "python3", "-c",
            "import json, os\n" +
            "home = os.path.expanduser('~')\n" +
            "out = {'req': {}, 'theme': {}}\n" +
            "rp = os.environ.get('URSAOS_PINENTRY_REQ', '').strip()\n" +
            "if rp and os.path.isfile(rp):\n" +
            "    try: out['req'] = json.load(open(rp, encoding='utf-8'))\n" +
            "    except Exception: pass\n" +
            "try: out['theme'] = json.load(open(home + '/.config/ursaos/theme.json', encoding='utf-8'))\n" +
            "except Exception: pass\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    var t = d.theme || {};
                    if (t.theme) Theme.applyPalette(t.theme);
                    if (t.fontSans) Theme.fontSans = t.fontSans;
                    if (t.fontMono) Theme.fontMono = t.fontMono;
                    if (typeof t.fontOffset === "number") Theme.fontOffset = t.fontOffset;
                    if (typeof t.cornerRadius === "number") Theme.cornerRadius = t.cornerRadius;

                    var r = d.req || {};
                    if (r.mode) root.mode = r.mode;
                    if (r.title) root.dlgTitle = r.title;
                    if (r.desc) root.dlgDesc = r.desc;
                    if (r.prompt) root.dlgPrompt = r.prompt;
                    if (r.error) root.dlgError = r.error;
                    if (r.ok) root.dlgOk = r.ok;
                    if (r.cancel) root.dlgCancel = r.cancel;
                    if (r.resultFile) root.resultFile = r.resultFile;
                } catch (e) {}
                Qt.callLater(function() {
                    if (root.mode === "getpin") pwInput.forceActiveFocus();
                });
            }
        }
    }

    Process {
        id: writeProc
        command: [
            "python3", "-c",
            "import os, sys\n" +
            "p, data = sys.argv[1], sys.argv[2]\n" +
            "with open(p, 'w', encoding='utf-8') as f: f.write(data)\n" +
            "os.chmod(p, 0o600)\n",
            root.resultFile,
            root.pendingOut
        ]
        onExited: Qt.quit()
    }

    Component.onCompleted: initProc.running = true

    PanelWindow {
        id: win
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            color: "#66000000"
        }

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: Math.min(480, parent.width - 48)
            height: cardCol.implicitHeight + 36
            radius: 18
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            Keys.onEscapePressed: root.submit(false)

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

                        Canvas {
                            id: lockCanvas
                            anchors.centerIn: parent
                            width: 16; height: 16
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = Theme.accent;
                                ctx.lineWidth = 1.6;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                // Lock body
                                ctx.beginPath();
                                ctx.roundedRect(3, 7, 10, 7, 1.8, 1.8);
                                ctx.stroke();
                                // Shackle
                                ctx.beginPath();
                                ctx.arc(8, 7, 3, Math.PI, 0, false);
                                ctx.stroke();
                            }
                            Connections {
                                target: Theme
                                function onThemeIdChanged() { lockCanvas.requestPaint(); }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: root.dlgTitle
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(11, 14 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: "UrsaOS · OpenPGP / GnuPG"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                    }

                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: 16
                        }
                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.submit(false)
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Description
                Text {
                    visible: root.dlgDesc.length > 0
                    Layout.fillWidth: true
                    text: root.dlgDesc
                    color: Theme.textMuted
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                    wrapMode: Text.WordWrap
                    lineHeight: 1.32
                }

                // Error hint (e.g. wrong passphrase)
                Rectangle {
                    visible: root.dlgError.length > 0
                    Layout.fillWidth: true
                    implicitHeight: errLbl.implicitHeight + 14
                    radius: 8
                    color: Theme.dangerSoft
                    border.color: Theme.danger
                    border.width: 1
                    Text {
                        id: errLbl
                        anchors.fill: parent
                        anchors.margins: 7
                        text: root.dlgError
                        color: Theme.danger
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(9, 11 + Theme.fontOffset)
                        wrapMode: Text.WordWrap
                    }
                }

                // Password input
                ColumnLayout {
                    visible: root.mode === "getpin"
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: root.dlgPrompt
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
                                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                passwordCharacter: "•"
                                clip: true
                                Keys.onReturnPressed: root.submit(true)
                                Keys.onEnterPressed: root.submit(true)
                                Keys.onEscapePressed: root.submit(false)
                            }

                            Rectangle {
                                width: 28; height: 26; radius: 7
                                color: eyeMa.containsMouse ? Theme.surfaceHover : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: root.showPassword ? "abc" : "•••"
                                    color: root.showPassword ? Theme.accent : Theme.textDim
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
                                        root.showPassword = !root.showPassword;
                                        pwInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                // Actions
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: root.mode !== "message"
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: Math.max(96, cancelLbl.implicitWidth + 28)
                        radius: 10
                        color: cancelMa.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.color: Theme.border
                        border.width: 1
                        Text {
                            id: cancelLbl
                            anchors.centerIn: parent
                            text: root.dlgCancel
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
                            onClicked: root.submit(false)
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: Math.max(96, okLbl.implicitWidth + 32)
                        radius: 10
                        color: okMa.containsMouse ? Qt.darker(Theme.accent, 1.08) : Theme.accent
                        Text {
                            id: okLbl
                            anchors.centerIn: parent
                            text: root.dlgOk
                            color: Theme.accentText
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(9, 12 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: okMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.submit(true)
                        }
                    }
                }
            }
        }
    }
}
