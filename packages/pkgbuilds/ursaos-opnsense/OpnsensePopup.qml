// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga optional OPNsense firewall status board (package: ursaos-opnsense).
// Inspired by CyberZenSec/omarchy-opnsense (MIT).
// Single-view status board aligned with OPNsense 26.x APIs.
// Existing config shows summary + "Verbindung ändern" instead of an empty form.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "file:///usr/share/ursaos/shell"

PanelWindow {
    id: popup
    required property var shellRoot
    required property var theme

    visible: shellRoot.activePopup === "opnsense"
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
    property bool showSetup: false
    property bool editingConfig: false
    property bool busy: false
    property bool configured: false
    property bool reachable: false
    property bool insecureHttp: false
    property string fwState: "unconfigured"
    property string fwHost: ""
    property string fwHostname: ""
    property string fwFingerprint: ""
    property string fwUptime: "—"
    property string fwCpu: "—"
    property string fwMem: "—"
    property string fwVersion: ""
    property string fwLatest: ""
    property bool fwUpdate: false
    property string wanIp: "—"
    property string rxRate: "0 B/s"
    property string txRate: "0 B/s"
    property int ifacesUp: -1
    property int ifacesTotal: -1
    property string devicesText: "—"
    property string rulesText: "—"
    property string statesText: "—"
    property string statesLimit: ""
    property var gateways: []
    property int logBlocked: 0
    property int logPassed: 0
    property var logEntries: []
    property string statusMsg: ""
    property bool statusError: false

    // Setup drafts
    property string draftHost: ""
    property string draftFp: ""
    property string draftKey: ""
    property string draftSecret: ""

    function ctlScript() { return "/usr/share/ursaos/opnsense/opnsense-ctl.py"; }

    function setStatus(msg, isErr) {
        popup.statusMsg = msg;
        popup.statusError = Boolean(isErr);
        statusClearTimer.restart();
    }

    function stateLabel() {
        if (!popup.configured) return "Nicht eingerichtet";
        if (popup.fwState === "ok") return popup.fwHostname ? popup.fwHostname : "Online";
        if (popup.fwState === "warning") return "Gateway-Warnung";
        if (popup.fwState === "auth_error") return "API-Zugriff verweigert";
        if (popup.fwState === "error") return "TLS-/API-Fehler";
        return "Nicht erreichbar";
    }

    function ifacesText() {
        return (popup.ifacesUp >= 0 && popup.ifacesTotal >= 0) ? (popup.ifacesUp + " / " + popup.ifacesTotal) : "—";
    }

    function statesReadout() {
        if (popup.statesText === "—") return "—";
        return popup.statesLimit.length > 0 ? (popup.statesText + " / " + popup.statesLimit) : popup.statesText;
    }

    function refreshStatus() {
        if (!statusProc.running) statusProc.running = true;
    }

    function refreshLog() {
        if (!popup.configured || logProc.running) return;
        logProc.running = true;
    }

    function probeHost() {
        if (!popup.draftHost.trim() || popup.busy) return;
        popup.busy = true;
        popup.setStatus("Prüfe Host / Zertifikat …", false);
        probeProc.command = ["python3", popup.ctlScript(), "probe", popup.draftHost.trim()];
        probeProc.running = true;
    }

    function saveConfig() {
        if (popup.busy) return;
        popup.busy = true;
        popup.setStatus("Speichere Verbindung …", false);
        actionProc.command = [
            "python3", popup.ctlScript(), "configure",
            popup.draftHost.trim(), popup.draftFp.trim(),
            popup.draftKey.trim(), popup.draftSecret.trim()
        ];
        actionProc.running = true;
    }

    function clearConfig() {
        if (popup.busy) return;
        popup.busy = true;
        actionProc.command = ["python3", popup.ctlScript(), "clear"];
        actionProc.running = true;
    }

    function copyIp() {
        if (!popup.wanIp || popup.wanIp === "—") return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", popup.wanIp]);
        popup.setStatus("WAN-IP kopiert: " + popup.wanIp, false);
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            editingConfig = false;
            openAnim.restart();
            refreshStatus();
            if (configured) refreshLog();
            Qt.callLater(function() { keyScope.forceActiveFocus(); });
        }
    }

    Component.onCompleted: {
        if (visible) {
            reveal = 1;
            refreshStatus();
            refreshLog();
            Qt.callLater(function() { keyScope.forceActiveFocus(); });
        }
    }

    Timer {
        id: statusTimer
        interval: 3000
        running: popup.visible && popup.configured && !popup.showSetup
        repeat: true
        onTriggered: popup.refreshStatus()
    }

    Timer {
        id: logTimer
        interval: 6000
        running: popup.visible && popup.configured && !popup.showSetup
        repeat: true
        onTriggered: popup.refreshLog()
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        repeat: false
        onTriggered: popup.statusMsg = ""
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

    Process {
        id: statusProc
        command: ["python3", popup.ctlScript(), "status"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    popup.configured = Boolean(d.configured);
                    popup.reachable = Boolean(d.reachable);
                    popup.insecureHttp = Boolean(d.insecureHttp);
                    popup.fwState = String(d.state || "unconfigured");
                    popup.fwHost = String(d.host || "");
                    popup.fwHostname = String(d.hostname || "");
                    popup.fwFingerprint = String(d.fingerprint || "");
                    popup.fwUptime = String(d.uptime || "—");
                    popup.fwCpu = String(d.cpu || "—");
                    popup.fwMem = String(d.mem || "—");
                    popup.fwVersion = String(d.firmware || "");
                    popup.fwLatest = String(d.firmwareLatest || "");
                    popup.fwUpdate = Boolean(d.updateAvailable);
                    popup.wanIp = String(d.wanIp || "—");
                    popup.rxRate = String(d.rxRate || "0 B/s");
                    popup.txRate = String(d.txRate || "0 B/s");
                    popup.ifacesUp = (d.ifacesUp !== undefined) ? Number(d.ifacesUp) : -1;
                    popup.ifacesTotal = (d.ifacesTotal !== undefined) ? Number(d.ifacesTotal) : -1;
                    popup.devicesText = String(d.devices || "—");
                    popup.rulesText = String(d.rules || "—");
                    popup.statesText = String(d.states || "—");
                    popup.statesLimit = String(d.statesLimit || "");
                    popup.gateways = Array.isArray(d.gateways) ? d.gateways : [];
                    popup.shellRoot.opnsenseState = popup.fwState;
                    if (!popup.configured) {
                        popup.showSetup = true;
                        popup.editingConfig = true;
                    }
                    if (d.error) popup.setStatus(String(d.error), true);
                } catch (e) {}
            }
        }
    }

    Process {
        id: logProc
        command: ["python3", popup.ctlScript(), "log"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (!d) return;
                    popup.logBlocked = Number(d.blocked || 0);
                    popup.logPassed = Number(d.passed || 0);
                    popup.logEntries = Array.isArray(d.entries) ? d.entries : [];
                } catch (e) {}
            }
        }
    }

    Process {
        id: probeProc
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (d && d.ok) {
                        if (d.scheme === "http") {
                            popup.draftFp = "";
                            popup.setStatus("HTTP-Verbindung (kein TLS-Pinning).", false);
                        } else {
                            popup.draftFp = String(d.fingerprint || "");
                            popup.setStatus("Zertifikats-Fingerprint geladen.", false);
                        }
                    } else if (d) {
                        popup.setStatus(d.error || "Probe fehlgeschlagen.", true);
                    }
                } catch (e) {}
            }
        }
        onExited: popup.busy = false
    }

    Process {
        id: actionProc
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var d = JSON.parse(line);
                    if (d && d.ok) {
                        popup.draftSecret = "";
                        popup.editingConfig = false;
                        popup.showSetup = false;
                        popup.setStatus("Gespeichert.", false);
                        popup.refreshStatus();
                        popup.refreshLog();
                    } else if (d) {
                        popup.setStatus(d.error || "Fehler.", true);
                    }
                } catch (e) {}
            }
        }
        onExited: popup.busy = false
    }

    // Click outside to close
    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    Item {
        id: keyScope
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (popup.showSetup && popup.configured) {
                popup.showSetup = false;
                popup.editingConfig = false;
            } else {
                popup.shellRoot.activePopup = "";
            }
        }
    }

    Rectangle {
        id: card
        readonly property real maxH: Math.max(320, popup.height - popup.theme.barHeight - popup.theme.gapPopup - 16)
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: popup.theme.barHeight + popup.theme.gapPopup
        anchors.rightMargin: 14
        width: 420
        height: Math.min(headerBar.height + 1 + bodyFlick.contentHeight + (popup.statusMsg.length > 0 ? 30 : 0), maxH)
        radius: 16
        color: popup.theme.bgGlass
        border.color: popup.theme.border
        border.width: 1
        clip: true
        opacity: popup.reveal
        transform: Translate { y: (1 - popup.reveal) * -8 }

        MouseArea { anchors.fill: parent }

        // Compact single-row status header
        Item {
            id: headerBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 54

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 9
                    color: popup.fwState === "ok" ? popup.theme.accentSoft : popup.theme.surface
                    border.color: popup.fwState === "ok"
                                  ? popup.theme.accent
                                  : (popup.fwState === "warning" ? popup.theme.gold : popup.theme.border)
                    border.width: 1
                    Icon {
                        anchors.centerIn: parent
                        name: "firewall"
                        size: 16
                        color: popup.fwState === "ok"
                               ? popup.theme.accent
                               : (popup.fwState === "warning" ? popup.theme.gold : popup.theme.textMuted)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: "OPNsense"
                        color: popup.theme.text
                        font.family: popup.theme.fontSans
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    RowLayout {
                        spacing: 5
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            color: popup.fwState === "ok"
                                   ? popup.theme.accent
                                   : (popup.fwState === "warning" ? popup.theme.gold : popup.theme.textDim)
                        }
                        Text {
                            text: popup.stateLabel()
                            color: popup.theme.textMuted
                            font.family: popup.theme.fontMono
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    visible: popup.configured && !popup.showSetup
                    width: 26; height: 26; radius: 8
                    color: refMa.containsMouse ? popup.theme.surfaceHover : "transparent"
                    Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: popup.theme.textMuted }
                    MouseArea {
                        id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { popup.refreshStatus(); popup.refreshLog(); }
                    }
                }

                Rectangle {
                    visible: popup.fwHost.length > 0 && !popup.showSetup
                    width: 26; height: 26; radius: 8
                    color: webMa.containsMouse ? popup.theme.surfaceHover : "transparent"
                    Icon { anchors.centerIn: parent; name: "globe"; size: 13; color: popup.theme.textMuted }
                    MouseArea {
                        id: webMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["xdg-open", popup.fwHost])
                    }
                }

                Rectangle {
                    width: 26; height: 26; radius: 8
                    color: popup.showSetup ? popup.theme.surfaceActive : (cfgMa.containsMouse ? popup.theme.surfaceHover : "transparent")
                    Icon {
                        anchors.centerIn: parent
                        name: popup.showSetup && popup.configured ? "chevron-left" : "settings"
                        size: 13
                        color: popup.showSetup ? popup.theme.accent : popup.theme.textMuted
                    }
                    MouseArea {
                        id: cfgMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.showSetup = !popup.showSetup;
                            if (!popup.showSetup) popup.editingConfig = false;
                            bodyFlick.contentY = 0;
                        }
                    }
                }
            }
        }

        Rectangle {
            id: topDiv
            anchors.top: headerBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: popup.theme.borderSubtle
        }

        Flickable {
            id: bodyFlick
            anchors.top: topDiv.bottom
            anchors.bottom: statusFooter.top
            anchors.left: parent.left
            anchors.right: parent.right
            clip: true
            interactive: true
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: (popup.showSetup ? setupCol.implicitHeight : boardCol.implicitHeight) + 28

            // === MAIN VIEW: Unified Firewall Status Board ===
            ColumnLayout {
                id: boardCol
                visible: !popup.showSetup
                width: bodyFlick.width - 28
                x: 14
                y: 14
                spacing: 10

                // 1. WAN IP + Live Bandwidth
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 54
                    radius: 10
                    color: popup.theme.surface
                    border.color: popup.theme.borderSubtle
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: "WAN-ADRESSE"; color: popup.theme.textDim; font.family: popup.theme.fontMono; font.pixelSize: 8; font.letterSpacing: 0.6 }
                            RowLayout {
                                spacing: 5
                                Text { text: popup.wanIp; color: popup.theme.text; font.family: popup.theme.fontMono; font.pixelSize: 13; font.weight: Font.DemiBold }
                                Icon { visible: popup.wanIp !== "—"; name: "copy"; size: 11; color: popup.theme.textDim }
                            }
                        }

                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 30; color: popup.theme.borderSubtle }

                        ColumnLayout {
                            spacing: 2
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            Text { Layout.alignment: Qt.AlignRight; text: "↓ " + popup.rxRate; color: popup.theme.accent; font.family: popup.theme.fontMono; font.pixelSize: 11; font.weight: Font.DemiBold }
                            Text { Layout.alignment: Qt.AlignRight; text: "↑ " + popup.txRate; color: popup.theme.textMuted; font.family: popup.theme.fontMono; font.pixelSize: 11 }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: popup.wanIp !== "—" ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: popup.copyIp()
                    }
                }

                // 2. Full system metrics (2 compact rows)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: metricsGrid.implicitHeight + 16
                    radius: 10
                    color: popup.theme.surface
                    border.color: popup.theme.borderSubtle
                    border.width: 1

                    GridLayout {
                        id: metricsGrid
                        anchors.fill: parent
                        anchors.margins: 8
                        columns: 4
                        rowSpacing: 8
                        columnSpacing: 6

                        Repeater {
                            model: [
                                { label: "CPU",        val: popup.fwCpu },
                                { label: "RAM",        val: popup.fwMem },
                                { label: "UPTIME",     val: popup.fwUptime },
                                { label: "INTERFACES", val: popup.ifacesText() },
                                { label: "GERÄTE",     val: popup.devicesText },
                                { label: "REGELN",     val: popup.rulesText },
                                { label: "STATES",     val: popup.statesReadout() },
                                { label: "FIRMWARE",   val: popup.fwVersion.length > 0 ? popup.fwVersion : "—" }
                            ]
                            ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 1
                                Text { Layout.alignment: Qt.AlignHCenter; text: modelData.label; color: popup.theme.textDim; font.family: popup.theme.fontMono; font.pixelSize: 8; font.letterSpacing: 0.4 }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.val
                                    color: (modelData.label === "FIRMWARE" && popup.fwUpdate) ? popup.theme.gold : popup.theme.text
                                    font.family: popup.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                // 3. Gateways
                ColumnLayout {
                    visible: popup.gateways.length > 0
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: "GATEWAYS"; color: popup.theme.textDim; font.family: popup.theme.fontMono; font.pixelSize: 8; font.letterSpacing: 0.6 }

                    Repeater {
                        model: popup.gateways
                        Rectangle {
                            id: gwRow
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 7
                            color: popup.theme.surface
                            border.color: popup.theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8
                                Rectangle { width: 6; height: 6; radius: 3; color: gwRow.modelData.healthy ? popup.theme.accent : popup.theme.danger }
                                Text { Layout.fillWidth: true; text: gwRow.modelData.name; color: popup.theme.text; font.family: popup.theme.fontSans; font.pixelSize: 11 }
                                Text {
                                    readonly property string d: {
                                        var v = String(gwRow.modelData.delay || "").trim();
                                        return (v === "~" || v === "-") ? "" : v;
                                    }
                                    readonly property string l: {
                                        var v = String(gwRow.modelData.loss || "").trim();
                                        return (v === "~" || v === "-") ? "" : v;
                                    }
                                    visible: d.length > 0 || l.length > 0
                                    text: (d.length > 0 && l.length > 0) ? (d + " · " + l) : (d.length > 0 ? d : l)
                                    color: popup.theme.textDim
                                    font.family: popup.theme.fontMono
                                    font.pixelSize: 9
                                }
                                Text {
                                    text: String(gwRow.modelData.status || (gwRow.modelData.healthy ? "up" : "down"))
                                    color: gwRow.modelData.healthy ? popup.theme.accent : popup.theme.danger
                                    font.family: popup.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                }

                // Subtle firmware update / HTTP notices
                Rectangle {
                    visible: popup.fwUpdate
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 8
                    color: popup.theme.goldSoft
                    border.color: popup.theme.gold
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "Firmware: " + popup.fwVersion + " → " + popup.fwLatest
                        color: popup.theme.gold
                        font.family: popup.theme.fontMono
                        font.pixelSize: 10
                    }
                }

                // 4. Recent Firewall Log inline
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { text: "FIREWALL-LOG"; color: popup.theme.textDim; font.family: popup.theme.fontMono; font.pixelSize: 8; font.letterSpacing: 0.6 }
                        Item { Layout.fillWidth: true }
                        Text { text: "BLOCK " + popup.logBlocked; color: popup.theme.danger; font.family: popup.theme.fontMono; font.pixelSize: 9; font.weight: Font.DemiBold }
                        Text { text: "PASS " + popup.logPassed; color: popup.theme.accent; font.family: popup.theme.fontMono; font.pixelSize: 9; font.weight: Font.DemiBold }
                    }

                    Text {
                        visible: popup.logEntries.length === 0
                        text: "Keine aktuellen Ereignisse."
                        color: popup.theme.textDim
                        font.family: popup.theme.fontSans
                        font.pixelSize: 10
                    }

                    Repeater {
                        model: popup.logEntries.slice(0, 8)
                        Rectangle {
                            id: logRow
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 26
                            radius: 6
                            color: popup.theme.surface
                            border.color: popup.theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6
                                Text {
                                    Layout.preferredWidth: 34
                                    text: logRow.modelData.action
                                    color: logRow.modelData.blocked ? popup.theme.danger : popup.theme.accent
                                    font.family: popup.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: logRow.modelData.src + " → " + logRow.modelData.dst + (logRow.modelData.dstport ? (":" + logRow.modelData.dstport) : "") + (logRow.modelData.label ? ("  " + logRow.modelData.label) : "")
                                    color: popup.theme.textMuted
                                    font.family: popup.theme.fontMono
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            // === SETTINGS VIEW: Summary when configured; Form only when missing or editing ===
            ColumnLayout {
                id: setupCol
                visible: popup.showSetup
                width: bodyFlick.width - 28
                x: 14
                y: 14
                spacing: 8

                // Existing connection summary
                ColumnLayout {
                    visible: popup.configured && !popup.editingConfig
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: sumCol.implicitHeight + 20
                        radius: 10
                        color: popup.theme.surface
                        border.color: popup.theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            id: sumCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            Text { text: "AKTIVE KONFIGURATION"; color: popup.theme.textDim; font.family: popup.theme.fontMono; font.pixelSize: 8; font.letterSpacing: 0.6 }
                            Text { text: popup.fwHost || "—"; color: popup.theme.text; font.family: popup.theme.fontMono; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text {
                                text: popup.insecureHttp
                                      ? "Unverschlüsseltes HTTP (kein TLS-Pinning)"
                                      : ("SHA-256: " + (popup.fwFingerprint ? popup.fwFingerprint.slice(0, 35) + "…" : "—"))
                                color: popup.insecureHttp ? popup.theme.gold : popup.theme.textMuted
                                font.family: popup.theme.fontMono
                                font.pixelSize: 9
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "~/.config/ursaos/plugins/opnsense/config.json (0600)"
                                color: popup.theme.textDim
                                font.family: popup.theme.fontMono
                                font.pixelSize: 9
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: 8
                            color: editMa.containsMouse ? popup.theme.surfaceHover : popup.theme.surface
                            border.color: popup.theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Verbindung ändern"; color: popup.theme.text; font.family: popup.theme.fontSans; font.pixelSize: 11 }
                            MouseArea {
                                id: editMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.draftHost = popup.fwHost;
                                    popup.draftFp = popup.fwFingerprint;
                                    popup.draftKey = "";
                                    popup.draftSecret = "";
                                    popup.editingConfig = true;
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 88
                            Layout.preferredHeight: 32
                            radius: 8
                            color: clrMa.containsMouse ? popup.theme.dangerSoft : popup.theme.surface
                            border.color: clrMa.containsMouse ? popup.theme.danger : popup.theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Entfernen"; color: clrMa.containsMouse ? popup.theme.danger : popup.theme.textMuted; font.family: popup.theme.fontSans; font.pixelSize: 11 }
                            MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.clearConfig() }
                        }
                    }
                }

                // Form (only when not configured OR user clicked "Verbindung ändern")
                ColumnLayout {
                    visible: !popup.configured || popup.editingConfig
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Read-only API-User. HTTPS erzwingt TLS-Fingerprint-Pinning; explizites http:// ist im LAN ohne Pinning möglich."
                        color: popup.theme.textDim
                        font.family: popup.theme.fontSans
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    component FieldBox: Rectangle {
                        id: fb
                        property string label: ""
                        property string value: ""
                        property bool secret: false
                        signal edited(string t)
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 8
                        color: popup.theme.surface
                        border.color: ti.activeFocus ? popup.theme.accent : popup.theme.border
                        border.width: 1

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            visible: ti.text.length === 0
                            text: fb.label
                            color: popup.theme.textDim
                            font.family: popup.theme.fontSans
                            font.pixelSize: 11
                        }
                        TextInput {
                            id: ti
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: popup.theme.text
                            font.family: popup.theme.fontMono
                            font.pixelSize: 11
                            clip: true
                            echoMode: fb.secret ? TextInput.Password : TextInput.Normal
                            text: fb.value
                            onTextChanged: fb.edited(text)
                        }
                    }

                    FieldBox { label: "Host (z. B. https://10.10.10.1 oder http://10.10.10.1:8070)"; value: popup.draftHost; onEdited: function(t) { popup.draftHost = t; } }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        FieldBox { label: "SHA-256 Fingerprint (nur HTTPS)"; value: popup.draftFp; onEdited: function(t) { popup.draftFp = t; } }
                        Rectangle {
                            Layout.preferredWidth: 70
                            Layout.preferredHeight: 34
                            radius: 8
                            color: probeMa.containsMouse ? popup.theme.surfaceHover : popup.theme.surface
                            border.color: popup.theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Pinning"; color: popup.theme.text; font.family: popup.theme.fontSans; font.pixelSize: 11 }
                            MouseArea { id: probeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.probeHost() }
                        }
                    }

                    FieldBox { label: "API-Key"; value: popup.draftKey; onEdited: function(t) { popup.draftKey = t; } }
                    FieldBox { label: "API-Secret"; value: popup.draftSecret; secret: true; onEdited: function(t) { popup.draftSecret = t; } }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Layout.topMargin: 2

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: 8
                            color: popup.theme.accent
                            opacity: popup.busy ? 0.6 : 1.0
                            Text { anchors.centerIn: parent; text: "Speichern & verbinden"; color: popup.theme.accentText; font.family: popup.theme.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: popup.saveConfig() }
                        }

                        Rectangle {
                            visible: popup.configured
                            Layout.preferredWidth: 88
                            Layout.preferredHeight: 32
                            radius: 8
                            color: canMa.containsMouse ? popup.theme.surfaceHover : popup.theme.surface
                            border.color: popup.theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Abbrechen"; color: popup.theme.textMuted; font.family: popup.theme.fontSans; font.pixelSize: 11 }
                            MouseArea { id: canMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.editingConfig = false }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: statusFooter
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: popup.statusMsg.length > 0 ? 30 : 0
            color: popup.statusError ? popup.theme.dangerSoft : popup.theme.surface
            clip: true
            Text {
                anchors.centerIn: parent
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: popup.statusMsg
                color: popup.statusError ? popup.theme.danger : popup.theme.textMuted
                font.family: popup.theme.fontSans
                font.pixelSize: 10
            }
        }
    }
}
