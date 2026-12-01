-- Power settings split off the health ones start as a copy of what was saved, and only once.
local M = ...
local function login(saved)
    DrakeishUI_Config = saved
    local addon = M.addon()
    M.character = "Tester"
    M.load(addon, "settings_profiles.lua")
    M.load(addon, "unit_values.lua")
    M.event("ADDON_LOADED", "DrakeishUI")
    M.event("PLAYER_ENTERING_WORLD")
    return addon.Settings, DrakeishUI_Config
end
local S = login(nil)
local saved = DrakeishUI_Config

local _, private = next(saved.characters)
-- What an older version saved: only the health ids, never seen by the new ones.
private.profile["unit.raid.format"] = "percent"
private.profile["unit.raid.short"] = false
private.profile["unit.raid.valY"] = 5
private.profile["unit.raid.size"] = 15
for _, key in ipairs({ "powerFormat", "powerShort", "powerY", "powerSize" }) do
    private.profile["unit.raid." .. key], private.migrated["unit.raid." .. key] = nil, nil
end
M.frames = { UIParent }
S = login(saved)
assert(S:Get("unit.raid.powerFormat") == "percent", "format not copied")
assert(S:Get("unit.raid.powerShort") == false, "compact numbers not copied")
assert(S:Get("unit.raid.powerY") == 5, "offset not copied")
assert(S:Get("unit.raid.powerSize") == 15, "font size not copied")
assert(S:Get("unit.player.powerFormat") == "current", "untouched unit changed")
S:Set("unit.raid.format", "max")
M.frames = { UIParent }
S = login(saved)
assert(S:Get("unit.raid.powerFormat") == "percent", "copied a second time")
print("Split text settings: older saves carry over to power once")
