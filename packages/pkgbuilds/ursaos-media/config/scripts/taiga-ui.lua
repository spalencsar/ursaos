-- SPDX-License-Identifier: GPL-3.0-or-later
-- UrsaOS Taiga minimal OSD helper for mpv
local mp = require("mp")

mp.register_script_message("taiga-show-playlist", function()
    local pl = mp.get_property_native("playlist") or {}
    if #pl == 0 then
        mp.osd_message("Playlist ist leer", 2)
        return
    end
    local pos = (mp.get_property_number("playlist-pos") or 0) + 1
    local lines = { string.format("Playlist (%d / %d)", pos, #pl) }
    local start_i = math.max(1, pos - 4)
    local end_i = math.min(#pl, start_i + 9)
    for i = start_i, end_i do
        local name = pl[i].title or pl[i].filename:match("([^/]+)$") or pl[i].filename
        local mark = (i == pos) and "▸ " or "  "
        lines[#lines + 1] = string.format("%s%d. %s", mark, i, name)
    end
    mp.osd_message(table.concat(lines, "\n"), 3.5)
end)

mp.observe_property("loop-file", "string", function(_, val)
    if val == "inf" then
        mp.osd_message("Wiederholen: Ein", 1.2)
    end
end)
