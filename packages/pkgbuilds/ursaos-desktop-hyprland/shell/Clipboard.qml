// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Clipboard — fast cliphist history overlay matching Settings/About/Monitor.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: win
    required property var shellRoot

    visible: shellRoot.activePopup === "clipboard"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property real reveal: 0
    property string query: ""
    property var items: []

    function refreshHistory() {
        if (!listProc.running) listProc.running = true;
    }

    function filteredItems() {
        var q = (win.query || "").trim().toLowerCase();
        if (!q) return win.items.slice(0, 60);
        var out = [];
        for (var i = 0; i < win.items.length; i++) {
            var it = win.items[i];
            if (it.preview.toLowerCase().indexOf(q) !== -1 || (it.isImage && "bild image".indexOf(q) !== -1)) {
                out.push(it);
            }
        }
        return out.slice(0, 60);
    }

    function copyItem(item) {
        var cmd = "cliphist decode " + item.id + " | wl-copy";
        Quickshell.execDetached(["sh", "-c", cmd]);
        win.shellRoot.activePopup = "";
    }

    function deleteItem(item) {
        var cmd = "cliphist list | awk -F'\\t' '$1==" + item.id + "{print; exit}' | cliphist delete";
        Quickshell.execDetached(["sh", "-c", cmd]);
        refreshDelay.restart();
    }

    function wipeAll() {
        Quickshell.execDetached(["cliphist", "wipe"]);
        win.items = [];
        refreshDelay.restart();
    }

    Timer {
        id: refreshDelay
        interval: 250
        repeat: false
        onTriggered: win.refreshHistory()
    }

    onVisibleChanged: {
        if (visible) {
            reveal = 0;
            query = "";
            searchInput.text = "";
            openAnim.restart();
            refreshHistory();
            Qt.callLater(function() { searchInput.forceActiveFocus(); });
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

    Process {
        id: listProc
        command: [
            "python3", "-c",
            "import json, os, re, subprocess\n" +
            "try: out = subprocess.check_output(['cliphist', 'list'], stderr=subprocess.DEVNULL, text=True, timeout=3)\n" +
            "except Exception: out = ''\n" +
            "cache_dir = '/tmp/ursaos-clip-thumbs'\n" +
            "os.makedirs(cache_dir, exist_ok=True)\n" +
            "res = []\n" +
            "for ln in out.splitlines()[:80]:\n" +
            "    if '\\t' not in ln: continue\n" +
            "    cid, val = ln.split('\\t', 1)\n" +
            "    cid = cid.strip()\n" +
            "    if not cid.isdigit(): continue\n" +
            "    is_img = bool(re.match(r'^\\[\\[ binary data .* (png|jpg|jpeg|webp|bmp)', val, re.I))\n" +
            "    thumb = ''\n" +
            "    if is_img:\n" +
            "        tp = os.path.join(cache_dir, cid + '.img')\n" +
            "        if not os.path.isfile(tp):\n" +
            "            try:\n" +
            "                raw = subprocess.check_output(['cliphist', 'decode', cid], stderr=subprocess.DEVNULL, timeout=2)\n" +
            "                open(tp, 'wb').write(raw)\n" +
            "            except Exception: tp = ''\n" +
            "        thumb = tp if (tp and os.path.isfile(tp)) else ''\n" +
            "        preview = val.replace('[[ binary data ', '').replace(' ]]', '').strip()\n" +
            "    else:\n" +
            "        preview = ' '.join(val.split())[:160]\n" +
            "    res.append({'id': cid, 'preview': preview, 'isImage': is_img, 'thumb': thumb})\n" +
            "print(json.dumps(res))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                try { win.items = JSON.parse(line) || []; } catch (e) {}
            }
        }
    }

    // Subtle dim backdrop
    Rectangle {
        anchors.fill: parent
        color: "#48000000"
        opacity: win.reveal
        MouseArea { anchors.fill: parent; onClicked: win.shellRoot.activePopup = "" }
    }

    // Centered crisp card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(620, parent.width - 48)
        height: Math.min(480, parent.height - 64)
        radius: Theme.radiusLg
        color: Theme.bgGlass
        border.color: Theme.border
        border.width: 1
        clip: true
        opacity: win.reveal
        scale: 0.97 + 0.03 * win.reveal
        transformOrigin: Item.Center

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header bar
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 54

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 10

                    Icon { name: "clipboard"; size: 15; color: Theme.accent }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Zwischenablage durchsuchen …"
                            color: Theme.textDim
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                            visible: searchInput.text.length === 0
                        }

                        TextInput {
                            id: searchInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                            selectionColor: Theme.accentSoft
                            selectedTextColor: Theme.text
                            clip: true
                            onTextChanged: win.query = text
                            Keys.onEscapePressed: win.shellRoot.activePopup = ""
                            Keys.onReturnPressed: {
                                var list = win.filteredItems();
                                if (list.length > 0) win.copyItem(list[0]);
                            }
                        }
                    }

                    Rectangle {
                        visible: win.items.length > 0
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: 64
                        radius: Theme.radiusSm
                        color: wipeMa.containsMouse ? Theme.dangerSoft : Theme.surface
                        border.color: wipeMa.containsMouse ? Theme.danger : Theme.borderSubtle
                        border.width: 1
                        Text { anchors.centerIn: parent; text: "Leeren"; color: wipeMa.containsMouse ? Theme.danger : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); font.weight: Font.Medium }
                        MouseArea { id: wipeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.wipeAll() }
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

            // History list
            Flickable {
                id: listFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: listCol.implicitHeight + 24
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: listCol
                    width: listFlick.width - 28
                    x: 14
                    y: 12
                    spacing: 6

                    Text {
                        visible: win.filteredItems().length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: 36
                        horizontalAlignment: Text.AlignHCenter
                        text: win.items.length === 0
                              ? "Zwischenablage ist leer. Kopiere Text oder ein Bild – es erscheint hier."
                              : "Keine passenden Einträge."
                        color: Theme.textDim
                        font.family: Theme.fontSans
                        font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                        wrapMode: Text.WordWrap
                    }

                    Repeater {
                        model: win.filteredItems()
                        Rectangle {
                            id: cRow
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: modelData.isImage ? 72 : 44
                            radius: Theme.radiusMd
                            color: rowMa.containsMouse ? Theme.surfaceActive : Theme.surface
                            border.color: rowMa.containsMouse ? Theme.accent : Theme.borderSubtle
                            border.width: 1

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.copyItem(cRow.modelData)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                spacing: 10

                                Rectangle {
                                    visible: cRow.modelData.isImage && cRow.modelData.thumb.length > 0
                                    Layout.preferredWidth: 88
                                    Layout.preferredHeight: 52
                                    radius: Theme.radiusSm
                                    color: Theme.bg
                                    clip: true
                                    Image {
                                        anchors.fill: parent
                                        source: cRow.modelData.thumb.length > 0 ? ("file://" + cRow.modelData.thumb) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        sourceSize.width: 180
                                        sourceSize.height: 110
                                    }
                                }

                                Rectangle {
                                    visible: cRow.modelData.isImage
                                    Layout.preferredHeight: 20
                                    Layout.preferredWidth: 38
                                    radius: 5
                                    color: Theme.accentSoft
                                    Text { anchors.centerIn: parent; text: "Bild"; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 9 + Theme.fontOffset); font.weight: Font.DemiBold }
                                }

                                Text {
                                    text: cRow.modelData.preview
                                    color: Theme.text
                                    font.family: cRow.modelData.isImage ? Theme.fontMono : Theme.fontSans
                                    font.pixelSize: cRow.modelData.isImage ? 10 : 12
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Rectangle {
                                    width: 24; height: 24; radius: 12
                                    color: delMa.containsMouse ? Theme.dangerSoft : "transparent"
                                    Icon { anchors.centerIn: parent; name: "close"; size: 11; color: delMa.containsMouse ? Theme.danger : Theme.textDim }
                                    MouseArea {
                                        id: delMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: win.deleteItem(cRow.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSubtle }

            // Footer hint
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    Text { text: win.items.length + " Einträge · Klick kopiert"; color: Theme.textDim; font.family: Theme.fontSans; font.pixelSize: Math.max(8, 10 + Theme.fontOffset); Layout.fillWidth: true }
                    Text { text: "Super+Shift+V"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: Math.max(8, 10 + Theme.fontOffset) }
                }
            }
        }
    }
}
