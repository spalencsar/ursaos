// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga / Bear design system — single source of truth with live palette switching.
pragma Singleton
import QtQuick

QtObject {
    property string themeId: "taiga"

    // Palette tokens (updated live by applyPalette)
    property color bg: "#101514"
    property color bgGlass: "#e6101514"
    property color bgBar: "#cc101514"
    property color surface: "#18201e"
    property color surfaceHover: "#222d2a"
    property color surfaceActive: "#283632"
    property color border: "#2b3934"
    property color borderSubtle: "#1f2a26"

    property color text: "#e8ece9"
    property color textMuted: "#8fa09a"
    property color textDim: "#5f706a"

    property color accent: "#5db89e"
    property color accentSoft: "#335db89e"
    property color accentText: "#0b1915"
    property color gold: "#c9a66b"
    property color goldSoft: "#33c9a66b"
    property color danger: "#cf6a62"
    property color dangerSoft: "#33cf6a62"

    readonly property var palettes: ({
        "taiga": {
            label: "Taiga",
            desc: "Tannenmoos & Eisminze",
            bg: "#101514", bgGlass: "#e6101514", bgBar: "#cc101514",
            surface: "#18201e", surfaceHover: "#222d2a", surfaceActive: "#283632",
            border: "#2b3934", borderSubtle: "#1f2a26",
            text: "#e8ece9", textMuted: "#8fa09a", textDim: "#5f706a",
            accent: "#5db89e", accentSoft: "#335db89e", accentText: "#0b1915",
            gold: "#c9a66b", goldSoft: "#33c9a66b",
            hyprBorder: "rgba(5db89e88)", hyprInactive: "rgba(2b393488)"
        },
        "polar": {
            label: "Polar Slate",
            desc: "Arktischer Schiefer & Gletscher",
            bg: "#0f141c", bgGlass: "#e60f141c", bgBar: "#cc0f141c",
            surface: "#161e2a", surfaceHover: "#202b3b", surfaceActive: "#263345",
            border: "#2a384c", borderSubtle: "#1d2736",
            text: "#e6edf5", textMuted: "#8ea0b5", textDim: "#5c6f85",
            accent: "#64b5d6", accentSoft: "#3364b5d6", accentText: "#091821",
            gold: "#d6b87c", goldSoft: "#33d6b87c",
            hyprBorder: "rgba(64b5d688)", hyprInactive: "rgba(2a384c88)"
        },
        "obsidian": {
            label: "Warm Obsidian",
            desc: "Kohle & Kupfer-Terrakotta",
            bg: "#141210", bgGlass: "#e6141210", bgBar: "#cc141210",
            surface: "#1f1b18", surfaceHover: "#2b2521", surfaceActive: "#332c27",
            border: "#3b322b", borderSubtle: "#29231f",
            text: "#efeae4", textMuted: "#a6988d", textDim: "#72655b",
            accent: "#d4896a", accentSoft: "#33d4896a", accentText: "#1f110b",
            gold: "#c9a96b", goldSoft: "#33c9a96b",
            hyprBorder: "rgba(d4896a88)", hyprInactive: "rgba(3b322b88)"
        },
        "nordic": {
            label: "Nordic Mist",
            desc: "Nordischer Nebel & Frost",
            bg: "#181d24", bgGlass: "#e6181d24", bgBar: "#cc181d24",
            surface: "#222831", surfaceHover: "#2c3440", surfaceActive: "#333d4b",
            border: "#394454", borderSubtle: "#272f3a",
            text: "#e5e9f0", textMuted: "#9aa5b5", textDim: "#687382",
            accent: "#88c0d0", accentSoft: "#3388c0d0", accentText: "#0f1c22",
            gold: "#ebcb8b", goldSoft: "#33ebcb8b",
            hyprBorder: "rgba(88c0d088)", hyprInactive: "rgba(39445488)"
        }
    })

    function applyPalette(id) {
        var p = palettes[id] || palettes["taiga"];
        themeId = palettes[id] ? id : "taiga";
        bg = p.bg; bgGlass = p.bgGlass; bgBar = p.bgBar;
        surface = p.surface; surfaceHover = p.surfaceHover; surfaceActive = p.surfaceActive;
        border = p.border; borderSubtle = p.borderSubtle;
        text = p.text; textMuted = p.textMuted; textDim = p.textDim;
        accent = p.accent; accentSoft = p.accentSoft; accentText = p.accentText;
        gold = p.gold; goldSoft = p.goldSoft;
        return p;
    }

    // Typography
    readonly property string fontSans: "Inter"
    readonly property string fontMono: "Fira Code"
    readonly property int fontXs: 10
    readonly property int fontSm: 11
    readonly property int fontBase: 12
    readonly property int fontMd: 13
    readonly property int fontLg: 15
    readonly property int fontClock: 12

    // Metrics & radii
    readonly property int barHeight: 34
    readonly property int gapOuter: 10
    readonly property int gapPopup: 8
    readonly property int padSm: 8
    readonly property int padMd: 12
    readonly property int padLg: 16
    readonly property int radiusSm: 8
    readonly property int radiusMd: 12
    readonly property int radiusLg: 16
    readonly property int radiusPill: 999

    // Motion
    readonly property int animFast: 120
    readonly property int animNormal: 180
}
