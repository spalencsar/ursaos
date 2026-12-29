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
            label: "Taiga",
            desc: "Tannenmoos & Eisminze",
            wallpaper: "/usr/share/ursaos/shell/wallpaper/taiga.png",
            bg: "#101514", bgGlass: "#e6101514", bgBar: "#cc101514",
            surface: "#18201e", surfaceHover: "#222d2a", surfaceActive: "#283632",
            border: "#2b3934", borderSubtle: "#1f2a26",
            text: "#edf1ee", textMuted: "#adc0b9", textDim: "#83968f",
            accent: "#5db89e", accentSoft: "#335db89e", accentText: "#0b1915",
            gold: "#c9a66b", goldSoft: "#33c9a66b",
            hyprBorder: "rgba(5db89e88)", hyprInactive: "rgba(2b393488)"
        },
        "polar": {
            label: "Polar Slate",
            desc: "Arktischer Schiefer & Gletscher",
            wallpaper: "/usr/share/ursaos/shell/wallpaper/polar.png",
            bg: "#0f141c", bgGlass: "#e60f141c", bgBar: "#cc0f141c",
            surface: "#161e2a", surfaceHover: "#202b3b", surfaceActive: "#263345",
            border: "#2a384c", borderSubtle: "#1d2736",
            text: "#edf2f8", textMuted: "#aebfd4", textDim: "#8295ad",
            accent: "#64b5d6", accentSoft: "#3364b5d6", accentText: "#091821",
            gold: "#d6b87c", goldSoft: "#33d6b87c",
            hyprBorder: "rgba(64b5d688)", hyprInactive: "rgba(2a384c88)"
        },
        "obsidian": {
            label: "Warm Obsidian",
            desc: "Kohle & Kupfer-Terrakotta",
            wallpaper: "/usr/share/ursaos/shell/wallpaper/obsidian.png",
            bg: "#141210", bgGlass: "#e6141210", bgBar: "#cc141210",
            surface: "#1f1b18", surfaceHover: "#2b2521", surfaceActive: "#332c27",
            border: "#3b322b", borderSubtle: "#29231f",
            text: "#f4efe9", textMuted: "#c4b6aa", textDim: "#9a8b7f",
            accent: "#d4896a", accentSoft: "#33d4896a", accentText: "#1f110b",
            gold: "#c9a96b", goldSoft: "#33c9a96b",
            hyprBorder: "rgba(d4896a88)", hyprInactive: "rgba(3b322b88)"
        },
        "nordic": {
            label: "Nordic Mist",
            desc: "Nordischer Nebel & Frost",
            wallpaper: "/usr/share/ursaos/shell/wallpaper/nordic.png",
            bg: "#181d24", bgGlass: "#e6181d24", bgBar: "#cc181d24",
            surface: "#222831", surfaceHover: "#2c3440", surfaceActive: "#333d4b",
            border: "#394454", borderSubtle: "#272f3a",
            text: "#edf1f7", textMuted: "#b6c0cf", textDim: "#8b97a8",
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

    function applyTypography(sans, mono, offset) {
        if (sans && String(sans).trim().length > 0) fontSans = String(sans).trim();
        if (mono && String(mono).trim().length > 0) fontMono = String(mono).trim();
        if (offset !== undefined && offset !== null) {
            fontOffset = Math.max(-1, Math.min(3, Math.round(Number(offset) || 0)));
        }
    }

    function applyRadius(r) {
        cornerRadius = Math.max(0, Math.min(20, Math.round(Number(r) || 0)));
    }

    // Typography (user-configurable via ~/.config/ursaos/theme.json)
    property string fontSans: "Inter"
    property string fontMono: "Fira Code"
    property int fontOffset: 0
    readonly property int fontXs: Math.max(9, 11 + fontOffset)
    readonly property int fontSm: Math.max(10, 12 + fontOffset)
    readonly property int fontBase: Math.max(11, 13 + fontOffset)
    readonly property int fontMd: Math.max(12, 14 + fontOffset)
    readonly property int fontLg: Math.max(14, 16 + fontOffset)
    readonly property int fontClock: Math.max(11, 13 + fontOffset)

    // Metrics & radii (cornerRadius controls both shell & Hyprland rounding)
    property int cornerRadius: 16
    readonly property int barHeight: 38
    readonly property int gapOuter: 10
    readonly property int gapPopup: 8
    readonly property int padSm: 8
    readonly property int padMd: 12
    readonly property int padLg: 16
    readonly property int radiusSm: cornerRadius <= 0 ? 0 : Math.max(4, Math.round(cornerRadius * 0.5))
    readonly property int radiusMd: cornerRadius <= 0 ? 0 : Math.max(6, Math.round(cornerRadius * 0.75))
    readonly property int radiusLg: cornerRadius
    readonly property int radiusPill: cornerRadius <= 0 ? 0 : 999

    // Motion
    readonly property int animFast: 120
    readonly property int animNormal: 180
}
