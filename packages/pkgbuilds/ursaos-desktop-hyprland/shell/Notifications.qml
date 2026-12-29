// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Notifications — native FreeDesktop notification stack (pure QML).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "."

PanelWindow {
    id: notifWindow
    required property var shellRoot

    readonly property int maxVisible: 4
    visible: notifModel.count > 0

    anchors {
        top: true
        right: true
    }
    margins {
        top: Theme.barHeight + Theme.gapPopup
        right: Theme.gapOuter
    }
    implicitWidth: 356
    implicitHeight: Math.min(540, Math.max(10, listCol.implicitHeight + 16))
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: -1

    ListModel {
        id: notifModel
    }

    property var activeObjects: ({})

    function urgencyColor(u) {
        if (u === NotificationUrgency.Critical) return Theme.danger;
        if (u === NotificationUrgency.Low) return Theme.gold;
        return Theme.accent;
    }

    function addNotification(n) {
        if (!n) return;
        if (shellRoot.dndEnabled && n.urgency !== NotificationUrgency.Critical) {
            return;
        }
        n.tracked = true;
        var id = n.id;
        activeObjects[id] = n;

        var u = n.urgency;
        var timeoutMs = (u === NotificationUrgency.Critical) ? 0 : (n.expireTimeout > 0 ? Math.min(12000, n.expireTimeout) : 5000);

        notifModel.insert(0, {
            nid: id,
            appName: n.appName || "UrsaOS",
            summary: n.summary || "",
            body: n.body || "",
            urgency: u,
            expireMs: timeoutMs
        });

        while (notifModel.count > maxVisible) {
            var last = notifModel.get(notifModel.count - 1);
            dismissById(last.nid);
        }
    }

    function dismissById(id) {
        for (var i = 0; i < notifModel.count; i++) {
            if (notifModel.get(i).nid === id) {
                notifModel.remove(i);
                break;
            }
        }
        var obj = activeObjects[id];
        if (obj) {
            delete activeObjects[id];
            try { obj.dismiss(); } catch (e) {}
        }
    }

    NotificationServer {
        id: server
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        keepOnReload: false
        onNotification: function(notification) {
            notifWindow.addNotification(notification);
        }
    }

    ColumnLayout {
        id: listCol
        width: parent.width - 8
        anchors.top: parent.top
        anchors.right: parent.right
        spacing: 8

        Repeater {
            model: notifModel

            Item {
                id: toastWrap
                required property var modelData
                required property int index

                Layout.fillWidth: true
                implicitHeight: toastCard.implicitHeight

                Timer {
                    interval: toastWrap.modelData.expireMs > 0 ? toastWrap.modelData.expireMs : 5000
                    running: toastWrap.modelData.expireMs > 0
                    repeat: false
                    onTriggered: notifWindow.dismissById(toastWrap.modelData.nid)
                }

                Rectangle {
                    id: toastCard
                    width: parent.width
                    implicitHeight: cardInner.implicitHeight + 22
                    radius: 14
                    color: Theme.bgGlass
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    // Left urgency accent strip
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        anchors.leftMargin: 0
                        width: 3
                        radius: 2
                        color: notifWindow.urgencyColor(toastWrap.modelData.urgency)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: notifWindow.dismissById(toastWrap.modelData.nid)
                    }

                    ColumnLayout {
                        id: cardInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 15
                        anchors.rightMargin: 12
                        anchors.topMargin: 11
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: toastWrap.modelData.appName
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: Math.max(8, 10 + Theme.fontOffset)
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.3
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Text {
                                text: "×"
                                color: closeMa.containsMouse ? Theme.text : Theme.textDim
                                font.pixelSize: Math.max(8, 14 + Theme.fontOffset)
                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifWindow.dismissById(toastWrap.modelData.nid)
                                }
                            }
                        }

                        Text {
                            visible: toastWrap.modelData.summary.length > 0
                            text: toastWrap.modelData.summary
                            color: Theme.text
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 13 + Theme.fontOffset)
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: toastWrap.modelData.body.length > 0
                            text: toastWrap.modelData.body
                            color: "#8fa09a"
                            font.family: Theme.fontSans
                            font.pixelSize: Math.max(8, 12 + Theme.fontOffset)
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
}
