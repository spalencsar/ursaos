// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga Wallpaper — native Quickshell background layer (live switchable).
import QtQuick
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: bgWindow
    required property var shellRoot

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Image {
        anchors.fill: parent
        source: bgWindow.shellRoot.wallpaperPath.length > 0
                ? ("file://" + bgWindow.shellRoot.wallpaperPath)
                : "file:///usr/share/ursaos/shell/wallpaper/taiga.png"
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
        cache: false
    }
}
