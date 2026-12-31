// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Control Center v2 — Raycast-grade card with subpages, MPRIS & DND.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "control"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (visible && popup.pendingSsid.length > 0) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: -1

    property real reveal: 0
    property string page: "main" // "main" | "wifi" | "bluetooth" | "audio"

    // Subpage live models
    property var wifiList: []
    property bool wifiScanning: false
    property string pendingSsid: ""
    property var btList: []
    property var btFoundList: []
    property bool btScanning: false
    property string btStatusMsg: ""
    property var sinkList: []

    onVisibleChanged: {
        if (visible) {
            page = "main";
            pendingSsid = "";
            reveal = 0;
            openAnim.restart();
            shellRoot.refreshStatus();
        }
    }

    onPageChanged: {
        pendingSsid = "";
        if (page === "wifi") refreshWifiList();
        if (page === "bluetooth") refreshBtList();
        if (page === "audio") refreshSinkList();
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

    // --- Subpage data loaders ---
    function refreshWifiList() {
        if (!wifiProc.running) {
            wifiScanning = true;
            wifiList = [];
            wifiProc.running = true;
        }
    }

    function refreshBtList() {
        if (!btProc.running) {
            btList = [];
            btProc.running = true;
        }
    }

    function scanBtDevices() {
        if (btScanProc.running) return;
        btScanning = true;
        btStatusMsg = "";
        btFoundList = [];
        if (!shellRoot.btEnabled) {
            shellRoot.btEnabled = true;
            shellRoot.runCmd("bluetoothctl power on");
        }
        btScanProc.running = true;
    }

    function refreshSinkList() {
        if (!sinkProc.running) {
            sinkList = [];
            sinkProc.running = true;
        }
    }

    Process {
        id: wifiProc
        command: [
            "sh", "-c",
            "LC_ALL=C nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null | awk -F: 'NF>=3 && $2!=\"\" && !seen[$2]++ {print $1 \"|\" $2 \"|\" $3 \"|\" $4}' | head -n 12"
        ]
        property var buf: []
        onStarted: buf = []
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.trim().split("|");
                if (parts.length >= 3) {
                    wifiProc.buf.push({
                        active: parts[0] === "*",
                        ssid: parts[1],
                        signal: parseInt(parts[2], 10) || 0,
                        secured: (parts[3] || "").length > 0 && parts[3] !== "--"
                    });
                }
            }
        }
        onExited: {
            wifiProc.buf.sort(function(a, b) {
                if (a.active !== b.active) return a.active ? -1 : 1;
                return b.signal - a.signal;
            });
            popup.wifiList = wifiProc.buf;
            popup.wifiScanning = false;
        }
    }

    Process {
        id: btProc
        command: [
            "sh", "-c",
            "LC_ALL=C bluetoothctl devices Paired 2>/dev/null | while read -r _ mac name; do " +
            "info=$(LC_ALL=C bluetoothctl info \"$mac\" 2>/dev/null); " +
            "conn=$(printf '%s\\n' \"$info\" | awk '/Connected:/{print $2; exit}'); " +
            "batt=$(printf '%s\\n' \"$info\" | awk -F'[()]' '/Battery Percentage:/{print $2; exit}'); " +
            "echo \"$mac|$name|$conn|${batt:--1}\"; done"
        ]
        property var buf: []
        onStarted: buf = []
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.trim().split("|");
                if (parts.length >= 2 && parts[0].length > 0) {
                    var b = parts.length >= 4 ? parseInt(parts[3], 10) : -1;
                    btProc.buf.push({
                        mac: parts[0],
                        name: parts[1] || parts[0],
                        connected: parts[2] === "yes",
                        battery: isNaN(b) ? -1 : b
                    });
                }
            }
        }
        onExited: popup.btList = btProc.buf
    }

    Process {
        id: btScanProc
        command: [
            "sh", "-c",
            "LC_ALL=C bluetoothctl --timeout 6 scan on >/dev/null 2>&1; " +
            "paired=$(LC_ALL=C bluetoothctl devices Paired 2>/dev/null | awk '{print $2}'); " +
            "LC_ALL=C bluetoothctl devices 2>/dev/null | while read -r _ mac name; do " +
            "echo \"$paired\" | grep -qx \"$mac\" && continue; " +
            "[ -z \"$name\" ] && continue; " +
            "echo \"$mac|$name\"; done | head -n 12"
        ]
        property var buf: []
        onStarted: buf = []
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.trim().split("|");
                if (parts.length >= 2 && parts[0].length > 0) {
                    btScanProc.buf.push({
                        mac: parts[0],
                        name: parts[1]
                    });
                }
            }
        }
        onExited: {
            popup.btFoundList = btScanProc.buf;
            popup.btScanning = false;
            popup.refreshBtList();
        }
    }

    Process {
        id: sinkProc
        command: [
            "sh", "-c",
            "LC_ALL=C wpctl status 2>/dev/null | awk '/Audio/{a=1} a && /Sinks:/{s=1; next} s && /Sources:/{exit} s && /[0-9]+\\./{print}'"
        ]
        property var buf: []
        onStarted: buf = []
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.replace(/[│├└─]/g, " ").trim();
                var isDef = s.indexOf("*") === 0;
                s = s.replace(/^\*\s*/, "");
                var m = s.match(/^([0-9]+)\.\s+(.+?)(?:\s+\[vol:|$)/);
                if (m) {
                    sinkProc.buf.push({ id: m[1], name: m[2].trim(), isDefault: isDef });
                }
            }
        }
        onExited: popup.sinkList = sinkProc.buf
    }

    function profileLabel() {
        if (shellRoot.powerProfile === "power-saver") return "Sparen";
        if (shellRoot.powerProfile === "performance") return "Leistung";
        return "Balance";
    }

    function nextProfile() {
        if (shellRoot.powerProfile === "power-saver") return "balanced";
        if (shellRoot.powerProfile === "balanced") return "performance";
        return "power-saver";
    }

    function netTitle() {
        if (shellRoot.wifiConnected) return "WLAN";
        if (shellRoot.ethConnected) return "LAN";
        return "WLAN";
    }

    function wifiSubtitle() {
        if (shellRoot.wifiConnected) {
            return shellRoot.wifiName.length > 0 ? shellRoot.wifiName : "Verbunden";
        }
        if (shellRoot.ethConnected) {
            return shellRoot.wifiHwPresent ? "Kabel aktiv" : "Kabel aktiv";
        }
        if (!shellRoot.wifiHwPresent) return "Keine Hardware";
        if (!shellRoot.wifiEnabled) return "Ausgeschaltet";
        return "Nicht verbunden";
    }

    function headerTitle() {
        if (page === "wifi") return "WLAN-Netzwerke";
        if (page === "bluetooth") return "Bluetooth-Geräte";
        if (page === "audio") return "Audio-Ausgabe";
        return "Kontrollzentrum";
    }

    // Transparent click-outside backdrop
    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    Item {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Theme.barHeight + Theme.gapPopup
        anchors.rightMargin: Theme.gapOuter
        width: 356
        height: card.height
        opacity: popup.reveal
        scale: 0.97 + 0.03 * popup.reveal
        transformOrigin: Item.TopRight

        Rectangle {
            id: card
            width: parent.width
            height: col.implicitHeight
            radius: Theme.radiusLg
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: col
                width: parent.width
                spacing: 0

                // --- Shared Header ---
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Rectangle {
                            visible: popup.page !== "main"
                            width: 24; height: 24; radius: 12
                            color: backMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "chevron-left"; size: 14; color: Theme.text }
                            MouseArea {
                                id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.page = "main"
                            }
                        }

                        Rectangle {
                            visible: popup.page === "main"
                            width: 8; height: 8; radius: 4; color: Theme.gold
                            Layout.leftMargin: 4
                        }

                        Text {
                            text: popup.headerTitle()
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        // Refresh button on subpages
                        Rectangle {
                            visible: popup.page !== "main"
                            width: 24; height: 24; radius: 12
                            color: refMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (popup.page === "wifi") popup.refreshWifiList();
                                    if (popup.page === "bluetooth") popup.refreshBtList();
                                    if (popup.page === "audio") popup.refreshSinkList();
                                }
                            }
                        }

                        // Battery on main page
                        RowLayout {
                            visible: popup.page === "main" && popup.shellRoot.batteryPercent >= 0
                            spacing: 4
                            Icon {
                                name: popup.shellRoot.batteryCharging ? "battery-charging" : "battery"
                                size: 13
                                color: popup.shellRoot.batteryCharging ? Theme.gold : Theme.textMuted
                            }
                            Text {
                                text: popup.shellRoot.batteryPercent + " %"
                                color: popup.shellRoot.batteryCharging ? Theme.gold : Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }
                        }

                        Rectangle {
                            visible: popup.page === "main"
                            width: 24; height: 24; radius: 12
                            color: gearMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "settings"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: gearMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.togglePopup("settings")
                            }
                        }

                        Rectangle {
                            width: 24; height: 24; radius: 12
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.activePopup = ""
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // ==================== MAIN PAGE ====================
                ColumnLayout {
                    visible: popup.page === "main"
                    Layout.fillWidth: true
                    Layout.margins: 12
                    spacing: 10

                    // 2x2 Bento Quick Toggles (icon toggles, card body opens subpage!)
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 8

                        // Netzwerk (WLAN / LAN)
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 54
                            radius: Theme.radiusMd
                            readonly property bool netActive: popup.shellRoot.wifiConnected || popup.shellRoot.ethConnected
                            color: netActive ? "#21312c" : (wifiCardMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: netActive ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            MouseArea {
                                id: wifiCardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.page = "wifi"
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 9

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: parent.parent.netActive ? Theme.accent : "#26312d"
                                    Icon {
                                        anchors.centerIn: parent
                                        name: popup.shellRoot.wifiConnected
                                              ? "wifi"
                                              : (popup.shellRoot.ethConnected ? "ethernet" : "wifi-off")
                                        size: 14
                                        color: parent.parent.parent.netActive ? Theme.accentText : Theme.textMuted
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!popup.shellRoot.wifiHwPresent) return;
                                            popup.shellRoot.wifiEnabled = !popup.shellRoot.wifiEnabled;
                                            popup.shellRoot.runCmd("nmcli radio wifi " + (popup.shellRoot.wifiEnabled ? "on" : "off"));
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: popup.netTitle(); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    Text { text: popup.wifiSubtitle(); color: parent.parent.parent.netActive ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                }

                                Icon { name: "chevron-right"; size: 12; color: Theme.textDim }
                            }
                        }

                        // Bluetooth
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 54
                            radius: Theme.radiusMd
                            color: popup.shellRoot.btEnabled ? "#21312c" : (btCardMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: popup.shellRoot.btEnabled ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            MouseArea {
                                id: btCardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.page = "bluetooth"
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 9

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: popup.shellRoot.btEnabled ? Theme.accent : "#26312d"
                                    Icon {
                                        anchors.centerIn: parent
                                        name: "bluetooth"
                                        size: 14
                                        color: popup.shellRoot.btEnabled ? Theme.accentText : Theme.textMuted
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            popup.shellRoot.btEnabled = !popup.shellRoot.btEnabled;
                                            popup.shellRoot.runCmd("bluetoothctl power " + (popup.shellRoot.btEnabled ? "on" : "off"));
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: "Bluetooth"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    Text { text: popup.shellRoot.btEnabled ? "Ein" : "Aus"; color: popup.shellRoot.btEnabled ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                }

                                Icon { name: "chevron-right"; size: 12; color: Theme.textDim }
                            }
                        }

                        // Audio
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 54
                            radius: Theme.radiusMd
                            color: popup.shellRoot.volumeMuted ? "#2c1e1d" : (audCardMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: popup.shellRoot.volumeMuted ? "#6e3b37" : Theme.borderSubtle
                            border.width: 1

                            MouseArea {
                                id: audCardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.page = "audio"
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 9

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: popup.shellRoot.volumeMuted ? Theme.danger : Theme.accent
                                    Icon {
                                        anchors.centerIn: parent
                                        name: popup.shellRoot.volumeMuted ? "volume-off" : (popup.shellRoot.volumePercent < 40 ? "volume-low" : "volume")
                                        size: 14
                                        color: Theme.accentText
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            popup.shellRoot.volumeMuted = !popup.shellRoot.volumeMuted;
                                            popup.shellRoot.runCmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle");
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: "Audio"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    Text { text: popup.shellRoot.volumeMuted ? "Stumm" : (popup.shellRoot.volumePercent + " %"); color: popup.shellRoot.volumeMuted ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                }

                                Icon { name: "chevron-right"; size: 12; color: Theme.textDim }
                            }
                        }

                        // Energieprofil
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 54
                            radius: Theme.radiusMd
                            color: popup.shellRoot.powerProfile === "performance" ? "#2a2419" : (profMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: popup.shellRoot.powerProfile === "performance" ? "#6e5a36" : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 9

                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: popup.shellRoot.powerProfile === "performance" ? Theme.gold : "#26312d"
                                    Icon {
                                        anchors.centerIn: parent
                                        name: popup.shellRoot.powerProfile === "performance" ? "bolt" : (popup.shellRoot.powerProfile === "power-saver" ? "leaf" : "gauge")
                                        size: 14
                                        color: popup.shellRoot.powerProfile === "performance" ? Theme.accentText : Theme.textMuted
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: "Energie"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold }
                                    Text { text: popup.profileLabel(); color: popup.shellRoot.powerProfile === "performance" ? Theme.gold : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                }
                            }

                            MouseArea {
                                id: profMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var next = popup.nextProfile();
                                    popup.shellRoot.powerProfile = next;
                                    popup.shellRoot.runCmd("powerprofilesctl set " + next);
                                }
                            }
                        }
                    }

                    // Quick tools strip: DND · Mikrofon · Screenshot
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: Theme.radiusMd
                            color: popup.shellRoot.dndEnabled ? "#2a2419" : (dndMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: popup.shellRoot.dndEnabled ? "#6e5a36" : Theme.borderSubtle
                            border.width: 1
                            RowLayout {
                                anchors.centerIn: parent; spacing: 6
                                Icon { name: popup.shellRoot.dndEnabled ? "bell-off" : "bell"; size: 13; color: popup.shellRoot.dndEnabled ? Theme.gold : Theme.textMuted }
                                Text { text: "Nicht stören"; color: popup.shellRoot.dndEnabled ? Theme.gold : Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                            }
                            MouseArea {
                                id: dndMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.dndEnabled = !popup.shellRoot.dndEnabled
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: Theme.radiusMd
                            color: popup.shellRoot.micMuted ? "#2c1e1d" : (micMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: popup.shellRoot.micMuted ? "#6e3b37" : Theme.borderSubtle
                            border.width: 1
                            RowLayout {
                                anchors.centerIn: parent; spacing: 6
                                Icon { name: popup.shellRoot.micMuted ? "mic-off" : "mic"; size: 13; color: popup.shellRoot.micMuted ? Theme.danger : Theme.textMuted }
                                Text { text: popup.shellRoot.micMuted ? "Mic aus" : "Mikrofon"; color: popup.shellRoot.micMuted ? Theme.danger : Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                            }
                            MouseArea {
                                id: micMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.shellRoot.micMuted = !popup.shellRoot.micMuted;
                                    popup.shellRoot.runCmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle");
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 38
                            implicitHeight: 34
                            radius: Theme.radiusMd
                            color: shotMa.containsMouse ? "#1e2724" : Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1
                            Icon { anchors.centerIn: parent; name: "camera"; size: 14; color: Theme.textMuted }
                            MouseArea {
                                id: shotMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.shellRoot.activePopup = "";
                                    popup.shellRoot.runCmd("sleep 0.25 && grim -g \"$(slurp)\" - | wl-copy");
                                }
                            }
                        }
                    }

                    // Sliders card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: sliderCol.implicitHeight + 22
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            id: sliderCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 11
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    Icon { name: popup.shellRoot.volumeMuted ? "volume-off" : "volume"; size: 12; color: Theme.textMuted }
                                    Text { text: "Lautstärke"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true }
                                    Text { text: popup.shellRoot.volumeMuted ? "AUS" : (popup.shellRoot.volumePercent + "%"); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                }
                                Item {
                                    Layout.fillWidth: true; height: 6
                                    Rectangle {
                                        anchors.fill: parent; radius: 3; color: "#25312d"
                                        Rectangle {
                                            height: parent.height
                                            width: Math.max(6, parent.width * (popup.shellRoot.volumePercent / 100.0))
                                            radius: 3
                                            color: popup.shellRoot.volumeMuted ? Theme.textDim : Theme.accent
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; anchors.topMargin: -6; anchors.bottomMargin: -6; cursorShape: Qt.PointingHandCursor
                                        function setFromX(x) {
                                            var pct = Math.max(0, Math.min(100, Math.round((x / width) * 100)));
                                            popup.shellRoot.volumePercent = pct;
                                            popup.shellRoot.runCmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ " + (pct / 100.0).toFixed(2));
                                        }
                                        onClicked: function(m) { setFromX(m.x); }
                                        onPositionChanged: function(m) { if (pressed) setFromX(m.x); }
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    Icon { name: "sun"; size: 12; color: Theme.gold }
                                    Text { text: "Helligkeit"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium; Layout.fillWidth: true }
                                    Text { text: popup.shellRoot.brightnessPercent + "%"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                }
                                Item {
                                    Layout.fillWidth: true; height: 6
                                    Rectangle {
                                        anchors.fill: parent; radius: 3; color: "#25312d"
                                        Rectangle {
                                            height: parent.height
                                            width: Math.max(6, parent.width * (popup.shellRoot.brightnessPercent / 100.0))
                                            radius: 3
                                            color: Theme.gold
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; anchors.topMargin: -6; anchors.bottomMargin: -6; cursorShape: Qt.PointingHandCursor
                                        function setFromX(x) {
                                            var pct = Math.max(5, Math.min(100, Math.round((x / width) * 100)));
                                            popup.shellRoot.brightnessPercent = pct;
                                            popup.shellRoot.runCmd("/usr/bin/ursaos-brightness set " + pct);
                                        }
                                        onClicked: function(m) { setFromX(m.x); }
                                        onPositionChanged: function(m) { if (pressed) setFromX(m.x); }
                                    }
                                }
                            }
                        }
                    }

                    // Nachtlicht (hyprsunset) quick toggle
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: Theme.radiusMd
                        color: popup.shellRoot.nightlightEnabled ? Theme.accentSoft : (nlMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: popup.shellRoot.nightlightEnabled ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Icon {
                                name: "moon"
                                size: 13
                                color: popup.shellRoot.nightlightEnabled ? Theme.gold : Theme.textMuted
                            }
                            Text {
                                text: "Nachtlicht"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.Medium
                                Layout.fillWidth: true
                            }
                            Text {
                                text: popup.shellRoot.nightlightEnabled ? (popup.shellRoot.nightlightTemp + " K") : "Aus"
                                color: popup.shellRoot.nightlightEnabled ? Theme.accent : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }

                        MouseArea {
                            id: nlMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var next = !popup.shellRoot.nightlightEnabled;
                                popup.shellRoot.nightlightEnabled = next;
                                popup.shellRoot.runCmd("/usr/bin/ursaos-nightlight " + (next ? ("on " + popup.shellRoot.nightlightTemp) : "off"));
                            }
                        }
                    }

                    // Now Playing (MPRIS — auto-shown when a player like BearWave/Firefox runs)
                    Rectangle {
                        visible: popup.shellRoot.mediaActive
                        Layout.fillWidth: true
                        implicitHeight: 58
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Rectangle {
                                width: 34; height: 34; radius: 9
                                color: "#21312c"
                                Icon { anchors.centerIn: parent; name: "music"; size: 15; color: Theme.accent }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Text {
                                    text: popup.shellRoot.mediaTitle.length > 0 ? popup.shellRoot.mediaTitle : "Wiedergabe"
                                    color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: Font.DemiBold
                                    elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Text {
                                    text: popup.shellRoot.mediaArtist.length > 0 ? popup.shellRoot.mediaArtist : (popup.shellRoot.mediaPlaying ? "Läuft" : "Pausiert")
                                    color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    elide: Text.ElideRight; Layout.fillWidth: true
                                }
                            }

                            RowLayout {
                                spacing: 4
                                Rectangle {
                                    width: 24; height: 24; radius: 12
                                    color: prevTrackMa.containsMouse ? Theme.surfaceHover : "transparent"
                                    Icon { anchors.centerIn: parent; name: "skip-back"; size: 12; color: Theme.textMuted }
                                    MouseArea { id: prevTrackMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.shellRoot.runCmd("playerctl previous") }
                                }
                                Rectangle {
                                    width: 28; height: 28; radius: 14
                                    color: Theme.accent
                                    Icon { anchors.centerIn: parent; name: popup.shellRoot.mediaPlaying ? "pause" : "play"; size: 12; color: Theme.accentText }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: popup.shellRoot.runCmd("playerctl play-pause") }
                                }
                                Rectangle {
                                    width: 24; height: 24; radius: 12
                                    color: nextTrackMa.containsMouse ? Theme.surfaceHover : "transparent"
                                    Icon { anchors.centerIn: parent; name: "skip-forward"; size: 12; color: Theme.textMuted }
                                    MouseArea { id: nextTrackMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.shellRoot.runCmd("playerctl next") }
                                }
                            }
                        }
                    }
                }

                // ==================== WIFI SUBPAGE ====================
                ColumnLayout {
                    visible: popup.page === "wifi"
                    Layout.fillWidth: true
                    Layout.margins: 12
                    spacing: 8

                    Text {
                        visible: popup.shellRoot.ethConnected
                        text: "Kabelverbindung aktiv (" + popup.shellRoot.ethName + ")"
                        color: Theme.accent
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        Layout.leftMargin: 4
                    }

                    Text {
                        visible: popup.wifiScanning
                        text: "Suche nach WLAN-Netzwerken …"
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                        Layout.margins: 6
                    }

                    Text {
                        visible: !popup.wifiScanning && popup.wifiList.length === 0
                        text: popup.shellRoot.wifiHwPresent ? "Keine Netzwerke gefunden" : "Keine WLAN-Hardware verfügbar"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                        Layout.margins: 6
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(280, Math.max(0, popup.wifiList.length * 42))
                        clip: true
                        spacing: 4
                        model: popup.wifiList

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            height: 38
                            radius: 9
                            color: modelData.active ? "#21312c" : (wRowMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: modelData.active ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Icon { name: "wifi"; size: 13; color: parent.parent.modelData.active ? Theme.accent : Theme.textMuted }
                                Text {
                                    text: parent.parent.modelData.ssid
                                    color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: parent.parent.modelData.active ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Icon { visible: parent.parent.modelData.secured; name: "lock"; size: 11; color: Theme.textDim }
                                Text {
                                    text: parent.parent.modelData.active ? "Aktiv" : (parent.parent.modelData.signal + "%")
                                    color: parent.parent.modelData.active ? Theme.accent : Theme.textMuted
                                    font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                            }

                            MouseArea {
                                id: wRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.active) {
                                        popup.shellRoot.runCmd("nmcli device disconnect wlan0");
                                        wifiDelayRefresh.restart();
                                    } else if (modelData.secured) {
                                        popup.pendingSsid = modelData.ssid;
                                        wifiPwInput.text = "";
                                        wifiPwInput.forceActiveFocus();
                                    } else {
                                        popup.shellRoot.runCmd("nmcli device wifi connect " + JSON.stringify(modelData.ssid));
                                        wifiDelayRefresh.restart();
                                    }
                                }
                            }
                        }
                    }

                    // Inline Wi-Fi password box
                    Rectangle {
                        visible: popup.pendingSsid.length > 0
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.accent
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 9; spacing: 6
                            Text {
                                text: "Passwort für „" + popup.pendingSsid + "“"
                                color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                TextInput {
                                    id: wifiPwInput
                                    Layout.fillWidth: true
                                    echoMode: TextInput.Password
                                    color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    onAccepted: {
                                        if (text.length > 0) {
                                            popup.shellRoot.runCmd("nmcli device wifi connect " + JSON.stringify(popup.pendingSsid) + " password " + JSON.stringify(text));
                                            popup.pendingSsid = "";
                                            wifiDelayRefresh.restart();
                                        }
                                    }
                                }
                                Rectangle {
                                    height: 24; width: 68; radius: Theme.radiusSm; color: Theme.accent
                                    Text { anchors.centerIn: parent; text: "Verbinden"; color: Theme.accentText; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Bold }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (wifiPwInput.text.length > 0) {
                                                popup.shellRoot.runCmd("nmcli device wifi connect " + JSON.stringify(popup.pendingSsid) + " password " + JSON.stringify(wifiPwInput.text));
                                                popup.pendingSsid = "";
                                                wifiDelayRefresh.restart();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Timer { id: wifiDelayRefresh; interval: 1800; onTriggered: { popup.shellRoot.refreshStatus(); popup.refreshWifiList(); } }
                }

                // ==================== BLUETOOTH SUBPAGE ====================
                ColumnLayout {
                    visible: popup.page === "bluetooth"
                    Layout.fillWidth: true
                    Layout.margins: 12
                    spacing: 8

                    // Header row: Gekoppelt + "Gerät hinzufügen" scan button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Gekoppelt"
                            color: "#72847e"
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
                        }

                        Rectangle {
                            height: 24
                            width: addBtRow.implicitWidth + 16
                            radius: Theme.radiusSm
                            color: popup.btScanning ? "#21312c" : (addBtMa.containsMouse ? "#222f2b" : Theme.surface)
                            border.color: popup.btScanning ? Theme.accent : Theme.border
                            border.width: 1

                            RowLayout {
                                id: addBtRow
                                anchors.centerIn: parent
                                spacing: 5
                                Icon { name: "refresh"; size: 11; color: popup.btScanning ? Theme.accent : Theme.textMuted }
                                Text {
                                    text: popup.btScanning ? "Suche …" : "Gerät hinzufügen"
                                    color: popup.btScanning ? Theme.accent : Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: addBtMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.scanBtDevices()
                            }
                        }
                    }

                    Text {
                        visible: popup.btList.length === 0
                        text: "Keine gekoppelten Geräte"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                        Layout.leftMargin: 4
                    }

                    Repeater {
                        model: popup.btList
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 9
                            color: modelData.connected ? "#21312c" : (btRowMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: modelData.connected ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            MouseArea {
                                id: btRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var action = modelData.connected ? "disconnect" : "connect";
                                    popup.shellRoot.runCmd("bluetoothctl " + action + " " + modelData.mac);
                                    btDelayRefresh.restart();
                                }
                            }

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                Icon { name: "bluetooth"; size: 13; color: parent.parent.modelData.connected ? Theme.accent : Theme.textMuted }
                                Text { text: parent.parent.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                Rectangle {
                                    visible: parent.parent.modelData.connected && parent.parent.modelData.battery >= 0
                                    Layout.preferredHeight: 18
                                    Layout.preferredWidth: btBattTxt.implicitWidth + 10
                                    radius: 9
                                    color: Theme.bg
                                    border.color: parent.parent.modelData.battery < 20 ? Theme.danger : (parent.parent.modelData.battery < 40 ? Theme.gold : Theme.borderSubtle)
                                    border.width: 1
                                    Text {
                                        id: btBattTxt
                                        anchors.centerIn: parent
                                        text: parent.parent.parent.parent.modelData.battery + "%"
                                        color: parent.parent.parent.parent.modelData.battery < 20 ? Theme.danger : (parent.parent.parent.parent.modelData.battery < 40 ? Theme.gold : Theme.textMuted)
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    }
                                }
                                Text {
                                    text: parent.parent.modelData.connected ? "Verbunden" : "Verbinden"
                                    color: parent.parent.modelData.connected ? Theme.accent : Theme.textMuted
                                    font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                                Rectangle {
                                    width: 20; height: 20; radius: Theme.radiusSm
                                    color: btRmMa.containsMouse ? Theme.dangerSoft : "transparent"
                                    Icon { anchors.centerIn: parent; name: "close"; size: 11; color: btRmMa.containsMouse ? Theme.danger : Theme.textDim }
                                    MouseArea {
                                        id: btRmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            popup.shellRoot.runCmd("bluetoothctl remove " + parent.parent.parent.modelData.mac);
                                            btDelayRefresh.restart();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Status feedback
                    Text {
                        visible: popup.btStatusMsg.length > 0
                        text: popup.btStatusMsg
                        color: Theme.accent
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        Layout.leftMargin: 4
                    }

                    // Discovered unpaired devices section
                    Rectangle {
                        visible: popup.btScanning || popup.btFoundList.length > 0
                        Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle; Layout.topMargin: 2
                    }

                    Text {
                        visible: popup.btScanning || popup.btFoundList.length > 0
                        text: popup.btScanning ? "Suche nach Bluetooth-Geräten (6 s) …" : "Verfügbare Geräte"
                        color: "#72847e"
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                        Layout.leftMargin: 4
                    }

                    ListView {
                        visible: popup.btFoundList.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(180, popup.btFoundList.length * 42)
                        clip: true
                        spacing: 4
                        model: popup.btFoundList

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            height: 38
                            radius: 9
                            color: btPairMa.containsMouse ? "#1e2724" : Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Icon { name: "bluetooth"; size: 13; color: Theme.gold }
                                Text {
                                    text: parent.parent.modelData.name
                                    color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Text {
                                    text: "Koppeln"
                                    color: Theme.accent
                                    font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: btPairMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.btStatusMsg = "Kopple „" + modelData.name + "“ …";
                                    popup.shellRoot.runCmd(
                                        "/usr/bin/ursaos-bt-pair " + modelData.mac
                                    );
                                    btDelayRefresh.restart();
                                }
                            }
                        }
                    }

                    Timer { id: btDelayRefresh; interval: 2600; onTriggered: { popup.btStatusMsg = ""; popup.refreshBtList(); } }
                }

                // ==================== AUDIO SUBPAGE ====================
                ColumnLayout {
                    visible: popup.page === "audio"
                    Layout.fillWidth: true
                    Layout.margins: 12
                    spacing: 8

                    Text {
                        text: "Ausgabegeräte"
                        color: "#72847e"
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        font.weight: Font.DemiBold
                        Layout.leftMargin: 4
                    }

                    Repeater {
                        model: popup.sinkList
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 9
                            color: modelData.isDefault ? "#21312c" : (sRowMa.containsMouse ? "#1e2724" : Theme.surface)
                            border.color: modelData.isDefault ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Icon { name: "volume"; size: 13; color: parent.parent.modelData.isDefault ? Theme.accent : Theme.textMuted }
                                Text { text: parent.parent.modelData.name; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                Text {
                                    visible: parent.parent.modelData.isDefault
                                    text: "Aktiv"
                                    color: Theme.accent
                                    font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                            }

                            MouseArea {
                                id: sRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.shellRoot.runCmd("ursaos-audio-default " + modelData.id);
                                    sinkDelayRefresh.restart();
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle; Layout.topMargin: 4 }

                    // Microphone toggle row
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 9
                        color: popup.shellRoot.micMuted ? "#2c1e1d" : Theme.surface
                        border.color: popup.shellRoot.micMuted ? "#6e3b37" : Theme.borderSubtle
                        border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                            Icon { name: popup.shellRoot.micMuted ? "mic-off" : "mic"; size: 13; color: popup.shellRoot.micMuted ? Theme.danger : Theme.textMuted }
                            Text { text: "Mikrofon"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); Layout.fillWidth: true }
                            Text {
                                text: popup.shellRoot.micMuted ? "Stumm" : (popup.shellRoot.micPercent + " %")
                                color: popup.shellRoot.micMuted ? Theme.danger : Theme.textMuted
                                font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                popup.shellRoot.micMuted = !popup.shellRoot.micMuted;
                                popup.shellRoot.runCmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle");
                            }
                        }
                    }

                    Timer { id: sinkDelayRefresh; interval: 400; onTriggered: popup.refreshSinkList() }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // --- Shared Power Footer ---
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6

                        Repeater {
                            model: [
                                { icon: "lock",   label: "Sperren",  cmd: "lock",                                       danger: false },
                                { icon: "logout", label: "Abmelden", cmd: "hyprctl dispatch 'hl.dsp.exit()'",           danger: false },
                                { icon: "reboot", label: "Neustart", cmd: "systemctl reboot || systemctl reboot -i",    danger: false },
                                { icon: "power",  label: "Aus",      cmd: "systemctl poweroff || systemctl poweroff -i", danger: true }
                            ]

                            Rectangle {
                                id: pwBtn
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: Theme.radiusSm
                                color: pwMa.containsMouse
                                       ? (modelData.danger ? Theme.dangerSoft : Theme.surfaceHover)
                                       : "transparent"

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Icon {
                                        name: pwBtn.modelData.icon
                                        size: 12
                                        color: pwBtn.modelData.danger && pwMa.containsMouse ? Theme.danger : Theme.textMuted
                                    }
                                    Text {
                                        text: pwBtn.modelData.label
                                        color: pwBtn.modelData.danger && pwMa.containsMouse ? Theme.danger : Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: pwMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var c = pwBtn.modelData.cmd;
                                        popup.shellRoot.activePopup = "";
                                        if (c === "lock") {
                                            popup.shellRoot.locked = true;
                                        } else {
                                            Quickshell.execDetached(["sh", "-c", c]);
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
}
