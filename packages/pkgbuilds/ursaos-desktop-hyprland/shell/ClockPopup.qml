// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Calendar Popup — Raycast-refined floating card.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: popup
    required property var shellRoot

    visible: shellRoot.activePopup === "clock"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1

    property real reveal: 0
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    readonly property int todayYear: new Date().getFullYear()
    readonly property int todayMonth: new Date().getMonth()
    readonly property int todayDay: new Date().getDate()
    readonly property var monthNames: [
        "Januar", "Februar", "März", "April", "Mai", "Juni",
        "Juli", "August", "September", "Oktober", "November", "Dezember"
    ]

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
        }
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

    function buildCells(y, m) {
        var first = new Date(y, m, 1);
        var startOffset = (first.getDay() + 6) % 7;
        var daysInMonth = new Date(y, m + 1, 0).getDate();
        var prevDays = new Date(y, m, 0).getDate();
        var cells = [];
        for (var i = 0; i < 42; i++) {
            var num = i - startOffset + 1;
            if (num < 1) {
                cells.push({ day: prevDays + num, inMonth: false, isToday: false });
            } else if (num > daysInMonth) {
                cells.push({ day: num - daysInMonth, inMonth: false, isToday: false });
            } else {
                var isT = (y === todayYear && m === todayMonth && num === todayDay);
                cells.push({ day: num, inMonth: true, isToday: isT });
            }
        }
        return cells;
    }

    function shiftMonth(delta) {
        var m = viewMonth + delta;
        var y = viewYear;
        if (m < 0) { m = 11; y--; }
        if (m > 11) { m = 0; y++; }
        viewMonth = m;
        viewYear = y;
    }

    function goToday() {
        viewYear = todayYear;
        viewMonth = todayMonth;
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
        width: 308
        height: card.height
        opacity: popup.reveal
        scale: 0.97 + 0.03 * popup.reveal
        transformOrigin: Item.Top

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

                // Header
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12

                        Rectangle {
                            width: 26; height: 26; radius: Theme.radiusSm
                            color: prevMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "chevron-left"; size: 15; color: Theme.textMuted }
                            MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.shiftMonth(-1) }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: popup.monthNames[popup.viewMonth] + " " + popup.viewYear
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            width: 26; height: 26; radius: Theme.radiusSm
                            color: nextMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "chevron-right"; size: 15; color: Theme.textMuted }
                            MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: popup.shiftMonth(1) }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.margins: 12
                    columns: 7
                    columnSpacing: 2
                    rowSpacing: 4

                    Repeater {
                        model: ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
                        Text {
                            required property string modelData
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: "#72847e"
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                        }
                    }

                    Repeater {
                        model: popup.buildCells(popup.viewYear, popup.viewMonth)
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: modelData.isToday ? Theme.accent : (dayMa.containsMouse && modelData.inMonth ? Theme.borderSubtle : "transparent")

                            Text {
                                anchors.centerIn: parent
                                text: String(parent.modelData.day)
                                color: parent.modelData.isToday
                                       ? Theme.accentText
                                       : (parent.modelData.inMonth ? Theme.text : "#475651")
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                font.weight: parent.modelData.isToday ? Font.Bold : Font.Normal
                            }

                            MouseArea { id: dayMa; anchors.fill: parent; hoverEnabled: true }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Footer action bar
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12

                        RowLayout {
                            spacing: 6
                            Rectangle { width: 6; height: 6; radius: 3; color: Theme.gold }
                            Text {
                                text: "Heute"
                                color: "#72847e"
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            height: 22
                            width: todayLbl.implicitWidth + 16
                            radius: Theme.radiusSm
                            color: todayMa.containsMouse ? "#222f2b" : "transparent"
                            Text {
                                id: todayLbl
                                anchors.centerIn: parent
                                text: popup.todayDay + ". " + popup.monthNames[popup.todayMonth]
                                color: Theme.accent
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: todayMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.goToday()
                            }
                        }
                    }
                }
            }
        }
    }
}
