// SPDX-License-Identifier: GPL-3.0-or-later
// UrsaOS Taiga / Bear design system — live palette, font & radius sync.
pragma Singleton
import QtQuick

QtObject {
    property string themeId: "taiga"

    property color bg: "#101514"
    property color bgGlass: "#e6101514"
    property color surface: "#18201e"
    property color surfaceHover: "#222d2a"
    property color surfaceActive: "#283632"
    property color border: "#2b3934"
    property color borderSubtle: "#1f2a26"

    property color text: "#edf1ee"
    property color textMuted: "#adc0b9"
    property color textDim: "#83968f"

    property color accent: "#5db89e"
    property color accentSoft: "#335db89e"
    property color accentText: "#0b1915"
    property color gold: "#c9a66b"
    property color goldSoft: "#33c9a66b"
    property color danger: "#cf6a62"
    property color dangerSoft: "#33cf6a62"

    readonly property var palettes: ({
        "taiga": {
            bg: "#101514", bgGlass: "#e6101514",
            surface: "#18201e", surfaceHover: "#222d2a", surfaceActive: "#283632",
            border: "#2b3934", borderSubtle: "#1f2a26",
            text: "#edf1ee", textMuted: "#adc0b9", textDim: "#83968f",
            accent: "#5db89e", accentSoft: "#335db89e", accentText: "#0b1915",
            gold: "#c9a66b", goldSoft: "#33c9a66b"
        },
        "polar": {
            bg: "#0f141c", bgGlass: "#e60f141c",
            surface: "#161e2a", surfaceHover: "#202b3b", surfaceActive: "#263345",
            border: "#2a384c", borderSubtle: "#1d2736",
            text: "#eef3f8", textMuted: "#adbccf", textDim: "#8295ab",
            accent: "#64b5d6", accentSoft: "#3364b5d6", accentText: "#091821",
            gold: "#d6b87c", goldSoft: "#33d6b87c"
        },
        "obsidian": {
            bg: "#141210", bgGlass: "#e6141210",
            surface: "#1f1b18", surfaceHover: "#2b2521", surfaceActive: "#332c27",
            border: "#3b322b", borderSubtle: "#29231f",
            text: "#f4f0eb", textMuted: "#c0b4a9", textDim: "#94877c",
            accent: "#d4896a", accentSoft: "#33d4896a", accentText: "#1f110b",
            gold: "#c9a96b", goldSoft: "#33c9a96b"
        },
        "nordic": {
            bg: "#181d24", bgGlass: "#e6181d24",
            surface: "#222831", surfaceHover: "#2c3440", surfaceActive: "#333d4b",
            border: "#394454", borderSubtle: "#272f3a",
            text: "#eef1f6", textMuted: "#b6c0cf", textDim: "#8894a5",
            accent: "#88c0d0", accentSoft: "#3388c0d0", accentText: "#0f1c22",
            gold: "#ebcb8b", goldSoft: "#33ebcb8b"
        }
    })

    function applyPalette(id) {
        var p = palettes[id] || palettes["taiga"];
        themeId = palettes[id] ? id : "taiga";
        bg = p.bg; bgGlass = p.bgGlass;
        surface = p.surface; surfaceHover = p.surfaceHover; surfaceActive = p.surfaceActive;
        border = p.border; borderSubtle = p.borderSubtle;
        text = p.text; textMuted = p.textMuted; textDim = p.textDim;
        accent = p.accent; accentSoft = p.accentSoft; accentText = p.accentText;
        gold = p.gold; goldSoft = p.goldSoft;
    }

    property string fontSans: "Inter"
    property string fontMono: "Fira Code"
    property int fontOffset: 0
    property int cornerRadius: 8

    readonly property int radiusSm: Math.min(cornerRadius, 8)
    readonly property int radiusMd: Math.min(cornerRadius, 12)
    readonly property int radiusLg: Math.min(cornerRadius, 16)
}
