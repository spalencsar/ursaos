// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga §3.14 design tokens for ursaos-greeter.
pragma Singleton
import QtQuick

QtObject {
    readonly property color bg: "#101514"
    readonly property color bgGlass: "#eb121816"
    readonly property color surface: "#18201e"
    readonly property color surfaceHover: "#222d2a"
    readonly property color surfaceActive: "#283632"
    readonly property color border: "#2b3934"
    readonly property color borderSubtle: "#222e2a"
    readonly property color text: "#e8ece9"
    readonly property color textMuted: "#8fa09a"
    readonly property color textDim: "#5f706a"
    readonly property color accent: "#5db89e"
    readonly property color accentSoft: "#335db89e"
    readonly property color accentText: "#0b1915"
    readonly property color danger: "#cf6a62"
    readonly property color dangerSoft: "#33cf6a62"

    readonly property string fontSans: "Inter"
    readonly property string fontMono: "Fira Code"
    readonly property int radiusSm: 8
    readonly property int radiusMd: 12
}
