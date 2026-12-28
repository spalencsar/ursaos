// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Mullvad popup — connect/disconnect, location search, account.
// Talks to the local `mullvad` CLI via mullvad-ctl.py. Hidden unless CLI exists.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "mullvad"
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
    property bool busy: false
    property bool available: false
    property string tunnelState: "missing"
    property string location: ""
    property string relay: ""
    property bool loggedIn: false
    property string expires: ""
    property string version: ""
    property bool cliJson: true
    property string statusMsg: ""
    property bool statusError: false
    property var cities: []
    property string searchQuery: ""
    property string accountDraft: ""

    readonly property bool connected: popup.tunnelState === "connected"
    readonly property bool connecting: popup.tunnelState === "connecting" || popup.tunnelState === "disconnecting"
    readonly property var filteredCities: {
        var q = popup.searchQuery.trim().toLowerCase();
        var src = popup.cities || [];
        if (!q) return src;
        var out = [];
        for (var i = 0; i < src.length; i++) {
            var item = src[i];
            var hay = String(item.label || "") + " " + String(item.cityCode || "") + " " + String(item.countryCode || "");
            if (hay.toLowerCase().indexOf(q) !== -1) out.push(item);
        }
        return out;
    }

    function ctlScript() {
        var u = Qt.resolvedUrl("mullvad-ctl.py").toString();
        if (u.indexOf("file://") === 0) u = decodeURIComponent(u.substring(7));
        return u;
    }

    function setStatus(msg, isErr) {
        popup.statusMsg = msg;
        popup.statusError = Boolean(isErr);
        statusClearTimer.restart();
    }

    function applyStatus(obj) {
        popup.available = Boolean(obj.available);
        popup.tunnelState = String(obj.state || "unknown");
        popup.location = String(obj.location || "");
        popup.relay = String(obj.relay || "");
        popup.loggedIn = Boolean(obj.loggedIn);
        popup.expires = String(obj.expires || "");
        popup.version = String(obj.version || "");
        popup.cliJson = obj.cliJson !== false;
        popup.shellRoot.mullvadAvailable = popup.available;
        popup.shellRoot.mullvadConnected = popup.connected;
        popup.shellRoot.mullvadLocation = popup.location;
    }

    function refreshStatus() {
        if (statusProc.running) return;
        statusProc.running = true;
    }

    function refreshRelays() {
        if (relaysProc.running) return;
        relaysProc.running = true;
    }

    function toggleTunnel() {
        if (popup.busy || !popup.available) return;
        if (!popup.loggedIn) {
            popup.setStatus("Zuerst bei Mullvad anmelden.", true);
            return;
        }
        popup.busy = true;
        popup.setStatus(popup.connected ? "Trenne …" : "Verbinde …", false);
        actionProc.command = ["python3", popup.ctlScript(), popup.connected ? "disconnect" : "connect"];
        actionProc.running = true;
    }

    function pickCity(item) {
        if (popup.busy || !item) return;
        if (!popup.loggedIn) {
            popup.setStatus("Zuerst bei Mullvad anmelden.", true);
            return;
        }
        popup.busy = true;
        popup.setStatus("Verbinde mit " + item.label + " …", false);
        actionProc.command = ["python3", popup.ctlScript(), "set-location", item.countryCode, item.cityCode];
        actionProc.running = true;
    }

    function loginAccount() {
        var acc = popup.accountDraft.replace(/\s+/g, "");
        if (!acc || popup.busy) return;
        popup.busy = true;
        popup.setStatus("Melde an …", false);
        actionProc.command = ["python3", popup.ctlScript(), "login", acc];
        actionProc.running = true;
    }

    function stateLabel() {
        if (!popup.available) return "CLI fehlt";
        if (popup.tunnelState === "connected") return "Verbunden";
        if (popup.tunnelState === "connecting") return "Verbindet …";
        if (popup.tunnelState === "disconnecting") return "Trennt …";
        if (popup.tunnelState === "blocked") return "Blockiert";
        if (popup.tunnelState === "error") return "Fehler";
        return "Getrennt";
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            statusMsg = "";
            searchQuery = "";
            accountDraft = "";
            openAnim.restart();
            refreshStatus();
            refreshRelays();
        }
    }

    NumberAnimation {
        id: openAnim
        target: popup
        property: "reveal"
        from: 0
        to: 1
        duration: Theme.animNormal
        easing.type: Easing.OutCubic
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        repeat: false
        onTriggered: popup.statusMsg = ""
    }

    Timer {
        interval: 2500
        repeat: true
        running: popup.visible
        onTriggered: popup.refreshStatus()
    }

    Process {
        id: statusProc
        command: ["python3", popup.ctlScript(), "status"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    popup.applyStatus(JSON.parse(line));
                } catch (e) {}
            }
        }
    }

    Process {
        id: relaysProc
        command: ["python3", popup.ctlScript(), "relays"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var obj = JSON.parse(line);
                    popup.cities = obj.cities || [];
                    if (!obj.ok && obj.error) popup.setStatus(obj.error, true);
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var obj = JSON.parse(line);
                    if (!obj.ok) popup.setStatus(obj.error || "Aktion fehlgeschlagen.", true);
                    else popup.setStatus("OK.", false);
                } catch (e) {}
            }
        }
        onExited: function() {
            popup.busy = false;
            popup.accountDraft = "";
            popup.refreshStatus();
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    Rectangle {
        id: card
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Theme.barHeight + Theme.gapPopup
        anchors.rightMargin: 14
        width: 392
        height: Math.min(desiredHeight, popup.height - Theme.barHeight - Theme.gapPopup - 16)
        radius: 16
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        opacity: popup.reveal
        clip: true
        transform: Translate { y: (1 - popup.reveal) * -8 }

        readonly property int desiredHeight: headerBar.height + 1 + bodyFlick.contentHeight + 1 + footerCol.implicitHeight + 16

        MouseArea { anchors.fill: parent }

        Keys.onEscapePressed: popup.shellRoot.activePopup = ""
        focus: popup.visible

        Rectangle {
            id: headerBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 54
            color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 10
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 10
                    color: popup.connected ? Theme.accent : Theme.surface
                    border.color: popup.connected ? Theme.accent : Theme.border
                    border.width: 1
                    Icon {
                        anchors.centerIn: parent
                        name: "shield"
                        size: 16
                        color: popup.connected ? Theme.accentText : Theme.textMuted
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "Mullvad VPN"
                        color: Theme.text
                        font.family: Theme.fontSans
                        font.pixelSize: Theme.fontMd
                        font.weight: Font.DemiBold
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: popup.location ? (popup.stateLabel() + " · " + popup.location) : popup.stateLabel()
                        color: popup.connected ? Theme.accent : Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontXs
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 24
                    radius: 12
                    color: popup.connected ? Theme.accentSoft : Theme.surface
                    border.color: popup.connected ? Theme.accent : Theme.border
                    border.width: 1
                    opacity: popup.busy ? 0.6 : 1
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: popup.connected ? 21 : 4
                        color: popup.connected ? Theme.accent : Theme.textDim
                        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !popup.busy
                        onClicked: popup.toggleTunnel()
                    }
                }

                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                    Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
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

        Rectangle {
            id: topDivider
            anchors.top: headerBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.borderSubtle
        }

        Flickable {
            id: bodyFlick
            anchors.top: topDivider.bottom
            anchors.bottom: footerDivider.top
            anchors.left: parent.left
            anchors.right: parent.right
            clip: true
            interactive: true
            flickableDirection: Flickable.VerticalFlick
            contentWidth: width
            contentHeight: bodyCol.implicitHeight + 28
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: bodyCol
                width: bodyFlick.width - 28
                x: 14
                y: 14
                spacing: 10

                Rectangle {
                    visible: !popup.available
                    Layout.fillWidth: true
                    implicitHeight: missCol.implicitHeight + 20
                    radius: Theme.radiusSm
                    color: Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1
                    ColumnLayout {
                        id: missCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 10
                        spacing: 4
                        Text {
                            text: "Mullvad-CLI nicht gefunden"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Theme.fontSm
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: "Paket mullvad-vpn installieren. Die Pille erscheint danach in der Bar."
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: Theme.fontXs
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }

                Rectangle {
                    visible: popup.available && !popup.cliJson
                    Layout.fillWidth: true
                    implicitHeight: warnCol.implicitHeight + 18
                    radius: Theme.radiusSm
                    color: Theme.surface
                    border.color: Theme.gold
                    border.width: 1
                    ColumnLayout {
                        id: warnCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 10
                        spacing: 2
                        Text {
                            text: "CLI ohne JSON-Status"
                            color: Theme.gold
                            font.family: Theme.fontSans
                            font.pixelSize: Theme.fontSm
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: popup.version ? popup.version : "Einzelne Felder können ungenau sein."
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontXs
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                    }
                }

                Rectangle {
                    visible: popup.available && !popup.loggedIn
                    Layout.fillWidth: true
                    implicitHeight: loginCol.implicitHeight + 20
                    radius: Theme.radiusSm
                    color: Theme.surface
                    border.color: Theme.border
                    border.width: 1
                    ColumnLayout {
                        id: loginCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 8
                        Text {
                            text: "Konto"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontXs
                            font.weight: Font.DemiBold
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 8
                            color: Theme.bg
                            border.color: accInput.activeFocus ? Theme.accent : Theme.borderSubtle
                            border.width: 1
                            TextInput {
                                id: accInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                echoMode: TextInput.Password
                                selectionColor: Theme.accentSoft
                                selectedTextColor: Theme.text
                                text: popup.accountDraft
                                onTextChanged: popup.accountDraft = text
                                Keys.onReturnPressed: popup.loginAccount()
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                text: "Kontonummer"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Theme.fontSm
                                visible: accInput.text.length === 0 && !accInput.activeFocus
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: 8
                            color: loginMa.containsMouse ? Theme.surfaceHover : Theme.accentSoft
                            border.color: Theme.accent
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "Anmelden"
                                color: Theme.accent
                                font.family: Theme.fontSans
                                font.pixelSize: Theme.fontSm
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: loginMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !popup.busy
                                onClicked: popup.loginAccount()
                            }
                        }
                    }
                }

                Rectangle {
                    visible: popup.available
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 8
                    color: Theme.surface
                    border.color: searchInput.activeFocus ? Theme.accent : Theme.borderSubtle
                    border.width: 1
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 8
                        Icon { name: "search"; size: 13; color: Theme.textDim }
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Standort suchen"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Theme.fontSm
                                visible: searchInput.text.length === 0
                            }
                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Theme.fontSm
                                selectionColor: Theme.accentSoft
                                selectedTextColor: Theme.text
                                clip: true
                                onTextChanged: popup.searchQuery = text
                            }
                        }
                    }
                }

                Text {
                    visible: popup.available
                    text: popup.filteredCities.length + " Standorte"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontXs
                }

                Repeater {
                    model: popup.available ? popup.filteredCities : []
                    Rectangle {
                        id: cityRow
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 8
                        color: isActive ? Theme.accentSoft : (cityMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: isActive ? Theme.accent : Theme.borderSubtle
                        border.width: 1
                        readonly property bool isActive: {
                            var loc = String(popup.location).toLowerCase();
                            return loc.indexOf(String(modelData.city).toLowerCase()) !== -1
                                   && loc.indexOf(String(modelData.country).toLowerCase()) !== -1;
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            Icon {
                                name: "globe"
                                size: 12
                                color: cityRow.isActive ? Theme.accent : Theme.textMuted
                            }
                            Text {
                                textFormat: Text.PlainText
                                text: cityRow.modelData.label
                                color: cityRow.isActive ? Theme.accent : Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Theme.fontSm
                                font.weight: cityRow.isActive ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: cityRow.isActive ? "Aktiv" : cityRow.modelData.cityCode.toUpperCase()
                                color: cityRow.isActive ? Theme.accent : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontXs
                            }
                        }
                        MouseArea {
                            id: cityMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !popup.busy
                            onClicked: popup.pickCity(cityRow.modelData)
                        }
                    }
                }
            }
        }

        Rectangle {
            id: footerDivider
            anchors.bottom: footerCol.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.borderSubtle
        }

        ColumnLayout {
            id: footerCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.bottomMargin: 12
            spacing: 4

            Text {
                visible: popup.statusMsg.length > 0
                textFormat: Text.PlainText
                text: popup.statusMsg
                color: popup.statusError ? Theme.danger : Theme.accent
                font.family: Theme.fontSans
                font.pixelSize: Theme.fontXs
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            Text {
                visible: popup.loggedIn
                textFormat: Text.PlainText
                text: popup.expires ? ("Guthaben · " + popup.expires) : (popup.relay ? popup.relay : "Angemeldet")
                color: Theme.textDim
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontXs
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }
}
