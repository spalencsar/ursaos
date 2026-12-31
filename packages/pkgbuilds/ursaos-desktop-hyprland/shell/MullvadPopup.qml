// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Mullvad popup — tabs (Overview, Locations, Options, Account) with a
// quiet Taiga world map, live relay markers, IP/relay card, LAN/kill-switch/DNS
// controls, city search, and account login/logout via mullvad-ctl.py.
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
    property string activeTab: "overview" // "overview" | "locations" | "options" | "account"
    property bool busy: false
    property bool available: false
    property string tunnelState: "missing"
    property string location: ""
    property string relay: ""
    property string ipv4: ""
    property string ipv6: ""
    property string endpoint: ""
    property string features: ""
    property bool loggedIn: false
    property string expires: ""
    property string deviceName: ""
    property string version: ""
    property string lanSharing: "unknown"
    property bool autoConnect: false
    property bool lockdownMode: false
    property bool quantumResistant: false
    property bool daita: false
    property bool tunnelIpv6: false
    property string publicKeyShort: ""
    property string keyCreated: ""
    property bool multihop: false
    property string multihopEntry: ""
    property bool customDns: false
    property string customDnsServers: ""
    property bool blockAds: false
    property bool blockTrackers: false
    property bool blockMalware: false
    property bool blockAdult: false
    property bool blockGambling: false
    property bool blockSocial: false
    property int splitCount: 0
    property string statusMsg: ""
    property bool statusError: false
    property var cities: []
    property var favorites: []
    property var recents: []
    property string expandedCityKey: ""
    property string hoveredCityLabel: ""
    property real hoveredCityX: 0
    property real hoveredCityY: 0
    property string customDnsDraft: ""
    property string searchQuery: ""
    property string accountDraft: ""

    readonly property bool connected: popup.tunnelState === "connected"
    readonly property bool connecting: popup.tunnelState === "connecting" || popup.tunnelState === "disconnecting"
    readonly property bool lanAllowed: popup.lanSharing === "allow"
    readonly property int daysUntilExpiry: {
        if (!popup.loggedIn || !popup.expires) return -1;
        var m = popup.expires.match(/(\d{4}-\d{2}-\d{2})/);
        if (!m) return -1;
        var exp = Date.parse(m[1] + "T23:59:59Z");
        if (isNaN(exp)) return -1;
        return Math.ceil((exp - Date.now()) / 86400000);
    }
    readonly property var favoriteCities: {
        var out = [];
        var src = popup.cities || [];
        var favs = popup.favorites || [];
        for (var i = 0; i < favs.length; i++) {
            for (var j = 0; j < src.length; j++) {
                if ((src[j].countryCode + ":" + src[j].cityCode) === favs[i]) {
                    out.push(src[j]);
                    break;
                }
            }
        }
        return out;
    }
    readonly property var recentCities: {
        var out = [];
        var src = popup.cities || [];
        var recs = popup.recents || [];
        var favs = popup.favorites || [];
        for (var i = 0; i < recs.length; i++) {
            if (favs.indexOf(recs[i]) !== -1) continue;
            for (var j = 0; j < src.length; j++) {
                if ((src[j].countryCode + ":" + src[j].cityCode) === recs[i]) {
                    out.push(src[j]);
                    break;
                }
            }
        }
        return out;
    }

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

    // Simplified equirectangular world continent polygons [lon, lat]
    readonly property var worldPolygons: [
        // North America
        [[-168,66],[-158,70],[-140,70],[-125,70],[-105,69],[-92,63],[-80,62],[-65,60],[-55,52],[-60,46],[-66,44],[-70,42],[-75,38],[-81,31],[-80,25],[-83,29],[-89,29],[-95,29],[-97,22],[-90,21],[-87,18],[-84,10],[-79,8],[-82,9],[-88,13],[-95,16],[-105,20],[-110,24],[-114,31],[-120,35],[-124,42],[-125,49],[-135,57],[-148,61],[-160,56],[-166,60]],
        // Greenland
        [[-44,60],[-34,66],[-20,73],[-18,81],[-38,83],[-58,80],[-64,75],[-54,68],[-50,62]],
        // South America
        [[-79,9],[-73,11],[-62,10],[-51,2],[-40,-3],[-35,-8],[-38,-15],[-42,-23],[-48,-28],[-53,-34],[-58,-38],[-65,-42],[-67,-52],[-72,-54],[-75,-46],[-73,-36],[-71,-20],[-78,-5],[-81,2]],
        // Europe
        [[-9,37],[-9,43],[-2,43],[-4,48],[2,51],[8,54],[10,58],[5,61],[11,66],[20,70],[30,70],[40,67],[50,66],[52,55],[44,47],[38,44],[29,46],[27,41],[22,37],[16,40],[13,45],[9,44],[4,43],[0,39],[-5,36]],
        // UK & Ireland
        [[-6,50],[1,51],[1,53],[-2,58],[-5,57],[-5,52]],
        // Africa
        [[-17,15],[-15,24],[-10,31],[-5,35],[10,37],[18,32],[25,31],[33,31],[39,20],[43,12],[51,11],[48,3],[41,-3],[40,-15],[35,-24],[30,-31],[20,-35],[16,-28],[12,-16],[9,-4],[9,4],[2,6],[-8,5],[-15,10]],
        // Madagascar
        [[44,-25],[47,-25],[50,-15],[49,-12],[45,-16],[44,-22]],
        // Asia
        [[28,41],[40,44],[52,55],[58,66],[72,72],[96,74],[125,73],[155,70],[176,66],[164,59],[158,52],[142,54],[136,44],[128,39],[124,33],[122,26],[115,22],[108,20],[109,12],[104,10],[101,13],[98,17],[92,22],[87,21],[80,10],[77,8],[72,21],[62,25],[52,27],[48,30],[36,34],[32,37]],
        // Japan
        [[130,31],[135,34],[141,38],[145,44],[141,45],[138,39],[132,34]],
        // Indonesia / SE Asia islands (simplified)
        [[96,5],[104,-6],[115,-8],[120,-8],[118,-4],[108,-2],[100,2]],
        // Australia
        [[114,-22],[122,-18],[132,-12],[142,-11],[146,-18],[153,-27],[150,-37],[141,-38],[132,-32],[122,-34],[115,-34],[114,-26]],
        // New Zealand
        [[167,-46],[172,-43],[178,-37],[174,-35],[171,-41],[167,-45]],
        // Antarctica (subtle strip)
        [[-180,-74],[-130,-74],[-80,-72],[-30,-73],[20,-71],[70,-70],[120,-69],[165,-71],[180,-74],[180,-82],[-180,-82]]
    ]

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

    function stateLabel() {
        if (!popup.available) return "CLI FEHLT";
        if (!popup.loggedIn) return "NICHT ANGEMELDET";
        if (popup.connected) return "VERBUNDEN";
        if (popup.tunnelState === "connecting") return "VERBINDE …";
        if (popup.tunnelState === "disconnecting") return "TRENNE …";
        if (popup.tunnelState === "blocked") return "BLOCKIERT";
        return "GETRENNT";
    }

    function cityMatchesCurrent(item) {
        if (!item || !popup.location) return false;
        var loc = popup.location.toLowerCase();
        var city = String(item.city || "").toLowerCase();
        var label = String(item.label || "").toLowerCase();
        return (label.length > 0 && loc === label) || (city.length > 2 && loc.indexOf(city) !== -1);
    }

    function applyStatus(obj) {
        popup.available = Boolean(obj.available);
        popup.tunnelState = String(obj.state || "unknown");
        popup.location = String(obj.location || "");
        popup.relay = String(obj.relay || "");
        popup.ipv4 = String(obj.ipv4 || "");
        popup.ipv6 = String(obj.ipv6 || "");
        popup.endpoint = String(obj.endpoint || "");
        popup.features = String(obj.features || "");
        popup.loggedIn = Boolean(obj.loggedIn);
        popup.expires = String(obj.expires || "");
        popup.deviceName = String(obj.deviceName || "");
        popup.version = String(obj.version || "");
        popup.lanSharing = String(obj.lanSharing || "unknown");
        popup.autoConnect = Boolean(obj.autoConnect);
        popup.lockdownMode = Boolean(obj.lockdownMode);
        popup.quantumResistant = Boolean(obj.quantumResistant);
        popup.daita = Boolean(obj.daita);
        popup.tunnelIpv6 = Boolean(obj.tunnelIpv6);
        popup.publicKeyShort = String(obj.publicKeyShort || "");
        popup.keyCreated = String(obj.keyCreated || "");
        popup.multihop = Boolean(obj.multihop);
        popup.multihopEntry = String(obj.multihopEntry || "");
        popup.customDns = Boolean(obj.customDns);
        popup.customDnsServers = String(obj.customDnsServers || "");
        if (!customDnsInput.activeFocus && popup.customDnsServers !== popup.customDnsDraft && popup.customDns) {
            popup.customDnsDraft = popup.customDnsServers;
            customDnsInput.text = popup.customDnsServers;
        }
        popup.blockAds = Boolean(obj.blockAds);
        popup.blockTrackers = Boolean(obj.blockTrackers);
        popup.blockMalware = Boolean(obj.blockMalware);
        popup.blockAdult = Boolean(obj.blockAdult);
        popup.blockGambling = Boolean(obj.blockGambling);
        popup.blockSocial = Boolean(obj.blockSocial);
        popup.splitCount = Number(obj.splitCount || 0);
        popup.shellRoot.mullvadAvailable = popup.available;
        popup.shellRoot.mullvadConnected = popup.connected;
        popup.shellRoot.mullvadLocation = popup.location;
        mapCanvas.requestPaint();
    }

    function isFavorite(item) {
        if (!item) return false;
        return (popup.favorites || []).indexOf(item.countryCode + ":" + item.cityCode) !== -1;
    }

    function toggleFavorite(item) {
        if (!item || prefsProc.running) return;
        prefsProc.command = ["python3", popup.ctlScript(), "toggle-favorite", item.countryCode, item.cityCode];
        prefsProc.running = true;
    }

    function refreshPrefs() {
        if (prefsProc.running) return;
        prefsProc.command = ["python3", popup.ctlScript(), "prefs"];
        prefsProc.running = true;
    }

    function copyText(val, label) {
        if (!val || copyProc.running) return;
        copyProc.command = ["wl-copy", val];
        copyProc.running = true;
        popup.setStatus((label || "Wert") + " kopiert.", false);
    }

    function setSetting(key, val) {
        if (popup.busy || !popup.available) return;
        popup.busy = true;
        actionProc.command = ["python3", popup.ctlScript(), "set-setting", key, val];
        actionProc.running = true;
    }

    function refreshStatus() {
        if (!statusProc.running) statusProc.running = true;
    }

    function refreshRelays() {
        if (!relaysProc.running) relaysProc.running = true;
    }

    function toggleTunnel() {
        if (popup.busy || !popup.available) return;
        if (!popup.loggedIn) {
            popup.activeTab = "account";
            popup.setStatus("Zuerst bei Mullvad anmelden.", true);
            return;
        }
        popup.busy = true;
        popup.setStatus(popup.connected ? "Trenne …" : "Verbinde …", false);
        actionProc.command = ["python3", popup.ctlScript(), popup.connected ? "disconnect" : "connect"];
        actionProc.running = true;
    }

    function pickCity(item, hostname) {
        if (popup.busy || !item) return;
        if (!popup.loggedIn) {
            popup.activeTab = "account";
            popup.setStatus("Zuerst bei Mullvad anmelden.", true);
            return;
        }
        popup.busy = true;
        var label = hostname ? hostname : item.label;
        popup.setStatus("Verbinde mit " + label + " …", false);
        var cmd = ["python3", popup.ctlScript(), "set-location", item.countryCode, item.cityCode];
        if (hostname) cmd.push(hostname);
        actionProc.command = cmd;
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

    function logoutAccount() {
        if (popup.busy || !popup.loggedIn) return;
        popup.busy = true;
        popup.setStatus("Melde ab …", false);
        actionProc.command = ["python3", popup.ctlScript(), "logout"];
        actionProc.running = true;
    }

    function projectLon(lon, w) { return ((lon + 180) / 360) * w; }
    function projectLat(lat, h) { return ((86 - lat) / 168) * h; }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
            refreshStatus();
            refreshRelays();
            refreshPrefs();
            Qt.callLater(function() {
                keyScope.forceActiveFocus();
                mapCanvas.requestPaint();
            });
        } else {
            popup.hoveredCityLabel = "";
        }
    }

    onCitiesChanged: mapCanvas.requestPaint()
    onLocationChanged: mapCanvas.requestPaint()
    onConnectedChanged: mapCanvas.requestPaint()

    Connections {
        target: Theme
        function onThemeIdChanged() { mapCanvas.requestPaint(); }
    }

    Timer {
        id: statusClearTimer
        interval: 2800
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
                    var obj = JSON.parse(line);
                    if (obj) popup.applyStatus(obj);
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
                    if (obj && obj.ok && Array.isArray(obj.cities)) {
                        popup.cities = obj.cities;
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        id: pollTimer
        interval: popup.connecting ? 1200 : 3000
        repeat: true
        running: popup.visible && popup.available
        onTriggered: popup.refreshStatus()
    }

    Process {
        id: prefsProc
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var obj = JSON.parse(line);
                    if (obj && obj.ok) {
                        if (Array.isArray(obj.favorites)) popup.favorites = obj.favorites;
                        if (Array.isArray(obj.recents)) popup.recents = obj.recents;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: copyProc
    }

    Process {
        id: actionProc
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var obj = JSON.parse(line);
                    if (obj && !obj.ok) {
                        popup.setStatus(obj.error || "Aktion fehlgeschlagen.", true);
                    } else if (obj && obj.ok) {
                        popup.accountDraft = "";
                        popup.refreshStatus();
                        popup.refreshRelays();
                        popup.refreshPrefs();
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
        Keys.onEscapePressed: popup.shellRoot.activePopup = ""
    }

    // Main floating Taiga §3.14 popup card
    Rectangle {
        id: card
        readonly property real maxH: Math.max(280, popup.height - Theme.barHeight - Theme.gapPopup - 16)
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Theme.barHeight + Theme.gapPopup
        anchors.rightMargin: 14
        width: 392
        height: Math.min(tabBar.height + 1 + bodyFlick.contentHeight + (popup.statusMsg.length > 0 ? 30 : 0), maxH)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: popup.reveal
        transform: Translate { y: (1 - popup.reveal) * -8 }

        MouseArea { anchors.fill: parent }

        // Top Segmented Tabs
        Item {
            id: tabBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 46

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 4

                Repeater {
                    model: [
                        { id: "overview",  label: "Übersicht" },
                        { id: "locations", label: "Standorte" },
                        { id: "options",   label: "Optionen" },
                        { id: "account",   label: "Konto" }
                    ]

                    Rectangle {
                        id: tabBtn
                        required property var modelData
                        readonly property bool active: popup.activeTab === tabBtn.modelData.id
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: tabBtn.active ? Theme.surfaceActive : (tabMa.containsMouse ? Theme.surfaceHover : "transparent")

                        Text {
                            anchors.centerIn: parent
                            text: tabBtn.modelData.label
                            color: tabBtn.active ? Theme.text : Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            font.weight: tabBtn.active ? Font.DemiBold : Font.Normal
                        }

                        MouseArea {
                            id: tabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                popup.activeTab = tabBtn.modelData.id;
                                bodyFlick.contentY = 0;
                                if (tabBtn.modelData.id === "overview") mapCanvas.requestPaint();
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: topDiv
            anchors.top: tabBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.borderSubtle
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
            contentHeight: (popup.activeTab === "overview"
                            ? overviewCol.implicitHeight
                            : (popup.activeTab === "locations"
                               ? locationsCol.implicitHeight
                               : (popup.activeTab === "options" ? optionsCol.implicitHeight : accountCol.implicitHeight))) + 28

            // === TAB 1: Übersicht ===
            ColumnLayout {
                id: overviewCol
                visible: popup.activeTab === "overview"
                width: bodyFlick.width - 28
                x: 14
                y: 14
                spacing: 12

                // Header: shield badge + status + toggle
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        radius: Theme.radiusMd
                        color: popup.connected ? Theme.accent : Theme.surface
                        border.color: popup.connected ? Theme.accent : Theme.border
                        border.width: 1
                        Icon {
                            anchors.centerIn: parent
                            name: "shield"
                            size: 18
                            color: popup.connected ? Theme.accentText : Theme.textMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: "Mullvad VPN"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.fillWidth: true
                            text: popup.stateLabel()
                            color: popup.connected ? Theme.accent : Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            font.letterSpacing: 0.6
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Toggle switch
                    Rectangle {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 24
                        radius: Theme.radiusMd
                        color: popup.connected ? Theme.accent : Theme.surfaceActive
                        border.color: popup.connected ? Theme.accent : Theme.border
                        border.width: 1
                        opacity: popup.busy ? 0.6 : 1.0

                        Rectangle {
                            width: 18; height: 18; radius: 9
                            y: 2
                            x: popup.connected ? 21 : 2
                            color: popup.connected ? Theme.accentText : Theme.text
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.toggleTunnel()
                        }
                    }
                }

                // Expiry warning banner (< 4 days remaining)
                Rectangle {
                    visible: popup.loggedIn && popup.daysUntilExpiry >= 0 && popup.daysUntilExpiry <= 3
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: Theme.radiusSm
                    color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.14)
                    border.color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.45)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6
                        Rectangle { Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3; color: Theme.gold }
                        Text {
                            Layout.fillWidth: true
                            text: popup.daysUntilExpiry === 0
                                  ? "Mullvad-Konto läuft heute ab."
                                  : ("Mullvad-Konto läuft in " + popup.daysUntilExpiry + (popup.daysUntilExpiry === 1 ? " Tag ab." : " Tagen ab."))
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            elide: Text.ElideRight
                        }
                    }
                }

                // Taiga World Map with real Mullvad relay markers
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 168
                    radius: Theme.radiusMd
                    color: Theme.bg
                    border.color: Theme.borderSubtle
                    border.width: 1
                    clip: true

                    Canvas {
                        id: mapCanvas
                        anchors.fill: parent
                        anchors.margins: 6

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 10 || height <= 10) return;

                            // Continents
                            ctx.fillStyle = Theme.surfaceActive;
                            ctx.strokeStyle = Theme.borderSubtle;
                            ctx.lineWidth = 0.6;
                            var polys = popup.worldPolygons;
                            for (var p = 0; p < polys.length; p++) {
                                var pts = polys[p];
                                ctx.beginPath();
                                for (var i = 0; i < pts.length; i++) {
                                    var px = popup.projectLon(pts[i][0], width);
                                    var py = popup.projectLat(pts[i][1], height);
                                    if (i === 0) ctx.moveTo(px, py);
                                    else ctx.lineTo(px, py);
                                }
                                ctx.closePath();
                                ctx.fill();
                                ctx.stroke();
                            }

                            // Relay city dots
                            var cities = popup.cities || [];
                            var activePt = null;
                            for (var c = 0; c < cities.length; c++) {
                                var city = cities[c];
                                if (city.lat === undefined || city.lon === undefined) continue;
                                var cx = popup.projectLon(city.lon, width);
                                var cy = popup.projectLat(city.lat, height);
                                if (popup.cityMatchesCurrent(city)) {
                                    activePt = { x: cx, y: cy };
                                    continue;
                                }
                                ctx.beginPath();
                                ctx.arc(cx, cy, 1.8, 0, Math.PI * 2);
                                ctx.fillStyle = Theme.textDim;
                                ctx.fill();
                            }

                            // Active location highlight ring
                            if (activePt) {
                                ctx.beginPath();
                                ctx.arc(activePt.x, activePt.y, 7.5, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25);
                                ctx.fill();

                                ctx.beginPath();
                                ctx.arc(activePt.x, activePt.y, 4.0, 0, Math.PI * 2);
                                ctx.fillStyle = popup.connected ? Theme.accent : Theme.gold;
                                ctx.fill();

                                ctx.lineWidth = 1.4;
                                ctx.strokeStyle = Theme.bg;
                                ctx.stroke();
                            }
                        }
                    }

                    // Hover tooltip + click nearest relay city on map
                    MouseArea {
                        id: mapMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: popup.hoveredCityLabel.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                        function findNearest(mx, my) {
                            var cities = popup.cities || [];
                            var best = null;
                            var bestDist = 144; // 12px radius squared
                            for (var i = 0; i < cities.length; i++) {
                                var c = cities[i];
                                if (c.lat === undefined || c.lon === undefined) continue;
                                var cx = 6 + popup.projectLon(c.lon, mapCanvas.width);
                                var cy = 6 + popup.projectLat(c.lat, mapCanvas.height);
                                var dx = mx - cx;
                                var dy = my - cy;
                                var d2 = dx * dx + dy * dy;
                                if (d2 < bestDist) { bestDist = d2; best = c; }
                            }
                            return best;
                        }

                        onPositionChanged: function(mouse) {
                            var best = findNearest(mouse.x, mouse.y);
                            if (best) {
                                popup.hoveredCityLabel = best.label;
                                popup.hoveredCityX = Math.max(8, Math.min(parent.width - 140, mouse.x + 10));
                                popup.hoveredCityY = Math.max(8, Math.min(parent.height - 28, mouse.y - 26));
                            } else {
                                popup.hoveredCityLabel = "";
                            }
                        }
                        onExited: popup.hoveredCityLabel = ""
                        onClicked: function(mouse) {
                            var best = findNearest(mouse.x, mouse.y);
                            if (best) popup.pickCity(best);
                        }
                    }

                    // Map hover tooltip
                    Rectangle {
                        visible: popup.hoveredCityLabel.length > 0
                        x: popup.hoveredCityX
                        y: popup.hoveredCityY
                        height: 22
                        width: Math.min(parent.width - 16, hoverTipTxt.implicitWidth + 14)
                        radius: Theme.radiusSm
                        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.94)
                        border.color: Theme.accent
                        border.width: 1
                        Text {
                            id: hoverTipTxt
                            anchors.centerIn: parent
                            text: popup.hoveredCityLabel
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                    }

                    // Active relay / state pill overlay
                    Rectangle {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 8
                        anchors.bottomMargin: 8
                        height: 22
                        width: Math.min(parent.width - 16, mapBadgeRow.implicitWidth + 14)
                        radius: 11
                        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.86)
                        border.color: popup.connected ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            id: mapBadgeRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                Layout.preferredWidth: 6
                                Layout.preferredHeight: 6
                                radius: 3
                                color: popup.connected ? Theme.accent : Theme.textDim
                            }
                            Text {
                                text: popup.connected
                                      ? (popup.relay.length > 0 ? popup.relay : (popup.location.length > 0 ? popup.location : "Verbunden"))
                                      : (popup.location.length > 0 ? "Getrennt · " + popup.location : "Getrennt")
                                color: popup.connected ? Theme.text : Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                elide: Text.ElideRight
                                Layout.maximumWidth: 260
                            }
                        }
                    }
                }

                // Connection details card (IP, Server, Protocol, LAN status)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: connInfoCol.implicitHeight + 18
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1

                    ColumnLayout {
                        id: connInfoCol
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 9
                        anchors.bottomMargin: 9
                        spacing: 7

                        // IPv4 row (click to copy)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: popup.connected ? "VPN-IP" : "Öffentliche IP"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: ipRow.implicitWidth + 14
                                radius: Theme.radiusSm
                                color: ipMa.containsMouse ? Theme.surfaceActive : Theme.bg
                                border.color: ipMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                RowLayout {
                                    id: ipRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        text: popup.ipv4.length > 0 ? popup.ipv4 : "—"
                                        color: popup.connected ? Theme.accent : Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        font.weight: Font.Medium
                                    }
                                    Icon {
                                        visible: popup.ipv4.length > 0
                                        name: "copy"
                                        size: 11
                                        color: ipMa.containsMouse ? Theme.accent : Theme.textDim
                                    }
                                }
                                MouseArea {
                                    id: ipMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: popup.ipv4.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: popup.copyText(popup.ipv4, "IP-Adresse")
                                }
                            }
                        }

                        // IPv6 row (click to copy)
                        RowLayout {
                            visible: popup.ipv6.length > 0
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "IPv6"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: Math.min(220, ip6Row.implicitWidth + 14)
                                radius: Theme.radiusSm
                                color: ip6Ma.containsMouse ? Theme.surfaceActive : Theme.bg
                                border.color: ip6Ma.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                RowLayout {
                                    id: ip6Row
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    spacing: 5
                                    Text {
                                        Layout.fillWidth: true
                                        text: popup.ipv6
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        elide: Text.ElideMiddle
                                    }
                                    Icon {
                                        name: "copy"
                                        size: 11
                                        color: ip6Ma.containsMouse ? Theme.accent : Theme.textDim
                                    }
                                }
                                MouseArea {
                                    id: ip6Ma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.copyText(popup.ipv6, "IPv6-Adresse")
                                }
                            }
                        }

                        // Relay / Server row (click to copy)
                        RowLayout {
                            visible: popup.connected || popup.relay.length > 0
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "Server / Relay"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: Math.min(220, relayRow.implicitWidth + 14)
                                radius: Theme.radiusSm
                                color: relayCopyMa.containsMouse ? Theme.surfaceActive : Theme.bg
                                border.color: relayCopyMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                RowLayout {
                                    id: relayRow
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    spacing: 5
                                    Text {
                                        Layout.fillWidth: true
                                        text: popup.relay.length > 0 ? popup.relay : "—"
                                        color: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        elide: Text.ElideRight
                                    }
                                    Icon {
                                        visible: popup.relay.length > 0
                                        name: "copy"
                                        size: 11
                                        color: relayCopyMa.containsMouse ? Theme.accent : Theme.textDim
                                    }
                                }
                                MouseArea {
                                    id: relayCopyMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: popup.relay.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: popup.copyText(popup.relay, "Relay")
                                }
                            }
                        }

                        // Endpoint row (click to copy)
                        RowLayout {
                            visible: popup.endpoint.length > 0
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "Endpunkt"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: Math.min(220, epRow.implicitWidth + 14)
                                radius: Theme.radiusSm
                                color: epCopyMa.containsMouse ? Theme.surfaceActive : Theme.bg
                                border.color: epCopyMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                RowLayout {
                                    id: epRow
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    spacing: 5
                                    Text {
                                        Layout.fillWidth: true
                                        text: popup.endpoint
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        elide: Text.ElideRight
                                    }
                                    Icon {
                                        name: "copy"
                                        size: 11
                                        color: epCopyMa.containsMouse ? Theme.accent : Theme.textDim
                                    }
                                }
                                MouseArea {
                                    id: epCopyMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.copyText(popup.endpoint, "Endpunkt")
                                }
                            }
                        }

                        // Protocol + PQ / DAITA / MH badges
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Text {
                                text: "Protokoll"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                visible: popup.multihop
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: mhTxt.implicitWidth + 10
                                radius: 9
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                                border.width: 1
                                Text { id: mhTxt; anchors.centerIn: parent; text: "MH"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 8 + Theme.fontOffset); font.weight: Font.DemiBold }
                            }
                            Rectangle {
                                visible: popup.daita
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: daitaTxt.implicitWidth + 10
                                radius: 9
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                                border.width: 1
                                Text { id: daitaTxt; anchors.centerIn: parent; text: "DAITA"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 8 + Theme.fontOffset); font.weight: Font.DemiBold }
                            }
                            Rectangle {
                                visible: popup.quantumResistant
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: pqTxt.implicitWidth + 10
                                radius: 9
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                                border.width: 1
                                Text {
                                    id: pqTxt
                                    anchors.centerIn: parent
                                    text: "PQ"
                                    color: Theme.accent
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 8 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                            }
                            Text {
                                text: "WireGuard"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }

                        // Quick LAN sharing badge
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "Lokales Netzwerk"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: lanBadgeTxt.implicitWidth + 14
                                radius: 10
                                color: popup.lanAllowed
                                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                       : Theme.bg
                                border.color: lanBadgeMa.containsMouse
                                              ? Theme.accent
                                              : (popup.lanAllowed ? Theme.accent : Theme.borderSubtle)
                                border.width: 1
                                Text {
                                    id: lanBadgeTxt
                                    anchors.centerIn: parent
                                    text: popup.lanAllowed ? "Erlaubt" : "Blockiert"
                                    color: popup.lanAllowed ? Theme.accent : Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                }
                                MouseArea {
                                    id: lanBadgeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.setSetting("lan", popup.lanAllowed ? "block" : "allow")
                                }
                            }
                        }
                    }
                }

                // Active location selector button → Locations tab
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Text {
                        text: popup.connected ? "AUSGANGSSTANDORT" : "VPN-STANDORT"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.letterSpacing: 0.6
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: Theme.radiusMd
                        color: locPickMa.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.color: locPickMa.containsMouse ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Icon {
                                name: "map-pin"
                                size: 13
                                color: popup.connected ? Theme.accent : Theme.textMuted
                            }
                            Text {
                                Layout.fillWidth: true
                                text: popup.connected && popup.location.length > 0 ? popup.location : "Standort wählen …"
                                color: popup.connected ? Theme.text : Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Icon { name: "chevron-right"; size: 12; color: Theme.textDim }
                        }

                        MouseArea {
                            id: locPickMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                popup.activeTab = "locations";
                                bodyFlick.contentY = 0;
                            }
                        }
                    }
                }
            }

            // === TAB 2: Standorte ===
            ColumnLayout {
                id: locationsCol
                visible: popup.activeTab === "locations"
                width: bodyFlick.width - 28
                x: 14
                y: 14
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: locSearch.activeFocus ? Theme.accent : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Icon { name: "search"; size: 13; color: Theme.textDim }
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: locSearch.text.length === 0
                                text: "Stadt oder Land suchen …"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                            }
                            TextInput {
                                id: locSearch
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                clip: true
                                onTextChanged: popup.searchQuery = text
                            }
                        }
                    }
                }

                Text {
                    visible: popup.filteredCities.length === 0
                    text: popup.loggedIn ? "Keine Standorte gefunden." : "Melde dich im Tab Konto an, um Standorte zu laden."
                    color: Theme.textDim
                    font.family: Theme.fontSans
                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                    Layout.margins: 6
                }

                // Favorites & Recents quick section (hidden while searching)
                ColumnLayout {
                    visible: popup.searchQuery.trim().length === 0 && (popup.favoriteCities.length > 0 || popup.recentCities.length > 0)
                    Layout.fillWidth: true
                    spacing: 5

                    Text {
                        visible: popup.favoriteCities.length > 0
                        text: "FAVORITEN"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.letterSpacing: 0.6
                    }
                    Flow {
                        visible: popup.favoriteCities.length > 0
                        Layout.fillWidth: true
                        spacing: 5
                        Repeater {
                            model: popup.favoriteCities
                            Rectangle {
                                id: favChip
                                required property var modelData
                                height: 24
                                width: favChipTxt.implicitWidth + 18
                                radius: 12
                                color: favChipMa.containsMouse ? Theme.surfaceHover : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.color: Theme.accent
                                border.width: 1
                                Text {
                                    id: favChipTxt
                                    anchors.centerIn: parent
                                    text: "★ " + favChip.modelData.city
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                                MouseArea {
                                    id: favChipMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { popup.pickCity(favChip.modelData); popup.activeTab = "overview"; }
                                }
                            }
                        }
                    }

                    Text {
                        visible: popup.recentCities.length > 0
                        text: "ZULETZT GENUTZT"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.letterSpacing: 0.6
                    }
                    Flow {
                        visible: popup.recentCities.length > 0
                        Layout.fillWidth: true
                        spacing: 5
                        Repeater {
                            model: popup.recentCities.slice(0, 4)
                            Rectangle {
                                id: recChip
                                required property var modelData
                                height: 24
                                width: recChipTxt.implicitWidth + 16
                                radius: 12
                                color: recChipMa.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.color: recChipMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                Text {
                                    id: recChipTxt
                                    anchors.centerIn: parent
                                    text: recChip.modelData.city
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                }
                                MouseArea {
                                    id: recChipMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { popup.pickCity(recChip.modelData); popup.activeTab = "overview"; }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    visible: popup.filteredCities.length > 0
                    Layout.fillWidth: true
                    Text {
                        text: "ALLE STANDORTE"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.letterSpacing: 0.6
                        Layout.fillWidth: true
                    }
                    Text {
                        text: String(popup.filteredCities.length)
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    }
                }

                Repeater {
                    model: popup.filteredCities

                    ColumnLayout {
                        id: cityBlock
                        required property var modelData
                        readonly property string cityKey: cityBlock.modelData.countryCode + ":" + cityBlock.modelData.cityCode
                        readonly property bool isCurrent: popup.cityMatchesCurrent(cityBlock.modelData)
                        readonly property bool isFav: popup.isFavorite(cityBlock.modelData)
                        readonly property bool isExpanded: popup.expandedCityKey === cityBlock.cityKey
                        readonly property var cityRelays: Array.isArray(cityBlock.modelData.relays) ? cityBlock.modelData.relays : []
                        Layout.fillWidth: true
                        spacing: 3

                        Rectangle {
                            id: cityRow
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: Theme.radiusSm
                            color: cityBlock.isCurrent ? Theme.surfaceActive : (cMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.color: cityBlock.isCurrent ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 7

                                Rectangle {
                                    Layout.preferredWidth: 6
                                    Layout.preferredHeight: 6
                                    radius: 3
                                    color: cityBlock.isCurrent ? Theme.accent : Theme.textDim
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: cityBlock.modelData.label
                                    color: cityBlock.isCurrent ? Theme.text : Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    font.weight: cityBlock.isCurrent ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: String(cityBlock.modelData.cityCode || "").toUpperCase()
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                }
                                // Expand relay hostnames button
                                Rectangle {
                                    visible: cityBlock.cityRelays.length > 0
                                    Layout.preferredWidth: relCntTxt.implicitWidth + 10
                                    Layout.preferredHeight: 20
                                    radius: 10
                                    color: cityBlock.isExpanded ? Theme.surfaceActive : (expMa.containsMouse ? Theme.surfaceHover : Theme.bg)
                                    border.color: cityBlock.isExpanded ? Theme.accent : Theme.borderSubtle
                                    border.width: 1
                                    Text {
                                        id: relCntTxt
                                        anchors.centerIn: parent
                                        text: String(cityBlock.cityRelays.length)
                                        color: cityBlock.isExpanded ? Theme.accent : Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 8 + Theme.fontOffset)
                                    }
                                    MouseArea {
                                        id: expMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: popup.expandedCityKey = cityBlock.isExpanded ? "" : cityBlock.cityKey
                                    }
                                }
                                // Favorite star toggle
                                Item {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    Text {
                                        anchors.centerIn: parent
                                        text: cityBlock.isFav ? "★" : "☆"
                                        color: cityBlock.isFav ? Theme.accent : (starMa.containsMouse ? Theme.text : Theme.textDim)
                                        font.pixelSize: 13
                                    }
                                    MouseArea {
                                        id: starMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: popup.toggleFavorite(cityBlock.modelData)
                                    }
                                }
                            }

                            MouseArea {
                                id: cMa
                                anchors.fill: parent
                                anchors.rightMargin: 52
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.pickCity(cityBlock.modelData);
                                    popup.activeTab = "overview";
                                }
                            }
                        }

                        // Inline relay hostnames list
                        ColumnLayout {
                            visible: cityBlock.isExpanded && cityBlock.cityRelays.length > 0
                            Layout.fillWidth: true
                            Layout.leftMargin: 16
                            spacing: 3
                            Repeater {
                                model: cityBlock.cityRelays
                                Rectangle {
                                    id: relayItem
                                    required property string modelData
                                    readonly property bool isActiveRelay: popup.relay === relayItem.modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 26
                                    radius: Theme.radiusSm
                                    color: relayItem.isActiveRelay ? Theme.surfaceActive : (rMa.containsMouse ? Theme.surfaceHover : Theme.bg)
                                    border.color: relayItem.isActiveRelay ? Theme.accent : Theme.borderSubtle
                                    border.width: 1
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        text: relayItem.modelData
                                        color: relayItem.isActiveRelay ? Theme.accent : Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    }
                                    MouseArea {
                                        id: rMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            popup.pickCity(cityBlock.modelData, relayItem.modelData);
                                            popup.activeTab = "overview";
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // === TAB 3: Optionen ===
            ColumnLayout {
                id: optionsCol
                visible: popup.activeTab === "options"
                width: bodyFlick.width - 28
                x: 14
                y: 14
                spacing: 8

                Text {
                    text: "NETZWERK & SICHERHEIT"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    font.letterSpacing: 0.6
                }

                // Toggle list: LAN, Lockdown, Auto-Connect, Quantum Resistance
                Repeater {
                    model: [
                        {
                            key: "lan",
                            title: "Lokales Netzwerk (LAN)",
                            desc: "Zugriff auf NAS, Drucker & LAN trotz VPN",
                            active: popup.lanAllowed,
                            onVal: "allow",
                            offVal: "block"
                        },
                        {
                            key: "lockdown",
                            title: "Kill-Switch (Lockdown)",
                            desc: "Verkehr blockieren, wenn VPN getrennt ist",
                            active: popup.lockdownMode,
                            onVal: "on",
                            offVal: "off"
                        },
                        {
                            key: "auto-connect",
                            title: "Auto-Connect",
                            desc: "Beim Systemstart automatisch verbinden",
                            active: popup.autoConnect,
                            onVal: "on",
                            offVal: "off"
                        },
                        {
                            key: "quantum",
                            title: "Quantum-Resistant",
                            desc: "Post-Quantum-Schlüsselaustausch (WireGuard)",
                            active: popup.quantumResistant,
                            onVal: "on",
                            offVal: "off"
                        },
                        {
                            key: "daita",
                            title: "DAITA",
                            desc: "Traffic-Verschleierung gegen Analyse",
                            active: popup.daita,
                            onVal: "on",
                            offVal: "off"
                        },
                        {
                            key: "tunnel-ipv6",
                            title: "IPv6 im Tunnel",
                            desc: "IPv6-Verbindungen über VPN leiten",
                            active: popup.tunnelIpv6,
                            onVal: "on",
                            offVal: "off"
                        },
                        {
                            key: "multihop",
                            title: "Multihop",
                            desc: popup.multihopEntry.length > 0 ? ("Doppel-Hop über " + popup.multihopEntry) : "Über zwei Server-Hops verbinden",
                            active: popup.multihop,
                            onVal: "on",
                            offVal: "off"
                        }
                    ]

                    Rectangle {
                        id: optRow
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: optTextCol.implicitHeight + 18
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            ColumnLayout {
                                id: optTextCol
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: optRow.modelData.title
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: Font.Medium
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: optRow.modelData.desc
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 22
                                radius: 11
                                color: optRow.modelData.active ? Theme.accent : Theme.surfaceActive
                                border.color: optRow.modelData.active ? Theme.accent : Theme.border
                                border.width: 1
                                opacity: popup.busy ? 0.6 : 1.0

                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    y: 2
                                    x: optRow.modelData.active ? 21 : 2
                                    color: optRow.modelData.active ? Theme.accentText : Theme.text
                                    Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.setSetting(
                                        optRow.modelData.key,
                                        optRow.modelData.active ? optRow.modelData.offVal : optRow.modelData.onVal
                                    )
                                }
                            }
                        }
                    }
                }

                Item { Layout.preferredHeight: 2 }

                Text {
                    text: "DNS-BLOCKER"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    font.letterSpacing: 0.6
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: [
                            { key: "dns-ads",      label: "Werbung",     active: popup.blockAds },
                            { key: "dns-trackers", label: "Tracker",     active: popup.blockTrackers },
                            { key: "dns-malware",  label: "Malware",     active: popup.blockMalware },
                            { key: "dns-adult",    label: "Erwachsene",  active: popup.blockAdult },
                            { key: "dns-gambling", label: "Glücksspiel", active: popup.blockGambling },
                            { key: "dns-social",   label: "Social",      active: popup.blockSocial }
                        ]

                        Rectangle {
                            id: dnsChip
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: dnsChip.modelData.active
                                   ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                   : (dnsMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.color: dnsChip.modelData.active ? Theme.accent : Theme.borderSubtle
                            border.width: 1
                            opacity: popup.busy ? 0.6 : 1.0

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 5
                                Rectangle {
                                    Layout.preferredWidth: 6
                                    Layout.preferredHeight: 6
                                    radius: 3
                                    color: dnsChip.modelData.active ? Theme.accent : Theme.textDim
                                }
                                Text {
                                    text: dnsChip.modelData.label
                                    color: dnsChip.modelData.active ? Theme.text : Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    font.weight: dnsChip.modelData.active ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                id: dnsMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.setSetting(
                                    dnsChip.modelData.key,
                                    dnsChip.modelData.active ? "off" : "on"
                                )
                            }
                        }
                    }
                }

                Item { Layout.preferredHeight: 2 }

                Text {
                    text: "CUSTOM DNS"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    font.letterSpacing: 0.6
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.color: customDnsInput.activeFocus ? Theme.accent : Theme.border
                        border.width: 1
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            visible: customDnsInput.text.length === 0
                            text: "z. B. 10.10.10.1"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        }
                        TextInput {
                            id: customDnsInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            clip: true
                            onTextChanged: popup.customDnsDraft = text
                            Keys.onReturnPressed: popup.setSetting("custom-dns", popup.customDnsDraft.trim() || "off")
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: dnsSetTxt.implicitWidth + 16
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: dnsSetMa.containsMouse ? Theme.accent : Theme.surfaceActive
                        border.color: Theme.accent
                        border.width: 1
                        Text { id: dnsSetTxt; anchors.centerIn: parent; text: "OK"; color: dnsSetMa.containsMouse ? Theme.accentText : Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.DemiBold }
                        MouseArea { id: dnsSetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.setSetting("custom-dns", popup.customDnsDraft.trim() || "off") }
                    }
                    Rectangle {
                        visible: popup.customDns
                        Layout.preferredWidth: dnsResetTxt.implicitWidth + 14
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: dnsResetMa.containsMouse ? Theme.dangerSoft : Theme.surface
                        border.color: dnsResetMa.containsMouse ? Theme.danger : Theme.borderSubtle
                        border.width: 1
                        Text { id: dnsResetTxt; anchors.centerIn: parent; text: "×"; color: dnsResetMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 13 }
                        MouseArea { id: dnsResetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { customDnsInput.text = ""; popup.customDnsDraft = ""; popup.setSetting("custom-dns", "off"); } }
                    }
                }

                Item { Layout.preferredHeight: 2 }

                Text {
                    text: "SPLIT-TUNNELING"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    font.letterSpacing: 0.6
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: splitCol.implicitHeight + 16
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        ColumnLayout {
                            id: splitCol
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: popup.splitCount > 0 ? (popup.splitCount + " Prozess(e) ausgenommen") : "Keine Apps ausgenommen"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.Medium
                            }
                            Text {
                                text: "Start ohne VPN: mullvad-exclude <app>"
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            }
                        }
                        Rectangle {
                            visible: popup.splitCount > 0
                            Layout.preferredWidth: splitClrTxt.implicitWidth + 16
                            Layout.preferredHeight: 26
                            radius: Theme.radiusSm
                            color: splitClrMa.containsMouse ? Theme.dangerSoft : Theme.bg
                            border.color: splitClrMa.containsMouse ? Theme.danger : Theme.borderSubtle
                            border.width: 1
                            Text { id: splitClrTxt; anchors.centerIn: parent; text: "Leeren"; color: splitClrMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                            MouseArea { id: splitClrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.setSetting("split-clear", "on") }
                        }
                    }
                }
            }

            // === TAB 4: Konto ===
            ColumnLayout {
                id: accountCol
                visible: popup.activeTab === "account"
                width: bodyFlick.width - 28
                x: 14
                y: 14
                spacing: 10

                Rectangle {
                    visible: popup.loggedIn
                    Layout.fillWidth: true
                    implicitHeight: accInfoCol.implicitHeight + 24
                    radius: Theme.radiusMd
                    color: Theme.surface
                    border.color: Theme.borderSubtle
                    border.width: 1

                    ColumnLayout {
                        id: accInfoCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: "Angemeldet"
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    visible: popup.expires.length > 0
                                    text: "Läuft ab: " + popup.expires
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: logoutTxt.implicitWidth + 22
                                Layout.preferredHeight: 30
                                radius: Theme.radiusSm
                                color: logoutMa.containsMouse ? Theme.dangerSoft : Theme.bg
                                border.color: logoutMa.containsMouse ? Theme.danger : Theme.border
                                border.width: 1

                                Text {
                                    id: logoutTxt
                                    anchors.centerIn: parent
                                    text: "Abmelden"
                                    color: logoutMa.containsMouse ? Theme.danger : Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: logoutMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.logoutAccount()
                                }
                            }
                        }

                        Rectangle {
                            visible: popup.version.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderSubtle
                        }

                        RowLayout {
                            visible: popup.deviceName.length > 0
                            Layout.fillWidth: true
                            Text { text: "Gerät"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                            Text { text: popup.deviceName; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                        }

                        RowLayout {
                            visible: popup.version.length > 0
                            Layout.fillWidth: true
                            Text { text: "Mullvad CLI"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                            Text { text: popup.version; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                        }

                        Rectangle {
                            visible: popup.publicKeyShort.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderSubtle
                        }

                        RowLayout {
                            visible: popup.publicKeyShort.length > 0
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text { text: "WireGuard-Schlüssel: " + popup.publicKeyShort; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                Text { visible: popup.keyCreated.length > 0; text: "Erstellt: " + popup.keyCreated; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 8 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Rectangle {
                                Layout.preferredWidth: rotTxt.implicitWidth + 16
                                Layout.preferredHeight: 26
                                radius: Theme.radiusSm
                                color: rotMa.containsMouse ? Theme.surfaceHover : Theme.bg
                                border.color: rotMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1
                                opacity: popup.busy ? 0.6 : 1.0
                                Text { id: rotTxt; anchors.centerIn: parent; text: "Rotieren"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                MouseArea { id: rotMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { popup.setStatus("Rotiere Schlüssel …", false); popup.setSetting("rotate-key", "on"); } }
                            }
                        }
                    }
                }

                // Login form when signed out
                ColumnLayout {
                    visible: !popup.loggedIn
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Mullvad-Kontonummer eingeben, um Relays und Standorte zu laden."
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: accInput.activeFocus ? Theme.accent : Theme.border
                        border.width: 1

                        TextInput {
                            id: accInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                            clip: true
                            onTextChanged: popup.accountDraft = text
                            Keys.onReturnPressed: popup.loginAccount()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 9
                        color: loginMa.containsMouse ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.9)
                        opacity: popup.busy ? 0.6 : 1.0

                        Text {
                            anchors.centerIn: parent
                            text: "Anmelden"
                            color: Theme.accentText
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: loginMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.loginAccount()
                        }
                    }
                }
            }
        }

        // Optional status message bar (only visible when non-empty)
        Rectangle {
            id: statusFooter
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: popup.statusMsg.length > 0 ? 30 : 0
            color: popup.statusError ? Theme.dangerSoft : Theme.surface
            clip: true

            Text {
                anchors.centerIn: parent
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: popup.statusMsg
                color: popup.statusError ? Theme.danger : Theme.textMuted
                font.family: Theme.fontSans
                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
            }
        }
    }
}
