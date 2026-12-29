// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Weather Popup — responsive Open-Meteo forecast card with
// 2h rain strip, smooth 24h curve, 7-day range bars, 4-metric grid, sun arc
// and geocoding search. Adapts smoothly to any display height (Flickable body).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "weather"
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
    property bool searchMode: false
    property int selectedDay: 0

    // Week min/max for proportional 7-day range bars
    readonly property int weekMin: {
        var days = shellRoot.weatherDays;
        if (!days || days.length === 0) return 0;
        var m = days[0].min;
        for (var i = 1; i < days.length; i++) if (days[i].min < m) m = days[i].min;
        return m;
    }
    readonly property int weekMax: {
        var days = shellRoot.weatherDays;
        if (!days || days.length === 0) return 10;
        var m = days[0].max;
        for (var i = 1; i < days.length; i++) if (days[i].max > m) m = days[i].max;
        return m <= weekMin ? weekMin + 1 : m;
    }

    function uvLabel(uv) {
        if (uv <= 2) return "Niedrig";
        if (uv <= 5) return "Mäßig";
        if (uv <= 7) return "Hoch";
        if (uv <= 10) return "Sehr hoch";
        return "Extrem";
    }

    function aqiLabel(aqi) {
        if (aqi < 0) return "Keine Daten";
        if (aqi <= 20) return "Gut";
        if (aqi <= 40) return "Mäßig";
        if (aqi <= 60) return "Befriedigend";
        if (aqi <= 80) return "Schlecht";
        return "Sehr schlecht";
    }

    function humidityLabel(h) {
        if (h < 35) return "Trocken";
        if (h < 65) return "Angenehm";
        if (h < 82) return "Feucht";
        return "Sehr feucht";
    }

    function currentTimeSubtitle() {
        var now = new Date();
        var days = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"];
        var hh = String(now.getHours()).padStart(2, "0");
        var mm = String(now.getMinutes()).padStart(2, "0");
        var upd = shellRoot.weatherUpdated.length > 0 ? (" · akt. " + shellRoot.weatherUpdated) : "";
        return days[now.getDay()] + " " + hh + ":" + mm + upd;
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            selectedDay = 0;
            bodyFlick.contentY = 0;
            openAnim.restart();
            searchMode = !shellRoot.weatherConfigured;
            if (searchMode) {
                Qt.callLater(function() { searchInput.forceActiveFocus(); });
            } else {
                shellRoot.refreshWeather();
                Qt.callLater(function() {
                    keyScope.forceActiveFocus();
                    curveCanvas.requestPaint();
                    sunCanvas.requestPaint();
                });
            }
        } else {
            searchMode = false;
            searchInput.text = "";
            shellRoot.weatherSearchResults = [];
            shellRoot.weatherSearchError = "";
        }
    }

    onSearchModeChanged: {
        bodyFlick.contentY = 0;
        if (searchMode && visible) {
            Qt.callLater(function() { searchInput.forceActiveFocus(); });
        } else if (visible) {
            Qt.callLater(function() {
                keyScope.forceActiveFocus();
                curveCanvas.requestPaint();
                sunCanvas.requestPaint();
            });
        }
    }

    Connections {
        target: popup.shellRoot
        function onWeatherReadyChanged() {
            curveCanvas.requestPaint();
            sunCanvas.requestPaint();
        }
        function onWeatherHourlyChanged() {
            curveCanvas.requestPaint();
        }
        function onWeatherSunProgressChanged() {
            sunCanvas.requestPaint();
        }
    }

    Connections {
        target: Theme
        function onThemeIdChanged() {
            curveCanvas.requestPaint();
            sunCanvas.requestPaint();
        }
    }

    Timer {
        id: searchDebounce
        interval: 350
        repeat: false
        onTriggered: popup.shellRoot.searchWeatherLocation(searchInput.text)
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

    // Transparent click-outside backdrop
    MouseArea {
        anchors.fill: parent
        onClicked: popup.shellRoot.activePopup = ""
    }

    // Keyboard navigation scope
    Item {
        id: keyScope
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (popup.searchMode && popup.shellRoot.weatherConfigured) {
                popup.searchMode = false;
            } else {
                popup.shellRoot.activePopup = "";
            }
        }
        Keys.onPressed: function(event) {
            if (popup.searchMode) return;
            if (event.key === Qt.Key_O) {
                popup.searchMode = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                popup.shellRoot.refreshWeather();
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                popup.selectedDay = Math.max(0, popup.selectedDay - 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                var maxIdx = Math.max(0, popup.shellRoot.weatherDays.length - 1);
                popup.selectedDay = Math.min(maxIdx, popup.selectedDay + 1);
                event.accepted = true;
            }
        }
    }

    // Responsive floating card container (adapts cleanly to any display height)
    Item {
        id: cardWrap
        readonly property real maxCardHeight: Math.max(260, popup.height - Theme.barHeight - Theme.gapPopup - 16)
        readonly property real activeBodyHeight: (popup.searchMode ? searchCol.implicitHeight : forecastCol.implicitHeight) + 28
        readonly property real desiredCardHeight: headerBar.height + 1 + activeBodyHeight + 1 + footerBar.height

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: Theme.barHeight + Theme.gapPopup
        width: Math.min(408, popup.width - 28)
        height: Math.min(desiredCardHeight, maxCardHeight)
        opacity: popup.reveal
        scale: 0.97 + 0.03 * popup.reveal
        transformOrigin: Item.Top

        Rectangle {
            id: card
            anchors.fill: parent
            radius: Theme.radiusLg
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            MouseArea { anchors.fill: parent }

            // Pinned Header
            Item {
                id: headerBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 54

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: popup.searchMode
                                  ? "Ort wählen"
                                  : (popup.shellRoot.weatherCity.length > 0 ? popup.shellRoot.weatherCity : "Ort wählen")
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 14 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: popup.searchMode
                                  ? "Open-Meteo Geocoding"
                                  : popup.currentTimeSubtitle()
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Search / back button
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: locMa.containsMouse || popup.searchMode ? Theme.surfaceHover : "transparent"
                        Icon {
                            anchors.centerIn: parent
                            name: popup.searchMode ? "chevron-left" : "map-pin"
                            size: 13
                            color: popup.searchMode ? Theme.accent : Theme.textMuted
                        }
                        MouseArea {
                            id: locMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: popup.searchMode = !popup.searchMode
                        }
                    }

                    // Refresh button
                    Rectangle {
                        visible: !popup.searchMode && popup.shellRoot.weatherConfigured
                        width: 26; height: 26; radius: 13
                        color: refMa.containsMouse ? Theme.surfaceHover : "transparent"
                        Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Theme.textMuted }
                        MouseArea {
                            id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: popup.shellRoot.refreshWeather()
                        }
                    }

                    // Close button
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                        Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
                        MouseArea {
                            id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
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

            // Scrollable Middle (zero scroll on tall monitors; smooth scroll on compact laptops)
            Flickable {
                id: bodyFlick
                anchors.top: topDivider.bottom
                anchors.bottom: bottomDivider.top
                anchors.left: parent.left
                anchors.right: parent.right
                clip: true
                interactive: true
                flickableDirection: Flickable.VerticalFlick
                contentWidth: width
                contentHeight: (popup.searchMode ? searchCol.implicitHeight : forecastCol.implicitHeight) + 28
                boundsBehavior: Flickable.StopAtBounds

                // Subtle scroll indicator shown only when content exceeds viewport height
                Rectangle {
                    visible: bodyFlick.contentHeight > bodyFlick.height + 2
                    anchors.right: parent.right
                    anchors.rightMargin: 3
                    y: bodyFlick.height > 0 ? (bodyFlick.contentY / bodyFlick.contentHeight) * bodyFlick.height : 0
                    width: 3
                    height: bodyFlick.height > 0 ? Math.max(24, (bodyFlick.height / bodyFlick.contentHeight) * bodyFlick.height) : 0
                    radius: 2
                    color: Theme.border
                    opacity: 0.75
                    z: 10
                }

                // === Location Search View ===
                ColumnLayout {
                    id: searchCol
                    visible: popup.searchMode
                    width: bodyFlick.width - 28
                    x: 14
                    y: 14
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: searchInput.activeFocus ? Theme.accent : Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 11
                            anchors.rightMargin: 11
                            spacing: 8

                            Icon { name: "search"; size: 14; color: Theme.textDim }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Stadt suchen (z. B. Berlin, Hamburg …)"
                                    color: Theme.textDim
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    visible: searchInput.text.length === 0
                                }

                                TextInput {
                                    id: searchInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    selectionColor: Theme.accentSoft
                                    selectedTextColor: Theme.text
                                    clip: true
                                    onTextChanged: searchDebounce.restart()
                                    Keys.onReturnPressed: {
                                        searchDebounce.stop();
                                        popup.shellRoot.searchWeatherLocation(searchInput.text);
                                    }
                                    Keys.onEscapePressed: {
                                        if (popup.shellRoot.weatherConfigured) {
                                            popup.searchMode = false;
                                        } else {
                                            popup.shellRoot.activePopup = "";
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: searchInput.text.length > 0
                                width: 18; height: 18; radius: 9
                                color: clearMa.containsMouse ? Theme.surfaceHover : "transparent"
                                Icon { anchors.centerIn: parent; name: "close"; size: 11; color: Theme.textDim }
                                MouseArea {
                                    id: clearMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchInput.text = "";
                                        popup.shellRoot.weatherSearchResults = [];
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: popup.shellRoot.weatherSearching
                                 || popup.shellRoot.weatherSearchError.length > 0
                                 || popup.shellRoot.weatherSearchResults.length === 0
                        text: {
                            if (popup.shellRoot.weatherSearching) return "Suche Orte …";
                            if (popup.shellRoot.weatherSearchError.length > 0) return popup.shellRoot.weatherSearchError;
                            if (searchInput.text.trim().length < 2) return "Gib mindestens 2 Zeichen ein. Deine Auswahl wird unter ~/.config/ursaos/plugins/weather/config.json gespeichert.";
                            return "Keine Orte gefunden.";
                        }
                        color: popup.shellRoot.weatherSearchError.length > 0 ? Theme.danger : Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        Layout.leftMargin: 2
                        Layout.rightMargin: 2
                        Layout.bottomMargin: 14
                    }

                    ColumnLayout {
                        visible: popup.shellRoot.weatherSearchResults.length > 0
                        Layout.fillWidth: true
                        Layout.bottomMargin: 14
                        spacing: 4

                        Repeater {
                            model: popup.shellRoot.weatherSearchResults

                            Rectangle {
                                id: resRow
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 46
                                radius: Theme.radiusMd
                                color: resMa.containsMouse ? Theme.surfaceActive : Theme.surface
                                border.color: resMa.containsMouse ? Theme.accent : Theme.borderSubtle
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Icon { name: "map-pin"; size: 13; color: resMa.containsMouse ? Theme.accent : Theme.textDim }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: resRow.modelData.name
                                            color: Theme.text
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: resRow.modelData.subtitle
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Text {
                                        text: Number(resRow.modelData.latitude).toFixed(2) + ", " + Number(resRow.modelData.longitude).toFixed(2)
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    }
                                }

                                MouseArea {
                                    id: resMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        popup.shellRoot.setWeatherLocation(
                                            resRow.modelData.name,
                                            resRow.modelData.latitude,
                                            resRow.modelData.longitude,
                                            resRow.modelData.subtitle
                                        );
                                        popup.searchMode = false;
                                        searchInput.text = "";
                                    }
                                }
                            }
                        }
                    }
                }

                // === Forecast View ===
                ColumnLayout {
                    id: forecastCol
                    visible: !popup.searchMode
                    width: bodyFlick.width - 32
                    x: 16
                    y: 14
                    spacing: 12

                    // 1. Hero temperature + summary
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        Icon {
                            name: popup.shellRoot.weatherIcon
                            size: 40
                            color: popup.shellRoot.weatherIcon === "sun" ? Theme.gold : Theme.accent
                        }

                        Text {
                            text: popup.shellRoot.weatherReady ? (popup.shellRoot.weatherTemp + "°") : "--°"
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: 40
                            font.weight: Font.Light
                            Layout.fillWidth: true
                        }

                        ColumnLayout {
                            spacing: 2
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                text: popup.shellRoot.weatherDesc
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                Layout.alignment: Qt.AlignRight
                            }
                            Text {
                                text: "Gefühlt " + popup.shellRoot.weatherFeels + "°"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                Layout.alignment: Qt.AlignRight
                            }
                            Text {
                                text: "H " + popup.shellRoot.weatherTodayHigh + "°  T " + popup.shellRoot.weatherTodayLow + "°"
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                Layout.alignment: Qt.AlignRight
                            }
                        }
                    }

                    // Plain-text summary & clothing tip
                    ColumnLayout {
                        visible: popup.shellRoot.weatherSummary.length > 0
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: popup.shellRoot.weatherSummary
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: popup.shellRoot.weatherTip.length > 0
                            text: popup.shellRoot.weatherTip
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }

                    // 2. Next 2 hours rain strip
                    Rectangle {
                        visible: popup.shellRoot.weatherNext2h.length > 0
                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 10

                            Text {
                                text: "NÄCHSTE 2 STD."
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                font.letterSpacing: 0.6
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.topMargin: 7
                                Layout.bottomMargin: 7
                                spacing: 3

                                Repeater {
                                    model: popup.shellRoot.weatherNext2h

                                    Item {
                                        id: rainSlot
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: {
                                                var p = Number(rainSlot.modelData.precip || 0);
                                                if (p <= 0) return 2;
                                                return Math.max(4, Math.min(parent.height, (p / 1.5) * parent.height));
                                            }
                                            radius: 2
                                            color: Number(rainSlot.modelData.precip || 0) > 0 ? Theme.accent : Theme.borderSubtle
                                            opacity: Number(rainSlot.modelData.precip || 0) > 0 ? 0.85 : 0.7
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 3. Next 24 hours smooth Bezier curve + precip bars
                    ColumnLayout {
                        visible: popup.shellRoot.weatherHourly.length >= 6
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "NÄCHSTE 24 STUNDEN"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 136
                            radius: Theme.radiusMd
                            color: Theme.surface
                            border.color: Theme.borderSubtle
                            border.width: 1
                            clip: true

                            // Top 3-hour markers (icon + temp)
                            RowLayout {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.topMargin: 8
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 0

                                Repeater {
                                    model: {
                                        var h = popup.shellRoot.weatherHourly;
                                        var picks = [];
                                        for (var i = 0; i < h.length; i += 3) picks.push(h[i]);
                                        return picks.slice(0, 8);
                                    }

                                    ColumnLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Icon {
                                            Layout.alignment: Qt.AlignHCenter
                                            name: parent.modelData.icon
                                            size: 13
                                            color: parent.modelData.icon === "sun" ? Theme.gold : Theme.textMuted
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: parent.modelData.temp + "°"
                                            color: Theme.text
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                        }
                                    }
                                }
                            }

                            // Smooth Bezier curve + precipitation probability bars
                            Canvas {
                                id: curveCanvas
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.topMargin: 44
                                anchors.bottomMargin: 22
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10

                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    var data = popup.shellRoot.weatherHourly;
                                    if (!data || data.length < 2 || width <= 4 || height <= 4) return;

                                    var n = data.length;
                                    var minT = data[0].temp, maxT = data[0].temp;
                                    for (var i = 1; i < n; i++) {
                                        if (data[i].temp < minT) minT = data[i].temp;
                                        if (data[i].temp > maxT) maxT = data[i].temp;
                                    }
                                    if (maxT === minT) { maxT += 1; minT -= 1; }

                                    var stepX = width / (n - 1);

                                    // Precipitation bars along bottom
                                    var barMaxH = Math.max(12, height * 0.34);
                                    ctx.fillStyle = Theme.accentSoft;
                                    for (var b = 0; b < n; b++) {
                                        var prob = Number(data[b].prob || 0);
                                        if (prob <= 0) continue;
                                        var bh = Math.max(2, (prob / 100) * barMaxH);
                                        var bx = b * stepX - Math.max(2, stepX * 0.25);
                                        var bw = Math.max(3, stepX * 0.5);
                                        ctx.fillRect(Math.max(0, bx), height - bh, bw, bh);
                                    }

                                    // Smooth temperature curve points
                                    var pts = [];
                                    var topPad = 6;
                                    var usableH = height - barMaxH * 0.55 - topPad - 6;
                                    for (var p = 0; p < n; p++) {
                                        var norm = (data[p].temp - minT) / (maxT - minT);
                                        pts.push({
                                            x: p * stepX,
                                            y: topPad + (1 - norm) * usableH
                                        });
                                    }

                                    // Bezier line
                                    ctx.beginPath();
                                    ctx.moveTo(pts[0].x, pts[0].y);
                                    for (var j = 1; j < pts.length; j++) {
                                        var xc = (pts[j - 1].x + pts[j].x) * 0.5;
                                        ctx.bezierCurveTo(xc, pts[j - 1].y, xc, pts[j].y, pts[j].x, pts[j].y);
                                    }
                                    ctx.strokeStyle = Theme.accent;
                                    ctx.lineWidth = 2;
                                    ctx.lineCap = "round";
                                    ctx.lineJoin = "round";
                                    ctx.stroke();

                                    // Soft gradient fill under curve
                                    ctx.lineTo(pts[pts.length - 1].x, height);
                                    ctx.lineTo(pts[0].x, height);
                                    ctx.closePath();
                                    var grad = ctx.createLinearGradient(0, topPad, 0, height);
                                    grad.addColorStop(0, Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20));
                                    grad.addColorStop(1, Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.0));
                                    ctx.fillStyle = grad;
                                    ctx.fill();

                                    // Current point dot
                                    ctx.beginPath();
                                    ctx.arc(pts[0].x + 2, pts[0].y, 3.2, 0, Math.PI * 2);
                                    ctx.fillStyle = Theme.text;
                                    ctx.fill();
                                    ctx.lineWidth = 1.5;
                                    ctx.strokeStyle = Theme.surface;
                                    ctx.stroke();
                                }
                            }

                            // Bottom 3-hour time labels
                            RowLayout {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottomMargin: 5
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 0

                                Repeater {
                                    model: {
                                        var h = popup.shellRoot.weatherHourly;
                                        var picks = [];
                                        for (var i = 0; i < h.length; i += 3) picks.push(h[i]);
                                        return picks.slice(0, 8);
                                    }

                                    Text {
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData.label
                                        color: index === 0 ? Theme.text : Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                        font.weight: index === 0 ? Font.DemiBold : Font.Normal
                                    }
                                }
                            }
                        }
                    }

                    // 4. 7-day forecast with proportional range bars
                    ColumnLayout {
                        visible: popup.shellRoot.weatherDays.length > 0
                        Layout.fillWidth: true
                        spacing: 3

                        Repeater {
                            model: popup.shellRoot.weatherDays

                            Rectangle {
                                id: dayRow
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: Theme.radiusSm
                                color: dayRow.index === popup.selectedDay
                                       ? Theme.surfaceHover
                                       : (dayMa.containsMouse ? Theme.surface : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        Layout.preferredWidth: 42
                                        text: dayRow.modelData.day
                                        color: dayRow.index === 0 ? Theme.text : Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                        font.weight: dayRow.index === 0 ? Font.DemiBold : Font.Normal
                                    }

                                    Icon {
                                        name: dayRow.modelData.icon
                                        size: 14
                                        color: dayRow.modelData.icon === "sun" ? Theme.gold : Theme.textMuted
                                    }

                                    Text {
                                        Layout.preferredWidth: 32
                                        horizontalAlignment: Text.AlignRight
                                        text: (dayRow.modelData.prob > 0 ? (dayRow.modelData.prob + "%") : "")
                                        color: Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                    }

                                    Text {
                                        Layout.preferredWidth: 24
                                        horizontalAlignment: Text.AlignRight
                                        text: dayRow.modelData.min + "°"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    }

                                    // Proportional week range track
                                    Rectangle {
                                        id: track
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 5
                                        radius: 3
                                        color: Theme.surfaceActive

                                        readonly property real span: Math.max(1, popup.weekMax - popup.weekMin)
                                        readonly property real startFrac: (dayRow.modelData.min - popup.weekMin) / span
                                        readonly property real endFrac: (dayRow.modelData.max - popup.weekMin) / span

                                        Rectangle {
                                            x: track.startFrac * track.width
                                            width: Math.max(6, (track.endFrac - track.startFrac) * track.width)
                                            height: track.height
                                            radius: 3
                                            color: dayRow.index === 0 ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.72)
                                        }

                                        // Current temperature marker dot on Today
                                        Rectangle {
                                            visible: dayRow.index === 0 && popup.shellRoot.weatherReady
                                            width: 9; height: 9; radius: 5
                                            y: -2
                                            x: Math.max(0, Math.min(track.width - width,
                                                ((popup.shellRoot.weatherTemp - popup.weekMin) / track.span) * track.width - width / 2))
                                            color: Theme.text
                                            border.color: Theme.bg
                                            border.width: 2
                                        }
                                    }

                                    Text {
                                        Layout.preferredWidth: 24
                                        horizontalAlignment: Text.AlignRight
                                        text: dayRow.modelData.max + "°"
                                        color: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                    }
                                }

                                MouseArea {
                                    id: dayMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popup.selectedDay = dayRow.index
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                    // 5. 4-metric compact grid
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Wind
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: "WIND"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.letterSpacing: 0.5 }
                            RowLayout {
                                spacing: 4
                                Text {
                                    text: popup.shellRoot.weatherWind + " km/h"
                                    color: Theme.text
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: "↑"
                                    color: Theme.accent
                                    font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                    rotation: (popup.shellRoot.weatherWindDir + 180) % 360
                                }
                            }
                            Text {
                                text: popup.shellRoot.weatherWindCompass + ", Böen " + popup.shellRoot.weatherWindGusts
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Humidity
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: "FEUCHTE"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.letterSpacing: 0.5 }
                            Text {
                                text: popup.shellRoot.weatherHumidity + " %"
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: popup.humidityLabel(popup.shellRoot.weatherHumidity) + ", Tau " + popup.shellRoot.weatherDewPoint + "°"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // UV
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: "UV HEUTE"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.letterSpacing: 0.5 }
                            Text {
                                text: String(popup.shellRoot.weatherUvMax)
                                color: popup.shellRoot.weatherUvMax >= 6 ? Theme.gold : Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: popup.uvLabel(popup.shellRoot.weatherUvMax)
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                            }
                        }

                        // Air quality
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: "LUFT"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.letterSpacing: 0.5 }
                            Text {
                                text: popup.shellRoot.weatherAqi >= 0 ? String(popup.shellRoot.weatherAqi) : "—"
                                color: popup.shellRoot.weatherAqi >= 0 && popup.shellRoot.weatherAqi <= 20 ? Theme.accent : Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: popup.aqiLabel(popup.shellRoot.weatherAqi)
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // 6. Sun arc + sunrise/sunset/daylight
                    ColumnLayout {
                        visible: popup.shellRoot.weatherSunrise.length > 0 && popup.shellRoot.weatherSunset.length > 0
                        Layout.fillWidth: true
                        Layout.bottomMargin: 14
                        spacing: 4

                        Canvas {
                            id: sunCanvas
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34

                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                if (width <= 20) return;

                                var padX = 24;
                                var span = width - padX * 2;
                                var baseY = height - 4;
                                var arcH = height - 12;

                                // Dotted arc
                                ctx.setLineDash([2, 4]);
                                ctx.beginPath();
                                ctx.moveTo(padX, baseY);
                                ctx.quadraticCurveTo(width / 2, baseY - arcH * 1.9, width - padX, baseY);
                                ctx.strokeStyle = Theme.border;
                                ctx.lineWidth = 1.2;
                                ctx.stroke();
                                ctx.setLineDash([]);

                                // Sun position dot along quadratic curve
                                var t = popup.shellRoot.weatherSunProgress;
                                if (t >= 0 && t <= 1) {
                                    var x0 = padX, y0 = baseY;
                                    var x1 = width / 2, y1 = baseY - arcH * 1.9;
                                    var x2 = width - padX, y2 = baseY;
                                    var mt = 1 - t;
                                    var sx = mt * mt * x0 + 2 * mt * t * x1 + t * t * x2;
                                    var sy = mt * mt * y0 + 2 * mt * t * y1 + t * t * y2;

                                    ctx.beginPath();
                                    ctx.arc(sx, sy, 6, 0, Math.PI * 2);
                                    ctx.fillStyle = Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.25);
                                    ctx.fill();

                                    ctx.beginPath();
                                    ctx.arc(sx, sy, 3.8, 0, Math.PI * 2);
                                    ctx.fillStyle = Theme.gold;
                                    ctx.fill();
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "↑ " + popup.shellRoot.weatherSunrise
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: popup.shellRoot.weatherDaylightText
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                            Text {
                                text: popup.shellRoot.weatherSunset + " ↓"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }
                    }

                    // Bottom padding when sun arc is hidden
                    Item {
                        visible: !(popup.shellRoot.weatherSunrise.length > 0 && popup.shellRoot.weatherSunset.length > 0)
                        Layout.preferredHeight: 6
                    }
                }
            }

            Rectangle {
                id: bottomDivider
                anchors.bottom: footerBar.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Theme.borderSubtle
            }

            // Pinned Footer
            Item {
                id: footerBar
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 32

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10

                    Text {
                        text: "Open-Meteo"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        Layout.fillWidth: true
                    }

                    Text {
                        visible: !popup.searchMode
                        text: "↑↓ Tage   r neu   o Ort"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                    }
                }
            }
        }
    }
}
