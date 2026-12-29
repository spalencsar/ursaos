// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Launcher — Raycast-inspired command palette in pure QML.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: launcher
    required property var shellRoot

    visible: shellRoot.activePopup === "launcher"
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

    property string query: ""
    property int selectedIndex: 0
    property real reveal: 0

    // Pinned everyday favorites shown first when query is empty
    readonly property var favoriteKeywords: [
        "dateien", "files", "firefox", "kitty", "bearhub", "bearwave"
    ]

    // Clutter hidden from default browse list (still findable by searching)
    readonly property var hiddenDefaultPatterns: [
        "tray", "begrüßungsassistent", "betrachter für abgestürzte",
        "cmake", "qt ", "avahi", "bssh", "bvnc", "lstopo", "qv4l2",
        "qvidcap", "uuctl", "designer", "linguist", "assistant",
        "xdg-desktop", "kmenuedit", "drkonqi", "systemmonitor"
    ]

    // Built-in quick system commands
    readonly property var systemCommands: [
        {
            kind: "cmd",
            title: "Einstellungen öffnen",
            subtitle: "Netzwerk, Benutzer, Audio & System",
            tag: "System",
            glyph: "settings",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleSettings"
        },
        {
            kind: "cmd",
            title: "Systemmonitor öffnen",
            subtitle: "CPU, RAM, Prozesse & Netzwerk live",
            tag: "System",
            glyph: "gauge",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleMonitor"
        },
        {
            kind: "cmd",
            title: "Zwischenablage öffnen",
            subtitle: "Verlauf durchsuchen (Text & Bilder)",
            tag: "Werkzeug",
            glyph: "clipboard",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleClipboard"
        },
        {
            kind: "cmd",
            title: "Updates öffnen",
            subtitle: "Ausstehende Pakete & Verlauf",
            tag: "System",
            glyph: "refresh",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleUpdates"
        },
        {
            kind: "cmd",
            title: "Snapshots öffnen",
            subtitle: "Btrfs / Snapper & Limine-Bootmenü",
            tag: "System",
            glyph: "shield",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleSnapshots"
        },
        {
            kind: "cmd",
            title: "Agenten öffnen",
            subtitle: "KI-CLIs, Desktop-Apps & lokale Modelle",
            tag: "KI",
            glyph: "bot",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleAgents"
        },
        {
            kind: "cmd",
            title: "Store (Pakete)",
            subtitle: "Pacman, AUR & Flatpak durchsuchen und installieren",
            tag: "Store",
            glyph: "grid",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos togglePackages"
        },
        {
            kind: "cmd",
            title: "Pakete installieren (Pacman)",
            subtitle: "Offizielle Arch/UrsaOS-Repos durchsuchen & installieren",
            tag: "Pakete",
            glyph: "search",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos togglePackages"
        },
        {
            kind: "cmd",
            title: "AUR-Pakete installieren (Paru)",
            subtitle: "AUR durchsuchen (inkl. PKGBUILD-Vorschau)",
            tag: "AUR",
            glyph: "search",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos togglePackagesAur"
        },
        {
            kind: "cmd",
            title: "Rechner öffnen",
            subtitle: "Standard, Einheiten & Verlauf",
            tag: "Werkzeug",
            glyph: "grid",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleCalculator"
        },
        {
            kind: "cmd",
            title: "WLAN umschalten",
            subtitle: shellRoot.wifiConnected
                      ? (shellRoot.wifiName.length > 0 ? ("Verbunden: " + shellRoot.wifiName) : "Verbunden")
                      : (shellRoot.ethConnected
                         ? "Nicht verbunden (LAN aktiv)"
                         : (!shellRoot.wifiHwPresent ? "Keine WLAN-Hardware" : (shellRoot.wifiEnabled ? "Nicht verbunden" : "Ausgeschaltet"))),
            tag: "System",
            glyph: "wifi",
            actionLabel: "Umschalten",
            cmd: "nmcli radio wifi " + (shellRoot.wifiEnabled ? "off" : "on")
        },
        {
            kind: "cmd",
            title: "Bluetooth umschalten",
            subtitle: shellRoot.btEnabled ? "Derzeit eingeschaltet" : "Derzeit ausgeschaltet",
            tag: "System",
            glyph: "bluetooth",
            actionLabel: "Umschalten",
            cmd: "bluetoothctl power " + (shellRoot.btEnabled ? "off" : "on")
        },
        {
            kind: "cmd",
            title: "Audio stummschalten",
            subtitle: shellRoot.volumeMuted ? "Stummgeschaltet" : ("Lautstärke " + shellRoot.volumePercent + " %"),
            tag: "Audio",
            glyph: "volume",
            actionLabel: "Umschalten",
            cmd: "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
        },
        {
            kind: "cmd",
            title: "Screenshot aufnehmen",
            subtitle: "Bereich, Fenster oder Bildschirm",
            tag: "Werkzeug",
            glyph: "camera",
            actionLabel: "Öffnen",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleScreenshot"
        },
        {
            kind: "cmd",
            title: "Bildschirm sperren",
            subtitle: "Aktuelle Sitzung sperren",
            tag: "System",
            glyph: "lock",
            actionLabel: "Sperren",
            cmd: "quickshell ipc -p /usr/share/ursaos/shell call ursaos lock"
        },
        {
            kind: "cmd",
            title: "Neu starten",
            subtitle: "System sauber neu starten",
            tag: "Energie",
            glyph: "reboot",
            actionLabel: "Neustart",
            cmd: "systemctl reboot"
        },
        {
            kind: "cmd",
            title: "Ausschalten",
            subtitle: "Computer herunterfahren",
            tag: "Energie",
            glyph: "power",
            actionLabel: "Ausschalten",
            cmd: "systemctl poweroff"
        }
    ]

    function evalMath(raw) {
        var s = raw.trim().replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/");
        if (s.length < 3) return null;
        if (!/^[0-9+\-*/().\s%^]+$/.test(s)) return null;
        if (!/[+\-*/%^]/.test(s)) return null;
        try {
            var expr = s.replace(/\^/g, "**");
            var val = Function("\"use strict\"; return (" + expr + ");")();
            if (typeof val !== "number" || !isFinite(val)) return null;
            var rounded = Math.round(val * 1000000) / 1000000;
            return { expr: raw.trim(), result: String(rounded) };
        } catch (e) {
            return null;
        }
    }

    function isHiddenDefault(entry) {
        var n = (entry.name || "").toLowerCase();
        for (var i = 0; i < hiddenDefaultPatterns.length; i++) {
            if (n.indexOf(hiddenDefaultPatterns[i]) !== -1) return true;
        }
        return false;
    }

    function isFavorite(entry) {
        var n = (entry.name || "").toLowerCase();
        for (var i = 0; i < favoriteKeywords.length; i++) {
            if (n === favoriteKeywords[i] || n.indexOf(favoriteKeywords[i]) === 0) return true;
        }
        return false;
    }

    function appToRow(entry, section) {
        return {
            kind: "app",
            section: section,
            title: entry.name || "",
            subtitle: entry.comment || entry.genericName || "",
            tag: "App",
            icon: entry.icon || "",
            glyph: (entry.name || "?").substring(0, 1).toUpperCase(),
            actionLabel: "Öffnen",
            entry: entry
        };
    }

    // Deduplicate desktop entries by display name (prefer ursaos-* over legacy/upstream duplicates)
    function dedupeApps(entries) {
        var best = {};
        var order = [];
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i];
            if (!e || e.noDisplay) continue;
            var id = String(e.id || "").toLowerCase();
            if (id.indexOf("omarchyfiles") !== -1) continue;
            var key = String(e.name || "").trim().toLowerCase();
            if (!key) continue;
            var isUrsaos = id.indexOf("ursaos-") === 0;
            if (!(key in best)) {
                best[key] = { entry: e, ursaos: isUrsaos };
                order.push(key);
            } else if (isUrsaos && !best[key].ursaos) {
                best[key] = { entry: e, ursaos: true };
            }
        }
        var out = [];
        for (var j = 0; j < order.length; j++) out.push(best[order[j]].entry);
        return out;
    }

    // Unified ranked list of rows (sections, calculator, commands, apps, web)
    readonly property var rows: {
        var q = query.trim().toLowerCase();
        var out = [];
        var allApps = dedupeApps(DesktopEntries.applications.values);

        // 1. Live Calculator result when query is valid math
        var math = evalMath(query);
        if (math !== null) {
            out.push({ isHeader: true, title: "Rechner" });
            out.push({
                kind: "calc",
                title: math.expr,
                result: math.result,
                tag: "Kopieren",
                actionLabel: "Kopieren",
                cmd: "printf '%s' " + JSON.stringify(math.result) + " | wl-copy"
            });
        }

        if (q.length === 0) {
            // Curated Raycast-style empty state: Vorschläge -> Befehle -> Apps
            var favs = [];
            var others = [];
            for (var i = 0; i < allApps.length; i++) {
                var e = allApps[i];
                if (!e || e.noDisplay || isHiddenDefault(e)) continue;
                if (isFavorite(e)) {
                    favs.push(e);
                } else {
                    others.push(e);
                }
            }
            favs.sort(function(a, b) { return (a.name || "").localeCompare(b.name || ""); });
            others.sort(function(a, b) { return (a.name || "").localeCompare(b.name || ""); });

            if (favs.length > 0) {
                out.push({ isHeader: true, title: "Vorgeschlagen" });
                for (var f = 0; f < favs.length; f++) out.push(appToRow(favs[f], "Vorgeschlagen"));
            }

            out.push({ isHeader: true, title: "Befehle" });
            for (var c = 0; c < Math.min(4, systemCommands.length); c++) {
                out.push(systemCommands[c]);
            }

            if (others.length > 0) {
                out.push({ isHeader: true, title: "Anwendungen" });
                for (var o = 0; o < Math.min(18, others.length); o++) {
                    out.push(appToRow(others[o], "Anwendungen"));
                }
            }
            return out;
        }

        // Ranked search mode
        var appMatches = [];
        for (var j = 0; j < allApps.length; j++) {
            var a = allApps[j];
            if (!a || a.noDisplay) continue;
            var name = (a.name || "").toLowerCase();
            var desc = (a.comment || "").toLowerCase();
            var gen = (a.genericName || "").toLowerCase();
            var score = -1;
            if (name === q) score = 0;
            else if (name.indexOf(q) === 0) score = 1;
            else if (name.indexOf(" " + q) !== -1) score = 2;
            else if (name.indexOf(q) !== -1) score = 3;
            else if (desc.indexOf(q) !== -1 || gen.indexOf(q) !== -1) score = 4;
            if (score >= 0) {
                appMatches.push({ score: score, entry: a });
            }
        }
        appMatches.sort(function(x, y) {
            if (x.score !== y.score) return x.score - y.score;
            return (x.entry.name || "").localeCompare(y.entry.name || "");
        });

        var cmdMatches = [];
        for (var k = 0; k < systemCommands.length; k++) {
            var sc = systemCommands[k];
            var st = (sc.title + " " + sc.subtitle + " " + sc.tag).toLowerCase();
            if (st.indexOf(q) !== -1) cmdMatches.push(sc);
        }

        if (appMatches.length > 0) {
            out.push({ isHeader: true, title: "Anwendungen" });
            for (var m = 0; m < Math.min(20, appMatches.length); m++) {
                out.push(appToRow(appMatches[m].entry, "Anwendungen"));
            }
        }

        if (cmdMatches.length > 0) {
            out.push({ isHeader: true, title: "Befehle" });
            for (var n = 0; n < cmdMatches.length; n++) {
                out.push(cmdMatches[n]);
            }
        }

        // Always offer clean web search fallback at bottom
        out.push({ isHeader: true, title: "Web" });
        out.push({
            kind: "web",
            title: "Im Web suchen: „" + query.trim() + "“",
            subtitle: "Standardbrowser öffnen",
            tag: "Web",
            glyph: "globe",
            actionLabel: "Suchen",
            cmd: "xdg-open " + JSON.stringify("https://duckduckgo.com/?q=" + encodeURIComponent(query.trim())) + " &"
        });

        return out;
    }

    function firstSelectableIndex() {
        for (var i = 0; i < rows.length; i++) {
            if (!rows[i].isHeader) return i;
        }
        return -1;
    }

    function moveSelection(delta) {
        if (rows.length === 0) return;
        var idx = selectedIndex;
        for (var step = 0; step < rows.length; step++) {
            idx = (idx + delta + rows.length) % rows.length;
            if (!rows[idx].isHeader) {
                selectedIndex = idx;
                resultsList.positionViewAtIndex(idx, ListView.Contain);
                return;
            }
        }
    }

    function currentItem() {
        if (selectedIndex >= 0 && selectedIndex < rows.length && !rows[selectedIndex].isHeader) {
            return rows[selectedIndex];
        }
        var first = firstSelectableIndex();
        return first >= 0 ? rows[first] : null;
    }

    function executeCurrent() {
        var item = currentItem();
        if (!item) return;
        shellRoot.activePopup = "";
        if (item.kind === "app" && item.entry) {
            item.entry.execute();
        } else if (item.cmd) {
            shellRoot.runCmd(item.cmd);
        }
    }

    onVisibleChanged: {
        if (visible) {
            query = "";
            searchInput.text = "";
            selectedIndex = firstSelectableIndex();
            reveal = 0;
            openAnim.restart();
            searchInput.forceActiveFocus();
        }
    }

    onQueryChanged: {
        selectedIndex = firstSelectableIndex();
        if (resultsList.count > 0) resultsList.positionViewAtIndex(0, ListView.Beginning);
    }

    NumberAnimation {
        id: openAnim
        target: launcher
        property: "reveal"
        from: 0
        to: 1
        duration: 140
        easing.type: Easing.OutCubic
    }

    // Dim backdrop — click outside to dismiss
    Rectangle {
        anchors.fill: parent
        color: "#70070a09"
        opacity: launcher.reveal

        MouseArea {
            anchors.fill: parent
            onClicked: launcher.shellRoot.activePopup = ""
        }
    }

    // Centered Raycast-class command palette
    Item {
        id: paletteShell
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.max(82, Math.round(parent.height * 0.16))
        width: Math.min(640, parent.width - 40)
        height: card.height
        opacity: launcher.reveal
        scale: 0.97 + 0.03 * launcher.reveal

        Rectangle {
            id: card
            width: parent.width
            height: cardCol.implicitHeight
            radius: Theme.radiusLg
            color: Theme.bgGlass
            border.color: Theme.border
            border.width: 1
            clip: true

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: cardCol
                width: parent.width
                spacing: 0

                // --- Command Input Header ---
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 16
                        spacing: 12

                        // Minimal search vector icon
                        Icon {
                            name: "search"
                            size: 18
                            color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.text
                            selectionColor: Theme.accentSoft
                            selectedTextColor: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 17 + Theme.fontOffset)
                            font.weight: Font.Normal
                            clip: true
                            onTextChanged: launcher.query = text

                            Text {
                                visible: searchInput.text.length === 0
                                text: "Suche nach Apps, Befehlen oder rechne …"
                                color: Theme.textDim
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 17 + Theme.fontOffset)
                            }

                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    launcher.shellRoot.activePopup = "";
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_N && (event.modifiers & Qt.ControlModifier))) {
                                    launcher.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier))) {
                                    launcher.moveSelection(-1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    launcher.executeCurrent();
                                    event.accepted = true;
                                }
                            }
                        }

                        Rectangle {
                            visible: searchInput.text.length > 0
                            width: 22
                            height: 22
                            radius: Theme.radiusMd
                            color: clearMa.containsMouse ? Theme.surfaceHover : Theme.surface
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: Theme.textMuted
                                font.pixelSize: Math.max(8, 14 + Theme.fontOffset)
                            }
                            MouseArea {
                                id: clearMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    searchInput.text = "";
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // Hairline divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.borderSubtle
                }

                // --- Results List ---
                ListView {
                    id: resultsList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(390, Math.max(84, contentHeight + 12))
                    implicitHeight: Layout.preferredHeight
                    topMargin: 6
                    bottomMargin: 6
                    leftMargin: 8
                    rightMargin: 8
                    clip: true
                    spacing: 2
                    model: launcher.rows

                    delegate: Item {
                        required property var modelData
                        required property int index

                        width: resultsList.width - 16
                        height: modelData.isHeader ? 26 : (modelData.kind === "calc" ? 64 : 38)

                        // Section header
                        Text {
                            visible: Boolean(modelData.isHeader)
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 4
                            text: modelData.title || ""
                            color: "#72847e"
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.2
                        }

                        // Inline Calculator card (Raycast signature!)
                        Rectangle {
                            visible: !modelData.isHeader && modelData.kind === "calc"
                            anchors.fill: parent
                            radius: Theme.radiusMd
                            color: index === launcher.selectedIndex ? "#263631" : Theme.surface
                            border.color: index === launcher.selectedIndex ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 12

                                Text {
                                    text: modelData.title || ""
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 16 + Theme.fontOffset)
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignLeft
                                }

                                Text {
                                    text: "="
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 18 + Theme.fontOffset)
                                }

                                Text {
                                    text: modelData.result || ""
                                    color: Theme.accent
                                    font.family: Theme.fontMono
                                    font.pixelSize: 22
                                    font.weight: Font.Bold
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcher.selectedIndex = index
                                onClicked: {
                                    launcher.selectedIndex = index;
                                    launcher.executeCurrent();
                                }
                            }
                        }

                        // Standard compact Raycast row (App / Command / Web)
                        Rectangle {
                            visible: !modelData.isHeader && modelData.kind !== "calc"
                            anchors.fill: parent
                            radius: Theme.radiusSm
                            color: index === launcher.selectedIndex
                                   ? "#24322e"
                                   : (rowMa.containsMouse ? Theme.surfaceHover : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                // Icon or clean subtle monogram
                                Item {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22

                                    Image {
                                        id: rowIcon
                                        anchors.fill: parent
                                        visible: modelData.kind === "app" && modelData.icon.length > 0 && status === Image.Ready
                                        sourceSize.width: 44
                                        sourceSize.height: 44
                                        asynchronous: true
                                        smooth: true
                                        fillMode: Image.PreserveAspectFit
                                        source: (modelData.kind === "app" && modelData.icon) ? Quickshell.iconPath(modelData.icon, true) : ""
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusSm
                                        visible: !rowIcon.visible
                                        color: modelData.kind === "cmd" ? "#1e2c28" : (modelData.kind === "web" ? "#26221c" : "#202a27")

                                        Icon {
                                            anchors.centerIn: parent
                                            visible: modelData.kind === "cmd" || modelData.kind === "web"
                                            name: modelData.glyph || "search"
                                            size: 13
                                            color: modelData.kind === "web" ? Theme.gold : Theme.accent
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: modelData.kind === "app"
                                            text: modelData.glyph || "•"
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                // Single-line Title + quiet inline subtitle
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: modelData.title || ""
                                        color: Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                                        font.weight: index === launcher.selectedIndex ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 290
                                    }

                                    Text {
                                        visible: (modelData.subtitle || "").length > 0
                                        text: modelData.subtitle || ""
                                        color: "#6e807a"
                                        font.family: Theme.fontSans
                                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                // Quiet right-aligned type tag
                                Text {
                                    text: modelData.tag || ""
                                    color: index === launcher.selectedIndex ? Theme.textMuted : "#586862"
                                    font.family: Theme.fontSans
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                }
                            }

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcher.selectedIndex = index
                                onClicked: {
                                    launcher.selectedIndex = index;
                                    launcher.executeCurrent();
                                }
                            }
                        }
                    }
                }

                // Hairline divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.borderSubtle
                }

                // --- Raycast Action Bar Footer ---
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 10

                        RowLayout {
                            spacing: 6
                            Rectangle { width: 7; height: 7; radius: 4; color: Theme.gold }
                            Text {
                                text: "UrsaOS"
                                color: "#72847e"
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.Medium
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Primary dynamic action
                        RowLayout {
                            spacing: 6
                            Text {
                                readonly property var cur: launcher.currentItem()
                                text: cur ? cur.actionLabel : "Öffnen"
                                color: Theme.text
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                font.weight: Font.Medium
                            }
                            Rectangle {
                                width: 22
                                height: 20
                                radius: 5
                                color: "#202b27"
                                border.color: Theme.border
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "↵"
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                                }
                            }
                        }

                        Rectangle { width: 1; height: 14; color: Theme.borderSubtle }

                        RowLayout {
                            spacing: 6
                            Text {
                                text: "Schließen"
                                color: "#72847e"
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 11 + Theme.fontOffset)
                            }
                            Rectangle {
                                width: 28
                                height: 20
                                radius: 5
                                color: "#1c2522"
                                border.color: "#293631"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Esc"
                                    color: "#72847e"
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(8, 9 + Theme.fontOffset)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
