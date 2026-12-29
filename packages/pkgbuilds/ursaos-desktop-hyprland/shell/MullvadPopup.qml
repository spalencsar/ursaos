// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Mullvad popup — tabs (Overview, Locations, Account) with a
// quiet Taiga world map, live relay markers, connect/disconnect, city search,
// and account login/logout via mullvad-ctl.py. Hidden unless CLI exists.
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
    property string activeTab: "overview" // "overview" | "locations" | "account"
    property bool busy: false
    property bool available: false
    property string tunnelState: "missing"
    property string location: ""
    property string relay: ""
    property bool loggedIn: false
    property string expires: ""
    property string version: ""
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
        popup.loggedIn = Boolean(obj.loggedIn);
        popup.expires = String(obj.expires || "");
        popup.version = String(obj.version || "");
        popup.shellRoot.mullvadAvailable = popup.available;
        popup.shellRoot.mullvadConnected = popup.connected;
        popup.shellRoot.mullvadLocation = popup.location;
        mapCanvas.requestPaint();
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

    function pickCity(item) {
        if (popup.busy || !item) return;
        if (!popup.loggedIn) {
            popup.activeTab = "account";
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
            Qt.callLater(function() {
                keyScope.forceActiveFocus();
                mapCanvas.requestPaint();
            });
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
                            : (popup.activeTab === "locations" ? locationsCol.implicitHeight : accountCol.implicitHeight)) + 28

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

                    // Click nearest relay city on map
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                            var cities = popup.cities || [];
                            var best = null;
                            var bestDist = 144; // 12px radius squared
                            for (var i = 0; i < cities.length; i++) {
                                var c = cities[i];
                                if (c.lat === undefined || c.lon === undefined) continue;
                                var cx = 6 + popup.projectLon(c.lon, mapCanvas.width);
                                var cy = 6 + popup.projectLat(c.lat, mapCanvas.height);
                                var dx = mouse.x - cx;
                                var dy = mouse.y - cy;
                                var d2 = dx * dx + dy * dy;
                                if (d2 < bestDist) { bestDist = d2; best = c; }
                            }
                            if (best) popup.pickCity(best);
                        }
                    }
                }

                // Active location selector button → Locations tab
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Text {
                        text: "AUSGANGSSTANDORT"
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
                                text: popup.location.length > 0 ? popup.location : "Standort wählen …"
                                color: Theme.text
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

                Repeater {
                    model: popup.filteredCities.slice(0, 40)

                    Rectangle {
                        id: cityRow
                        required property var modelData
                        readonly property bool isCurrent: popup.cityMatchesCurrent(cityRow.modelData)
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: Theme.radiusSm
                        color: cityRow.isCurrent ? Theme.surfaceActive : (cMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.color: cityRow.isCurrent ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 11
                            anchors.rightMargin: 11
                            spacing: 8

                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: cityRow.isCurrent ? Theme.accent : Theme.textDim
                            }
                            Text {
                                Layout.fillWidth: true
                                text: cityRow.modelData.label
                                color: cityRow.isCurrent ? Theme.text : Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: cityRow.isCurrent ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                            Text {
                                text: String(cityRow.modelData.cityCode || "").toUpperCase()
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            }
                        }

                        MouseArea {
                            id: cMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                popup.pickCity(cityRow.modelData);
                                popup.activeTab = "overview";
                            }
                        }
                    }
                }
            }

            // === TAB 3: Konto ===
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
                            visible: popup.version.length > 0
                            Layout.fillWidth: true
                            Text { text: "Mullvad CLI"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); Layout.fillWidth: true }
                            Text { text: popup.version; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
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
