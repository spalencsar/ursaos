// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Weather Popup — calm Open-Meteo card with geocoding search and 5-day forecast.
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
    WlrLayershell.keyboardFocus: searchMode ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property real reveal: 0
    property bool searchMode: false

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
            searchMode = !shellRoot.weatherConfigured;
            if (searchMode) {
                Qt.callLater(function() { searchInput.forceActiveFocus(); });
            } else {
                shellRoot.refreshWeather();
            }
        } else {
            searchMode = false;
            searchInput.text = "";
            shellRoot.weatherSearchResults = [];
            shellRoot.weatherSearchError = "";
        }
    }

    onSearchModeChanged: {
        if (searchMode && visible) {
            Qt.callLater(function() { searchInput.forceActiveFocus(); });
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

    Item {
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: Theme.barHeight + Theme.gapPopup
        width: 348
        height: card.height
        opacity: popup.reveal
        scale: 0.97 + 0.03 * popup.reveal
        transformOrigin: Item.Top

        Rectangle {
            id: card
            width: parent.width
            height: col.implicitHeight
            radius: 16
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: col
                width: parent.width
                spacing: 0

                // Header
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 6

                        // Clickable city button to toggle location search
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: 9
                            color: cityMa.containsMouse || popup.searchMode ? Theme.surfaceHover : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 7

                                Icon {
                                    name: "map-pin"
                                    size: 13
                                    color: popup.searchMode ? Theme.accent : Theme.gold
                                }

                                Text {
                                    text: popup.searchMode
                                          ? "Ort wählen"
                                          : (popup.shellRoot.weatherCity.length > 0 ? popup.shellRoot.weatherCity : "Ort wählen")
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Icon {
                                    name: popup.searchMode ? "chevron-left" : "search"
                                    size: 12
                                    color: Theme.textDim
                                }
                            }

                            MouseArea {
                                id: cityMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.searchMode = !popup.searchMode
                            }
                        }

                        Rectangle {
                            visible: !popup.searchMode && popup.shellRoot.weatherConfigured
                            width: 24; height: 24; radius: 12
                            color: refMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Theme.textMuted }
                            MouseArea {
                                id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.shellRoot.refreshWeather()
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

                // Location Search View (Open-Meteo Geocoding)
                ColumnLayout {
                    visible: popup.searchMode
                    Layout.fillWidth: true
                    Layout.margins: 14
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 10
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
                                    font.pixelSize: 12
                                    visible: searchInput.text.length === 0
                                }

                                TextInput {
                                    id: searchInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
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

                    // Status message
                    Text {
                        visible: popup.shellRoot.weatherSearching
                                 || popup.shellRoot.weatherSearchError.length > 0
                                 || popup.shellRoot.weatherSearchResults.length === 0
                        text: {
                            if (popup.shellRoot.weatherSearching) return "Suche Orte …";
                            if (popup.shellRoot.weatherSearchError.length > 0) return popup.shellRoot.weatherSearchError;
                            if (searchInput.text.trim().length < 2) return "Gib mindestens 2 Zeichen ein. Deine Auswahl wird unter ~/.local/state/ursaos/weather.json gespeichert.";
                            return "Keine Orte gefunden.";
                        }
                        color: popup.shellRoot.weatherSearchError.length > 0 ? Theme.danger : Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        Layout.leftMargin: 2
                        Layout.rightMargin: 2
                    }

                    // Geocoding result rows
                    ColumnLayout {
                        visible: popup.shellRoot.weatherSearchResults.length > 0
                        Layout.fillWidth: true
                        spacing: 4

                        Repeater {
                            model: popup.shellRoot.weatherSearchResults

                            Rectangle {
                                id: resRow
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 46
                                radius: 10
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
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: resRow.modelData.subtitle
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Text {
                                        text: Number(resRow.modelData.latitude).toFixed(2) + ", " + Number(resRow.modelData.longitude).toFixed(2)
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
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

                // Forecast View
                ColumnLayout {
                    visible: !popup.searchMode
                    Layout.fillWidth: true
                    Layout.margins: 14
                    spacing: 12

                    // Hero current weather card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 92
                        radius: 13
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 14

                            Icon {
                                name: popup.shellRoot.weatherIcon
                                size: 36
                                color: popup.shellRoot.weatherIcon === "sun" ? Theme.gold : Theme.accent
                            }

                            ColumnLayout {
                                spacing: 1
                                Layout.fillWidth: true
                                Text {
                                    text: popup.shellRoot.weatherReady ? (popup.shellRoot.weatherTemp + "°") : "--°"
                                    color: Theme.text
                                    font.family: Theme.fontSans
                                    font.pixelSize: 36
                                    font.weight: Font.Light
                                }
                                Text {
                                    text: popup.shellRoot.weatherDesc
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Compact right stats
                            ColumnLayout {
                                spacing: 5
                                Layout.alignment: Qt.AlignVCenter

                                Text {
                                    text: "Gefühlt " + popup.shellRoot.weatherFeels + "°"
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    Layout.alignment: Qt.AlignRight
                                }
                                RowLayout {
                                    spacing: 4
                                    Layout.alignment: Qt.AlignRight
                                    Icon { name: "wind"; size: 11; color: Theme.textDim }
                                    Text { text: popup.shellRoot.weatherWind + " km/h"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
                                }
                                RowLayout {
                                    spacing: 4
                                    Layout.alignment: Qt.AlignRight
                                    Icon { name: "droplet"; size: 11; color: Theme.accent }
                                    Text { text: popup.shellRoot.weatherHumidity + "%"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
                                }
                            }
                        }
                    }

                    // 5-day forecast row
                    RowLayout {
                        visible: popup.shellRoot.weatherDays.length > 0
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: popup.shellRoot.weatherDays

                            Rectangle {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: 82
                                radius: 11
                                color: index === 0 ? Theme.surfaceActive : Theme.surface
                                border.color: index === 0 ? Theme.accent : Theme.borderSubtle
                                border.width: 1

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: parent.parent.modelData.day
                                        color: parent.parent.index === 0 ? Theme.accent : Theme.textMuted
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                    }

                                    Icon {
                                        Layout.alignment: Qt.AlignHCenter
                                        name: parent.parent.modelData.icon
                                        size: 18
                                        color: parent.parent.modelData.icon === "sun" ? Theme.gold : Theme.text
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: parent.parent.modelData.max + "°  " + parent.parent.modelData.min + "°"
                                        color: Theme.text
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Footer
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14

                        Text {
                            text: "Open-Meteo · CC BY 4.0"
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            Layout.fillWidth: true
                        }

                        Text {
                            text: popup.shellRoot.weatherUpdated.length > 0 ? ("Aktualisiert " + popup.shellRoot.weatherUpdated) : (popup.shellRoot.weatherConfigured ? "Lade …" : "Kein Ort")
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }
}
