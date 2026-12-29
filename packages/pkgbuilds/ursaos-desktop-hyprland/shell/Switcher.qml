// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Übersicht / Window Switcher (Super+Tab).
// Strict §3.14 linear 2-column layout with cross-workspace previews (WS 1–5).
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "switcher"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: -1

    property real reveal: 0
    property int filterWs: 0 // 0 = Alle Workspaces, 1..5 = specific WS
    property var windows: []
    property int selectedIndex: 0
    property int initialStep: 1

    function iconForClass(cls) {
        var c = String(cls || "").toLowerCase();
        if (c.indexOf("kitty") !== -1 || c.indexOf("alacritty") !== -1 || c.indexOf("foot") !== -1) return "command";
        if (c.indexOf("files") !== -1 || c.indexOf("nautilus") !== -1 || c.indexOf("dolphin") !== -1 || c === "org.quickshell") return "grid";
        if (c.indexOf("firefox") !== -1 || c.indexOf("chromium") !== -1 || c.indexOf("chrome") !== -1) return "globe";
        if (c.indexOf("bearwave") !== -1 || c.indexOf("spotify") !== -1) return "music";
        if (c.indexOf("bearhub") !== -1) return "settings";
        return "monitor";
    }

    function shortClass(cls, title) {
        var c = String(cls || "App");
        var t = String(title || "").toLowerCase();
        if (c === "org.quickshell" && t.indexOf("dateien") !== -1) return "UrsaOS Dateien";
        if (c === "org.quickshell") return "UrsaOS";
        if (c.toLowerCase().indexOf("firefox") !== -1) return "Firefox";
        if (c.toLowerCase() === "kitty") return "Terminal";
        return c;
    }

    function normAddr(a) {
        return String(a || "").toLowerCase().replace(/^0x/, "");
    }

    function findWaylandToplevel(addr) {
        var want = win.normAddr(addr);
        var vals = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        for (var i = 0; i < vals.length; i++) {
            var t = vals[i];
            if (t && win.normAddr(t.address) === want) return t.wayland || null;
        }
        return null;
    }

    function countForWs(wsId) {
        if (wsId === 0) return win.windows.length;
        var n = 0;
        for (var i = 0; i < win.windows.length; i++) {
            if (win.windows[i].wsId === wsId) n++;
        }
        return n;
    }

    function filteredWindows() {
        if (win.filterWs === 0) return win.windows;
        var out = [];
        for (var i = 0; i < win.windows.length; i++) {
            if (win.windows[i].wsId === win.filterWs) out.push(win.windows[i]);
        }
        return out;
    }

    function refresh(step) {
        win.initialStep = (step !== undefined) ? step : 1;
        if (!clientsProc.running) clientsProc.running = true;
    }

    function cycle(delta) {
        var list = win.filteredWindows();
        if (list.length === 0) return;
        win.selectedIndex = (win.selectedIndex + delta + list.length) % list.length;
    }

    function activateSelected() {
        var list = win.filteredWindows();
        if (list.length === 0) {
            if (win.filterWs > 0) {
                var ws = win.filterWs;
                win.shellRoot.activePopup = "";
                Hyprland.dispatch("hl.dsp.focus({ workspace = " + ws + " })");
            } else {
                win.shellRoot.activePopup = "";
            }
            return;
        }
        var target = list[Math.min(win.selectedIndex, list.length - 1)];
        win.shellRoot.activePopup = "";
        if (target && target.address) {
            // Switch workspace first if needed, then focus exact window
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + target.wsId + " })");
            Hyprland.dispatch('hl.dsp.focus({ window = "address:' + target.address + '" })');
        }
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            filterWs = 0;
            openAnim.restart();
            win.refresh(win.shellRoot.switcherStep || 1);
            keyCatcher.forceActiveFocus();
        }
    }

    NumberAnimation {
        id: openAnim
        target: win
        property: "reveal"
        from: 0
        to: 1
        duration: 130
        easing.type: Easing.OutCubic
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var arr = JSON.parse(this.text || "[]") || [];
                    var filtered = [];
                    for (var i = 0; i < arr.length; i++) {
                        var w = arr[i];
                        if (!w.mapped || w.hidden) continue;
                        var wsId = (w.workspace && w.workspace.id) ? w.workspace.id : 1;
                        if (wsId < 1) continue;
                        filtered.push({
                            address: w.address,
                            cls: w.class || "",
                            title: (w.title && w.title.length > 0) ? w.title : (w.class || "Fenster"),
                            wsId: wsId,
                            mru: (w.focusHistoryID !== undefined) ? w.focusHistoryID : 999
                        });
                    }
                    // MRU ordering across ALL workspaces
                    filtered.sort(function(a, b) { return a.mru - b.mru; });
                    win.windows = filtered;
                    if (filtered.length > 1) {
                        win.selectedIndex = (win.initialStep < 0) ? (filtered.length - 1) : 1;
                    } else {
                        win.selectedIndex = 0;
                    }
                } catch (e) {
                    win.windows = [];
                }
            }
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onReleased: function(event) {
            // Classic Cmd+Tab / Alt+Tab behavior: releasing Super switches immediately.
            if (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta) {
                win.activateSelected();
                event.accepted = true;
            }
        }
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                win.shellRoot.activePopup = "";
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                win.activateSelected();
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                win.cycle((event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                win.cycle(-1);
                event.accepted = true;
            } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
                win.filterWs = event.key - Qt.Key_0;
                win.selectedIndex = 0;
            } else if (event.key === Qt.Key_0 || event.key === Qt.Key_A) {
                win.filterWs = 0;
                win.selectedIndex = 0;
            }
        }
    }

    // Subtle dim backdrop
    Rectangle {
        anchors.fill: parent
        color: "#52000000"
        opacity: win.reveal
        MouseArea { anchors.fill: parent; onClicked: win.shellRoot.activePopup = "" }
    }

    // Outer §3.14 rounded 2-column window (zero hard shadows)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(960, parent.width - 56)
        height: Math.min(560, parent.height - 72)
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

            // Left Sidebar (§3.14)
            Rectangle {
                Layout.preferredWidth: 214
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
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 8
                        spacing: 8
                        Icon { name: "grid"; size: 15; color: Theme.accent }
                        Text { text: "Übersicht"; color: Theme.text; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 14 + Theme.fontOffset); font.weight: Font.DemiBold }
                    }

                    Text {
                        text: "WORKSPACES"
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
                                { id: 0, label: "Alle Workspaces" },
                                { id: 1, label: "Workspace 1" },
                                { id: 2, label: "Workspace 2" },
                                { id: 3, label: "Workspace 3" },
                                { id: 4, label: "Workspace 4" },
                                { id: 5, label: "Workspace 5" }
                            ]

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: win.filterWs === modelData.id
                                readonly property bool isLiveWs: Hyprland.focusedWorkspace !== null && modelData.id > 0 && Hyprland.focusedWorkspace.id === modelData.id
                                readonly property int cnt: win.countForWs(modelData.id)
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
                                    spacing: 8

                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        color: navItem.isLiveWs ? Theme.accent : (navItem.cnt > 0 ? Theme.textMuted : Theme.border)
                                    }

                                    Text {
                                        text: navItem.modelData.label
                                        color: navItem.selected ? Theme.text : (navItem.cnt > 0 || navItem.modelData.id === 0 ? Theme.textMuted : Theme.textDim)
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                        font.weight: navItem.selected ? Font.DemiBold : Font.Medium
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 18
                                        Layout.preferredWidth: cLbl.implicitWidth + 10
                                        radius: 9
                                        color: navItem.selected ? Theme.accentSoft : Theme.surface
                                        Text {
                                            id: cLbl
                                            anchors.centerIn: parent
                                            text: String(navItem.cnt)
                                            color: navItem.selected ? Theme.accent : Theme.textDim
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.filterWs = navItem.modelData.id;
                                        win.selectedIndex = 0;
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Compact keyboard hint card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: hintCol.implicitHeight + 18
                        radius: Theme.radiusMd
                        color: Theme.surface
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            id: hintCol
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 4
                            RowLayout { Layout.fillWidth: true; Text { text: "Tab / Pfeile"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); Layout.fillWidth: true } Text { text: "Auswählen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) } }
                            RowLayout { Layout.fillWidth: true; Text { text: "Super lösen"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); Layout.fillWidth: true } Text { text: "Wechseln"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) } }
                            RowLayout { Layout.fillWidth: true; Text { text: "1–5 / A"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); Layout.fillWidth: true } Text { text: "Filter"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) } }
                            RowLayout { Layout.fillWidth: true; Text { text: "Esc"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); Layout.fillWidth: true } Text { text: "Schließen"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset) } }
                        }
                    }
                }
            }

            // 1px vertical divider (§3.14)
            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.borderSubtle }

            // Right Content Panel (§3.14)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Top Header Bar (54px, strictly flush right ×)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 14
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: false
                            spacing: 1
                            Text {
                                text: win.filterWs === 0 ? "Alle Workspaces" : ("Workspace " + win.filterWs)
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 15 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            Text {
                                readonly property int n: win.filteredWindows().length
                                text: n === 1 ? "1 offenes Fenster" : (n + " offene Fenster")
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Quick switch to filtered workspace
                        Rectangle {
                            visible: win.filterWs > 0
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 126
                            radius: Theme.radiusSm
                            color: Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: "Zu WS " + win.filterWs + " wechseln"
                                color: Theme.accentText
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var ws = win.filterWs;
                                    win.shellRoot.activePopup = "";
                                    Hyprland.dispatch("hl.dsp.focus({ workspace = " + ws + " })");
                                }
                            }
                        }

                        // Refresh
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSm
                            color: refMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            Icon { anchors.centerIn: parent; name: "refresh"; size: 12; color: Theme.textMuted }
                            MouseArea { id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.refresh(win.initialStep) }
                        }

                        // Circular close button flush right (§3.14)
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: closeMa.containsMouse ? Theme.surfaceHover : "transparent"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Theme.textMuted }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.shellRoot.activePopup = "" }
                        }
                    }
                }

                // 1px horizontal divider (§3.14)
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

                // Window Preview Grid across all workspaces
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: previewGrid.implicitHeight + 36

                    GridLayout {
                        id: previewGrid
                        x: 18
                        y: 18
                        width: parent.width - 36
                        columns: Math.max(1, Math.min(3, Math.floor((width + 14) / 224)))
                        columnSpacing: 14
                        rowSpacing: 14
                        visible: win.filteredWindows().length > 0

                        Repeater {
                            model: win.filteredWindows()

                            Rectangle {
                                id: tile
                                required property var modelData
                                required property int index
                                readonly property bool selected: index === win.selectedIndex
                                readonly property var waylandSource: win.findWaylandToplevel(modelData.address)
                                readonly property bool isOnActiveWs: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === modelData.wsId
                                Layout.fillWidth: true
                                Layout.preferredHeight: 174
                                radius: Theme.radiusMd
                                color: selected ? Theme.surfaceActive : (tMa.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.color: selected ? Theme.accent : Theme.borderSubtle
                                border.width: selected ? 2 : 1
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    // Live preview / styled fallback frame
                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Rectangle {
                                            id: thumbMask
                                            anchors.fill: parent
                                            radius: Theme.radiusSm
                                            color: Theme.bg
                                            visible: false
                                            layer.enabled: true
                                        }

                                        Item {
                                            anchors.fill: parent
                                            layer.enabled: true
                                            layer.effect: MultiEffect {
                                                maskEnabled: true
                                                maskSource: thumbMask
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                color: Theme.bg
                                            }

                                            ScreencopyView {
                                                id: livePreview
                                                anchors.fill: parent
                                                captureSource: tile.waylandSource
                                                live: win.visible && tile.waylandSource !== null && tile.isOnActiveWs
                                                paintCursor: false
                                                visible: tile.waylandSource !== null && tile.isOnActiveWs
                                            }

                                            // Clean fallback card for background workspaces without a live frame
                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 6
                                                visible: !tile.isOnActiveWs || tile.waylandSource === null || !livePreview.hasContent
                                                Icon {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    name: win.iconForClass(tile.modelData.cls)
                                                    size: 28
                                                    color: tile.selected ? Theme.accent : Theme.textMuted
                                                }
                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: "Workspace " + tile.modelData.wsId
                                                    color: Theme.textDim
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                }
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: Theme.radiusSm
                                            color: "transparent"
                                            border.color: Theme.borderSubtle
                                            border.width: 1
                                        }

                                        // Workspace badge
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 6
                                            height: 18
                                            width: wsLbl.implicitWidth + 10
                                            radius: 9
                                            color: tile.selected ? Theme.accent : "#cc101514"
                                            border.color: tile.selected ? Theme.accent : Theme.border
                                            border.width: 1
                                            Text {
                                                id: wsLbl
                                                anchors.centerIn: parent
                                                text: "WS " + tile.modelData.wsId
                                                color: tile.selected ? Theme.accentText : Theme.text
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                    }

                                    // Bottom title & class row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 2
                                        Layout.rightMargin: 2
                                        spacing: 8

                                        Icon {
                                            name: win.iconForClass(tile.modelData.cls)
                                            size: 14
                                            color: tile.selected ? Theme.accent : Theme.textMuted
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            Text {
                                                Layout.fillWidth: true
                                                text: tile.modelData.title
                                                color: Theme.text
                                                font.family: Theme.fontSans
                                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                                font.weight: tile.selected ? Font.DemiBold : Font.Medium
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: win.shortClass(tile.modelData.cls, tile.modelData.title)
                                                color: Theme.textDim
                                                font.family: Theme.fontMono
                                                font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: tMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: win.selectedIndex = tile.index
                                    onClicked: {
                                        win.selectedIndex = tile.index;
                                        win.activateSelected();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: win.filteredWindows().length === 0
                        text: win.filterWs === 0 ? "Keine offenen Fenster." : ("Keine offenen Fenster auf Workspace " + win.filterWs + ".")
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                    }
                }
            }
        }
    }
}
