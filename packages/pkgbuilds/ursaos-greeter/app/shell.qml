// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Wayland-native greetd greeter (cage + Quickshell, §3.14 2-column card).
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: root

    property var users: []
    property var sessions: []
    property int userIndex: 0
    property int sessionIndex: 0
    property string hostname: ""
    property bool hasSocket: false
    property bool submitting: false
    property bool showPassword: false
    property string errorText: ""
    property string timeText: Qt.formatDateTime(new Date(), "HH:mm")
    property string dateText: Qt.formatDateTime(new Date(), "ddd · d. MMM")

    readonly property var currentUser: (users.length > 0 && userIndex >= 0 && userIndex < users.length) ? users[userIndex] : ({ username: "", display: "Benutzer" })
    readonly property var currentSession: (sessions.length > 0 && sessionIndex >= 0 && sessionIndex < sessions.length) ? sessions[sessionIndex] : ({ id: "ursaos-hyprland", name: "Taiga", exec: "ursaos-hyprland-session" })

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

    Process {
        id: infoProc
        command: ["/usr/bin/python3", "/usr/lib/ursaos/greeter-ctl.py", "info"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    root.users = d.users || [];
                    root.sessions = d.sessions || [];
                    root.hostname = d.hostname || "";
                    root.hasSocket = Boolean(d.has_socket);
                    var last = d.last || {};
                    if (last.user) {
                        for (var i = 0; i < root.users.length; i++) {
                            if (root.users[i].username === last.user) { root.userIndex = i; break; }
                        }
                    }
                    if (last.session) {
                        for (var j = 0; j < root.sessions.length; j++) {
                            if (root.sessions[j].id === last.session) { root.sessionIndex = j; break; }
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: loginProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.submitting = false;
                try {
                    var d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        Qt.quit();
                    } else {
                        root.errorText = d.error || "Anmeldung fehlgeschlagen.";
                        pwIn.text = "";
                        pwIn.forceActiveFocus();
                    }
                } catch (e) {
                    root.errorText = "Anmeldung fehlgeschlagen.";
                    pwIn.text = "";
                    pwIn.forceActiveFocus();
                }
            }
        }
    }

    function submitLogin() {
        if (root.submitting || pwIn.text.length === 0 || !root.currentUser.username) return;
        root.submitting = true;
        root.errorText = "";
        var payload = JSON.stringify({
            user: root.currentUser.username,
            password: pwIn.text,
            exec: root.currentSession.exec,
            session_id: root.currentSession.id
        });
        loginProc.command = [
            "/usr/bin/python3", "-c",
            "import subprocess, sys\n" +
            "p = subprocess.run(['/usr/bin/python3', '/usr/lib/ursaos/greeter-ctl.py', 'login'], input=sys.argv[1], text=True, capture_output=True)\n" +
            "sys.stdout.write(p.stdout or '')\n" +
            "sys.exit(p.returncode)\n",
            payload
        ];
        loginProc.running = true;
    }

    Component.onCompleted: {
        infoProc.running = true;
        Qt.callLater(function() { pwIn.forceActiveFocus(); });
    }

    Window {
        id: win
        title: "UrsaOS Login"
        visible: true
        visibility: Window.FullScreen
        flags: Qt.FramelessWindowHint | Qt.Window
        color: Theme.bg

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
            anchors.centerIn: parent
            width: 540
            height: root.errorText !== "" ? 304 : 268
            radius: 18
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            RowLayout {
                anchors.fill: parent
                anchors.margins: 1
                spacing: 0

                // Left sidebar (radius 17, Theme.bg)
                Rectangle {
                    Layout.preferredWidth: 192
                    Layout.fillHeight: true
                    radius: 17
                    color: Theme.bg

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
                                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 10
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

                        Text {
                            text: root.timeText
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 30
                            font.weight: Font.Medium
                            font.letterSpacing: -0.5
                        }
                        Text {
                            text: root.dateText
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }

                        Item { Layout.preferredHeight: 16 }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: 7
                                color: rbtMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Neustart"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10 }
                                MouseArea {
                                    id: rbtMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(["/usr/bin/python3", "/usr/lib/ursaos/greeter-ctl.py", "reboot"])
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 46; Layout.preferredHeight: 26; radius: 7
                                color: pwrMa.containsMouse ? Theme.dangerSoft : Theme.surface
                                border.color: pwrMa.containsMouse ? Theme.danger : Theme.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "Aus"; color: pwrMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 10 }
                                MouseArea {
                                    id: pwrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(["/usr/bin/python3", "/usr/lib/ursaos/greeter-ctl.py", "poweroff"])
                                }
                            }
                        }
                    }
                }

                // 1px vertical divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: Theme.borderSubtle
                }

                // Right login panel
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Header (52px)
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
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: sessText.implicitWidth + 14
                                radius: 6
                                color: sessMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: Theme.border; border.width: 1
                                Text {
                                    id: sessText
                                    anchors.centerIn: parent
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    text: root.currentSession.name
                                }
                                MouseArea {
                                    id: sessMa; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: root.sessions.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (root.sessions.length > 1) root.sessionIndex = (root.sessionIndex + 1) % root.sessions.length;
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 20
                        spacing: 10

                        // User row (click to cycle if multiple users)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: Theme.radiusSm
                            color: userMa.containsMouse && root.users.length > 1 ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignLeft
                                    elide: Text.ElideRight
                                    text: root.currentUser.display
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                                Text {
                                    text: root.currentUser.username
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                }
                            }
                            MouseArea {
                                id: userMa; anchors.fill: parent; hoverEnabled: true
                                cursorShape: root.users.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (root.users.length > 1) {
                                        root.userIndex = (root.userIndex + 1) % root.users.length;
                                        root.errorText = "";
                                        pwIn.forceActiveFocus();
                                    }
                                }
                            }
                        }

                        // Password input
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: Theme.radiusSm
                            color: Theme.surface
                            border.color: pwIn.activeFocus ? Theme.accent : Theme.border
                            border.width: 1
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 8
                                spacing: 6
                                TextInput {
                                    id: pwIn
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                    passwordCharacter: "•"
                                    color: Theme.text
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    clip: true
                                    enabled: !root.submitting
                                    Keys.onReturnPressed: root.submitLogin()
                                    Keys.onEnterPressed: root.submitLogin()
                                }
                                Text {
                                    text: root.showPassword ? "abc" : "•••"
                                    color: root.showPassword ? Theme.accent : Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.showPassword = !root.showPassword; pwIn.forceActiveFocus(); }
                                    }
                                }
                            }
                        }

                        // Error / status feedback
                        Rectangle {
                            visible: root.errorText !== ""
                            Layout.fillWidth: true
                            implicitHeight: errTxt.implicitHeight + 12
                            radius: Theme.radiusSm
                            color: Theme.dangerSoft
                            border.color: Theme.danger
                            border.width: 1
                            Text {
                                id: errTxt
                                anchors.fill: parent
                                anchors.margins: 6
                                wrapMode: Text.WordWrap
                                text: root.errorText
                                color: Theme.danger
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                            }
                        }

                        Item { Layout.fillHeight: true }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: root.hostname ? ("Wayland · " + root.hostname) : "Wayland"
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 32
                                Layout.preferredWidth: 108
                                radius: Theme.radiusSm
                                color: (root.submitting || pwIn.text.length === 0) ? Theme.surfaceActive : Theme.accentSoft
                                border.color: (root.submitting || pwIn.text.length === 0) ? Theme.border : Theme.accent
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: root.submitting ? "Prüfe …" : "Anmelden"
                                    color: (root.submitting || pwIn.text.length === 0) ? Theme.textMuted : Theme.accent
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: (root.submitting || pwIn.text.length === 0) ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    enabled: !root.submitting && pwIn.text.length > 0
                                    onClicked: root.submitLogin()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
