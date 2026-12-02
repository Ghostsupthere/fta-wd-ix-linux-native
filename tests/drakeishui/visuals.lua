-- The Visuals section: every client option the page names exists, values go to the client and back, the custom
-- visuals switch and parents grey out what depends on them, and nothing is stored in a profile.
local M = ...
local source = assert(io.open("Engine/Source/ModernAssets/WxlGrass/EnvironmentOptions.hpp")):read("*a")
local defaults, ranges, values = {}, {}, {}
for key, low, high, initial in source:gmatch('{"([%w%.]+)", ([%-%d%.]+), ([%-%d%.]+), ([%-%d%.]+), %a+}') do
    defaults[key], ranges[key], values[key] = tonumber(initial), { tonumber(low), tonumber(high) }, tonumber(initial)
end
local saves, asked = 0, {}
function WarcraftXL_GetEnvironmentOption(key) return values[key] end
function WarcraftXL_GetEnvironmentOptionDefault(key) asked[key] = true; return defaults[key] end
function WarcraftXL_SetEnvironmentOption(key, value)
    if not ranges[key] then return false end
    values[key] = math.max(ranges[key][1], math.min(ranges[key][2], value))
    return true
end
function WarcraftXL_SaveEnvironmentOptions() saves = saves + 1; return true end
-- The client's own page and game menu button, as the game builds them before the add-on loads.
local effects = { name = "Effects", hasChildren = true, collapsed = false }
WXLNativeAtmospherePanel = { name = "Visuals & Guidance", parent = "Effects" }
local redraws = 0
VideoOptionsFrame = { categoryList = { { name = "Resolution" }, effects, WXLNativeAtmospherePanel, { name = "Sound" } },
    categoryFrame = { update = function() redraws = redraws + 1 end } }
GameMenuFrame = CreateFrame("Frame", "GameMenuFrame", UIParent)
GameMenuButtonOptions = CreateFrame("Button", "GameMenuButtonOptions", GameMenuFrame)
GameMenuButtonSoundOptions = CreateFrame("Button", "GameMenuButtonSoundOptions", GameMenuFrame)
GameMenuButtonWXLVisuals = CreateFrame("Button", "GameMenuButtonWXLVisuals", GameMenuFrame)
function HideUIPanel(frame) frame:Hide() end
SlashCmdList.WXLVISUALS = function() error("the client's own page was opened") end
local addon = M.addon()
addon.Layout = { DB = function() return {} end }
addon.CharacterPanel = { Config = function() return {} end, ApplyBodyBackground = function() end,
    ApplyModelBackdrop = function() end, ApplyGearSummaryVisibility = function() end }
addon.GetModuleConfig = function() return {} end
function InCombatLockdown() return false end
M.load(addon, "settings_profiles.lua")
M.load(addon, "profile_exchange.lua")
M.load(addon, "settings_character.lua")
M.load(addon, "visual_options.lua")
M.load(addon, "settings_window.lua")
local S = addon.Settings
M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_ENTERING_WORLD")

for key in pairs(asked) do assert(defaults[key], "page names an option the client lacks: " .. key) end
local count, pages = 0, {}
for _, option in ipairs(S.options) do
    if option.category == "Visuals" then
        count = count + 1
        assert(option.page or option.home, option.id .. " has no page")
        if option.page then pages[option.page] = true end
        local value = S:Get(option.id)
        assert(value ~= nil, option.id)
        if option.type == "slider" then
            local key = option.id:gsub("^visuals%.", "")
            assert(option.min >= ranges[key][1] and option.max <= ranges[key][2], "slider outside client range: " .. key)
            assert(math.abs(value - defaults[key]) < 1e-6, "default does not survive the step: " .. key)
        end
    end
end
for _, name in ipairs({ "Picture", "Sky and Atmosphere", "Lighting", "Water and Terrain", "Effects" }) do
    assert(pages[name], "missing page " .. name)
end
for id, section in pairs({ ["visuals.text.hideAreaNames"] = "Screen Messages",
    ["visuals.text.tooltipItemIds"] = "Tooltips", ["visuals.addons.questTracker"] = "Add-ons" }) do
    assert(S.byID[id].home[1] == section, id .. " belongs in " .. section)
end

-- One menu: the client's Video entry is gone, Effects loses its expand arrow, and the game menu button leads here.
assert(#VideoOptionsFrame.categoryList == 3 and redraws == 1)
for _, entry in ipairs(VideoOptionsFrame.categoryList) do assert(entry ~= WXLNativeAtmospherePanel) end
assert(effects.hasChildren == nil and effects.collapsed == nil)
assert(GameMenuButtonWXLVisuals:GetText() == "FTA Settings")
assert(not DrakeishUISettingsGameMenuButton, "a second game menu button was added")
GameMenuButtonWXLVisuals.scripts.OnClick(GameMenuButtonWXLVisuals)
assert(DrakeishUISettingsWindow:IsVisible())
DrakeishUISettingsWindow:Hide()
SlashCmdList.WXLVISUALS()

local function off(id) local o = S.byID[id]; return o.disabled and o.disabled() or false end
assert(not off("visuals.image.bloom") and off("visuals.image.bloomStrength"))
assert(off("visuals.atmosphere.fog") and off("visuals.water.modern"))
assert(S:Set("visuals.custom.sky", true) and values["atmosphere.preview"] == 1)
assert(S:Get("visuals.custom.water") == true, "one switch, shown on several pages")
assert(not off("visuals.atmosphere.fog") and not off("visuals.atmosphere.mist") and off("visuals.atmosphere.mistStrength"))
assert(S:Set("visuals.atmosphere.fog", false) and off("visuals.atmosphere.mist"))
assert(S:Set("visuals.image.temperature", -0.05) and S:Get("visuals.image.temperature") == -0.05)
assert(S:Set("visuals.image.temperature", 0) and tostring(S:Get("visuals.image.temperature")):match("^%-?0$"))
saves = 0
M.tick(2)
assert(saves == 1, "saved once after the changes")
local export = S:ExportProfile()
assert(not export:find("visuals", 1, true), "visual settings stay out of profiles")
S:Open("Visuals")
assert(DrakeishUISettingsWindow:IsVisible())
-- Resetting a page touches that page only, and leaves the switch the visual pages share.
assert(S:Set("visuals.image.bloom", true) and S:Set("visuals.atmosphere.fog", false))
assert(S:Set("visuals.addons.questTracker", not S:Get("visuals.addons.questTracker")))
local tracker = values["addons.questTracker"]
local clicked
for _, frame in ipairs(M.frames) do
    if frame.GetText and frame:GetText() == "Reset this page" then frame.scripts.OnClick(frame); clicked = true end
end
assert(clicked, "no page reset button")
assert(values["image.bloom"] == defaults["image.bloom"], "the open page was not reset")
assert(values["atmosphere.preview"] == 1 and values["atmosphere.fog"] == 0, "another page was reset")
assert(values["addons.questTracker"] == tracker)
S:Open("Add-ons")
S:Open("Screen Messages")
S:Open("Visuals")
S:Reset("Visuals")
assert(values["atmosphere.preview"] == 0 and values["atmosphere.fog"] == defaults["atmosphere.fog"])
print(("Visuals section: %d client controls, round trip, greying, saving, page reset and the single menu passed"):format(count))
