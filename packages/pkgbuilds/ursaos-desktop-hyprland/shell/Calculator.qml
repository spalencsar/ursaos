// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Calculator — linear 2-column calculator with history & unit conversion.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "calculator"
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
    property string activePage: "std" // "std" | "units" | "history"
    property string expr: ""
    property string liveResult: "0"
    property bool copiedFlash: false
    property var history: []

    // Unit conversion state
    property string unitCat: "length" // "length" | "weight" | "temp" | "data"
    property string unitInput: "1"
    property string unitFrom: "km"
    property string unitTo: "mi"

    readonly property var unitCats: ({
        "length": { label: "Länge", units: ["mm", "cm", "m", "km", "in", "ft", "mi"], defFrom: "km", defTo: "mi" },
        "weight": { label: "Gewicht", units: ["g", "kg", "t", "oz", "lb"], defFrom: "kg", defTo: "lb" },
        "temp": { label: "Temperatur", units: ["°C", "°F", "K"], defFrom: "°C", defTo: "°F" },
        "data": { label: "Daten", units: ["B", "KB", "MB", "GB", "TB"], defFrom: "GB", defTo: "MB" }
    })

    function pageTitle(id) {
        if (id === "std") return "Standard";
        if (id === "units") return "Einheiten";
        if (id === "history") return "Verlauf";
        return "Rechner";
    }

    function evalExpr(raw) {
        var s = String(raw || "").trim()
            .replace(/,/g, ".")
            .replace(/×/g, "*")
            .replace(/÷/g, "/")
            .replace(/−/g, "-")
            .replace(/\^/g, "**");
        if (!s) return "0";
        if (!/^[0-9+\-*/().\s%]+$/.test(s.replace(/\*\*/g, ""))) return "Fehler";
        try {
            var val = Function("\"use strict\"; return (" + s + ");")();
            if (typeof val !== "number" || !isFinite(val)) return "Fehler";
            var rounded = Math.round(val * 1e10) / 1e10;
            return String(rounded).replace(".", ",");
        } catch (e) {
            return "…";
        }
    }

    function appendToken(tok) {
        if (tok === "C") {
            expr = "";
            liveResult = "0";
            return;
        }
        if (tok === "⌫") {
            expr = expr.slice(0, -1);
            liveResult = evalExpr(expr);
            return;
        }
        if (tok === "=") {
            var r = evalExpr(expr);
            if (r !== "Fehler" && r !== "…" && expr.trim().length > 0) {
                var h = win.history.slice(0, 29);
                h.unshift({ expr: expr.trim(), result: r });
                win.history = h;
                expr = r;
                liveResult = r;
            }
            return;
        }
        expr += tok;
        liveResult = evalExpr(expr);
    }

    function copyText(txt) {
        Quickshell.execDetached(["sh", "-c", "printf '%s' " + "'" + String(txt).replace(/'/g, "'\\''") + "' | wl-copy"]);
        copiedFlash = true;
        copyTimer.restart();
    }

    function convertUnit() {
        var v = parseFloat(String(unitInput || "0").replace(",", "."));
        if (isNaN(v)) return "—";
        var f = unitFrom;
        var t = unitTo;
        var out = v;
        if (unitCat === "length") {
            var lm = { mm: 0.001, cm: 0.01, m: 1, km: 1000, "in": 0.0254, ft: 0.3048, mi: 1609.344 };
            out = v * (lm[f] || 1) / (lm[t] || 1);
        } else if (unitCat === "weight") {
            var wm = { g: 1, kg: 1000, t: 1000000, oz: 28.349523125, lb: 453.59237 };
            out = v * (wm[f] || 1) / (wm[t] || 1);
        } else if (unitCat === "data") {
            var dm = { B: 1, KB: 1024, MB: 1048576, GB: 1073741824, TB: 1099511627776 };
            out = v * (dm[f] || 1) / (dm[t] || 1);
        } else if (unitCat === "temp") {
            var c = v;
            if (f === "°F") c = (v - 32) * 5 / 9;
            else if (f === "K") c = v - 273.15;
            if (t === "°F") out = c * 9 / 5 + 32;
            else if (t === "K") out = c + 273.15;
            else out = c;
        }
        var rounded = Math.round(out * 1e6) / 1e6;
        return String(rounded).replace(".", ",");
    }

    Timer {
        id: copyTimer
        interval: 1200
        repeat: false
        onTriggered: win.copiedFlash = false
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            openAnim.restart();
            if (activePage === "std") Qt.callLater(function() { exprInput.forceActiveFocus(); });
        }
    }

    NumberAnimation {
        id: openAnim
        target: win
        property: "reveal"
        from: 0
        to: 1
        duration: 140
        easing.type: Easing.OutCubic
    }

    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: win.reveal
        MouseArea { anchors.fill: parent; onClicked: win.shellRoot.activePopup = "" }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(640, parent.width - 48)
        height: Math.min(440, parent.height - 64)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // Left Sidebar
            Rectangle {
                Layout.preferredWidth: 184
                Layout.fillHeight: true
                radius: Theme.radiusLg
                color: Theme.bg

                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: 18
                    color: parent.color
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 6
                        spacing: 8
                        Text { text: "="; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 16 + Theme.fontOffset); font.weight: Font.Bold }
                        Text { text: "Rechner"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                    }

                    Text {
                        text: "MODUS"
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                        Layout.leftMargin: 10
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "std", label: "Standard", icon: "grid" },
                                { id: "units", label: "Einheiten", icon: "refresh" },
                                { id: "history", label: "Verlauf", icon: "clock" }
                            ]

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: win.activePage === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: Theme.radiusSm
                                color: selected ? Theme.surfaceActive : (navMa.containsMouse ? Theme.surface : "transparent")
                                border.color: selected ? Theme.border : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 9
                                    Icon { name: navItem.modelData.icon; size: 14; color: navItem.selected ? Theme.accent : Theme.textMuted }
                                    Text { text: navItem.modelData.label; color: navItem.selected ? Theme.text : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset); font.weight: navItem.selected ? Font.DemiBold : Font.Medium; Layout.fillWidth: true }
                                }

                                MouseArea {
                                    id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.activePage = navItem.modelData.id;
                                        if (navItem.modelData.id === "std") Qt.callLater(function() { exprInput.forceActiveFocus(); });
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Text {
                        text: win.copiedFlash ? "In Zwischenablage!" : "Klick kopiert Ergebnis"
                        color: win.copiedFlash ? Theme.accent : Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                        Layout.leftMargin: 6
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Area
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Top Header Bar
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 14
                        spacing: 10

                        Text { text: win.pageTitle(win.activePage); color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 16 + Theme.fontOffset); font.weight: Font.DemiBold; Layout.fillWidth: true }

                        Rectangle {
                            visible: win.activePage === "history" && win.history.length > 0
                            Layout.preferredHeight: 26; Layout.preferredWidth: 62; radius: Theme.radiusSm
                            color: clrMa.containsMouse ? Theme.dangerSoft : Theme.surface
                            border.color: clrMa.containsMouse ? Theme.danger : Theme.borderSubtle; border.width: 1
                            Text { anchors.centerIn: parent; text: "Leeren"; color: clrMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                            MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.history = [] }
                        }

                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // PAGE 1: STANDARD CALCULATOR
                ColumnLayout {
                    visible: win.activePage === "std"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 18
                    spacing: 12

                    // Display box
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 82
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: exprInput.activeFocus ? Theme.accent : Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            anchors.topMargin: 10
                            anchors.bottomMargin: 8
                            spacing: 2

                            TextInput {
                                id: exprInput
                                Layout.fillWidth: true
                                text: win.expr
                                horizontalAlignment: TextInput.AlignRight
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                                clip: true
                                onTextEdited: {
                                    win.expr = text;
                                    win.liveResult = win.evalExpr(text);
                                }
                                Keys.onReturnPressed: win.appendToken("=")
                                Keys.onEnterPressed: win.appendToken("=")
                                Keys.onEscapePressed: win.shellRoot.activePopup = ""
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: win.liveResult
                                color: win.liveResult === "Fehler" ? Theme.danger : Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 28
                                font.weight: Font.Medium
                                elide: Text.ElideLeft

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (win.liveResult !== "Fehler" && win.liveResult !== "…") win.copyText(win.liveResult);
                                    }
                                }
                            }
                        }
                    }

                    // 4×5 Keypad
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 4
                        columnSpacing: 7
                        rowSpacing: 7

                        Repeater {
                            model: [
                                "C", "(", ")", "÷",
                                "7", "8", "9", "×",
                                "4", "5", "6", "−",
                                "1", "2", "3", "+",
                                "0", ",", "⌫", "="
                            ]

                            Rectangle {
                                id: kBtn
                                required property string modelData
                                readonly property bool isEq: modelData === "="
                                readonly property bool isOp: "÷×−+()".indexOf(modelData) !== -1
                                readonly property bool isClear: modelData === "C" || modelData === "⌫"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 9
                                color: isEq
                                       ? Theme.accent
                                       : (kMa.containsMouse ? Theme.surfaceHover : (isOp ? Theme.surfaceActive : Theme.surface))
                                border.color: isEq ? Theme.accent : Theme.borderSubtle
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: kBtn.modelData
                                    color: kBtn.isEq ? Theme.accentText : (kBtn.isClear ? Theme.danger : (kBtn.isOp ? Theme.gold : Theme.text))
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 15 + Theme.fontOffset)
                                    font.weight: (kBtn.isEq || kBtn.isOp) ? Font.DemiBold : Font.Normal
                                }

                                MouseArea {
                                    id: kMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.appendToken(kBtn.modelData)
                                }
                            }
                        }
                    }
                }

                // PAGE 2: EINHEITEN
                ColumnLayout {
                    visible: win.activePage === "units"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 20
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: ["length", "weight", "temp", "data"]
                            Rectangle {
                                id: ucChip
                                required property string modelData
                                readonly property bool active: win.unitCat === modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm
                                color: active ? Theme.accentSoft : Theme.surface
                                border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                Text { anchors.centerIn: parent; text: win.unitCats[ucChip.modelData].label; color: ucChip.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.unitCat = ucChip.modelData;
                                        win.unitFrom = win.unitCats[ucChip.modelData].defFrom;
                                        win.unitTo = win.unitCats[ucChip.modelData].defTo;
                                    }
                                }
                            }
                        }
                    }

                    // Input value
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 46; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.border; border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 8
                            TextInput {
                                Layout.fillWidth: true; text: win.unitInput; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 18 + Theme.fontOffset); clip: true
                                onTextEdited: win.unitInput = text
                            }
                            Text { text: win.unitFrom; color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Text { text: "Von:"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); width: 38; height: 26; verticalAlignment: Text.AlignVCenter }
                        Repeater {
                            model: win.unitCats[win.unitCat].units
                            Rectangle {
                                id: fUnit; required property string modelData
                                readonly property bool active: win.unitFrom === modelData
                                width: fuLbl.implicitWidth + 16; height: 26; radius: Theme.radiusSm
                                color: active ? Theme.accentSoft : Theme.surface
                                border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                Text { id: fuLbl; anchors.centerIn: parent; text: fUnit.modelData; color: fUnit.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.unitFrom = fUnit.modelData }
                            }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Text { text: "Nach:"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); width: 38; height: 26; verticalAlignment: Text.AlignVCenter }
                        Repeater {
                            model: win.unitCats[win.unitCat].units
                            Rectangle {
                                id: tUnit; required property string modelData
                                readonly property bool active: win.unitTo === modelData
                                width: tuLbl.implicitWidth + 16; height: 26; radius: Theme.radiusSm
                                color: active ? Theme.accentSoft : Theme.surface
                                border.color: active ? Theme.accent : Theme.borderSubtle; border.width: 1
                                Text { id: tuLbl; anchors.centerIn: parent; text: tUnit.modelData; color: tUnit.active ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.unitTo = tUnit.modelData }
                            }
                        }
                    }

                    // Converted result
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 64; radius: Theme.radiusMd; color: Theme.surface; border.color: Theme.border; border.width: 1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                            Text { text: win.convertUnit(); color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 26; font.weight: Font.Medium; Layout.fillWidth: true; elide: Text.ElideRight }
                            Text { text: win.unitTo; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 14 + Theme.fontOffset) }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.copyText(win.convertUnit()) }
                    }

                    Item { Layout.fillHeight: true }
                }

                // PAGE 3: VERLAUF
                Flickable {
                    visible: win.activePage === "history"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: histCol.implicitHeight + 32
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: histCol
                        width: parent.width - 40
                        x: 20
                        y: 16
                        spacing: 6

                        Text {
                            visible: win.history.length === 0
                            Layout.fillWidth: true; Layout.topMargin: 32; horizontalAlignment: Text.AlignHCenter
                            text: "Noch keine Berechnungen im Verlauf."
                            color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                        }

                        Repeater {
                            model: win.history
                            Rectangle {
                                id: hRow; required property var modelData
                                Layout.fillWidth: true; implicitHeight: 44; radius: 9; color: Theme.surface; border.color: Theme.borderSubtle; border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                    Text { text: hRow.modelData.expr; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 11 + Theme.fontOffset); elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: "= " + hRow.modelData.result; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 13 + Theme.fontOffset); font.weight: Font.DemiBold }
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.copyText(hRow.modelData.result)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
