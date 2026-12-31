-- SPDX-License-Identifier: GPL-3.0-or-later
-- UrsaOS Hyprland configuration (Lua) — Taiga / Bear edition (Hyprland 0.57+).

------------------
---- MONITORS ----
------------------
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

------------------
---- PROGRAMS ----
------------------
local terminal    = "kitty"
local fileManager = "ursaos-files"

---------------------
---- ENVIRONMENT ----
---------------------
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QS_ICON_THEME", "Papirus-Dark")
hl.env("QT_ICON_THEME", "Papirus-Dark")

-------------------
---- AUTOSTART ----
-------------------
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    -- Polkit authentication is handled natively by Quickshell PolkitDialog.qml
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("sh -c 'if [ ! -f \"$HOME/.local/state/ursaos/taiga-terminal.done\" ]; then /usr/bin/ursaos-apply-taiga-terminal && mkdir -p \"$HOME/.local/state/ursaos\" && touch \"$HOME/.local/state/ursaos/taiga-terminal.done\"; fi'")
    hl.exec_cmd("quickshell -p /usr/share/ursaos/shell")
    hl.exec_cmd("/usr/bin/ursaos-monitor-watch")
end)

-----------------------
---- LOOK AND FEEL ----
-----------------------
hl.config({
    general = {
        gaps_in          = 6,
        gaps_out         = 10,
        border_size      = 1,
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
        col = {
            active_border   = "rgba(5db89e88)",
            inactive_border = "rgba(2b393488)",
        },
    },

    decoration = {
        rounding         = 14,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,

        shadow = {
            enabled      = true,
            range        = 16,
            render_power = 3,
            color        = 0x66000000,
        },

        blur = {
            enabled  = true,
            size     = 6,
            passes   = 2,
            vibrancy = 0.15,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        background_color         = "rgb(101514)",
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        force_default_wallpaper  = 0,
    },

    input = {
        kb_layout    = "de",
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll = true,
            tap_to_click   = true,
        },
    },
})

hl.curve("taiga", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0 } } })
hl.animation({ leaf = "global",     enabled = true, speed = 4, bezier = "taiga" })
hl.animation({ leaf = "windows",    enabled = true, speed = 3, bezier = "taiga", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "taiga", style = "popin 94%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 2, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "taiga", style = "slide" })

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

---------------------
---- KEYBINDINGS ----
---------------------
local mainMod = "SUPER"

-- Core apps & window control
hl.bind(mainMod .. " + Space",  hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleLauncher"))
hl.bind(mainMod .. " + slash",  hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleKeybindings"))
hl.bind(mainMod .. " + Tab",    hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos switcherNext"))
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos switcherPrev"))
hl.bind(mainMod .. " + comma",  hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleSettings"))
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleMonitor"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleClipboard"))
hl.bind(mainMod .. " + L",      hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos lock"))
hl.bind(mainMod .. " + X",      hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos togglePower"))
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + W",      hl.dsp.window.close())
hl.bind(mainMod .. " + V",      hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos cycleWindowMode"))
hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + P",      hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J",      hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exit())

-- Focus movement
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Workspaces 1–5
for i = 1, 5 do
    hl.bind(mainMod .. " + " .. i,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

-- Scroll through workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mouse
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Media, volume & brightness keys (with instant Taiga OSD)
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+ && quickshell ipc -p /usr/share/ursaos/shell call ursaos showVolumeOsd"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && quickshell ipc -p /usr/share/ursaos/shell call ursaos showVolumeOsd"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && quickshell ipc -p /usr/share/ursaos/shell call ursaos showVolumeOsd"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+ && quickshell ipc -p /usr/share/ursaos/shell call ursaos showBrightnessOsd"),              { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%- && quickshell ipc -p /usr/share/ursaos/shell call ursaos showBrightnessOsd"),              { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -d '*kbd_backlight*' set 10%+ && quickshell ipc -p /usr/share/ursaos/shell call ursaos showKbdBrightnessOsd"), { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("brightnessctl -d '*kbd_backlight*' set 10%- && quickshell ipc -p /usr/share/ursaos/shell call ursaos showKbdBrightnessOsd"), { locked = true, repeating = true })
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),                                 { locked = true })
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"),                           { locked = true })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"),                           { locked = true })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),                             { locked = true })

-- Screenshot overlay (region / window / screen)
hl.bind("Print",                  hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleScreenshot"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("quickshell ipc -p /usr/share/ursaos/shell call ursaos toggleScreenshot"))

----------------------
---- WINDOW RULES ----
----------------------
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name     = "fix-xwayland-drags",
    match    = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- Compact UrsaOS utility apps open floating & centered (still movable/resizable via Super+mouse)
hl.window_rule({
    name   = "ursaos-float-utilities",
    match  = { class = "^org\\.quickshell$", title = "^(Über UrsaOS|Taschenrechner)$" },
    float  = true,
    center = true,
})

-- Laptop clamshell mode (safe no-op on desktops without a lid switch)
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("/usr/bin/ursaos-clamshell close"))
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("/usr/bin/ursaos-clamshell open"))

-- Persistent user overrides written by UrsaOS Settings (Displays, Input, Gaps)
local ursaos_user_cfg = (os.getenv("HOME") or "") .. "/.config/hypr/ursaos-user.lua"
local uf = io.open(ursaos_user_cfg, "r")
if uf then
    uf:close()
    pcall(dofile, ursaos_user_cfg)
end

-- Dynamic clamshell state written by ursaos-clamshell
local ursaos_clam_cfg = (os.getenv("HOME") or "") .. "/.config/hypr/ursaos-clamshell.lua"
local cf = io.open(ursaos_clam_cfg, "r")
if cf then
    cf:close()
    pcall(dofile, ursaos_clam_cfg)
end
