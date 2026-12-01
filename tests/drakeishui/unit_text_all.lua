-- The separate health and power text settings and class coloured names work on every unit frame.
local M = ...
local addon = M.addon()
M.load(addon, "settings_profiles.lua")
M.load(addon, "unit_values.lua")
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
UnitHealth, UnitHealthMax = function() return 41 end, function() return 82 end
UnitPower, UnitPowerMax = function() return 7 end, function() return 9 end
UnitIsDeadOrGhost = function() return false end
UnitIsConnected = function() return true end
UnitPowerType = function() return 0, "MANA" end
UnitIsPlayer = function() return true end
UnitClass = function() return "Mage", "MAGE" end
M.units = {}

local rows = {
    { "player", "PlayerFrame", "player", "PlayerName" },
    { "target", "TargetFrame", "target", "TargetFrameTextureFrameName" },
    { "targettarget", "TargetFrameToT", "targettarget", "TargetFrameToTTextureFrameName" },
    { "focus", "FocusFrame", "focus", "FocusFrameTextureFrameName" },
    { "focustarget", "FocusFrameToT", "focustarget", "FocusFrameToTTextureFrameName" },
    { "pet", "PetFrame", "pet", "PetName" },
    { "party", "CustomPartyFrame1", "party1" },
    { "boss", "Boss1TargetFrame", "boss1", "Boss1TargetFrameTextureFrameName" },
    { "arena", "ArenaEnemyFrame1", "arena1", "ArenaEnemyFrame1Name" },
}
local made = {}
for _, row in ipairs(rows) do
    local group, frameName, unit, nameName = unpack(row)
    M.units[unit] = unit
    local frame = CreateFrame("Button", frameName, UIParent)
    local health, power = CreateFrame("StatusBar", nil, frame), CreateFrame("StatusBar", nil, frame)
    health:SetSize(120, 20)
    power:SetSize(120, 16)
    if group == "party" then
        frame.healthBar, frame.powerBar, frame.name = health, power, frame:CreateFontString()
    else
        frame.healthbar, frame.manabar = health, power
        _G[frameName .. "ManaBar"] = power
    end
    made[group] = { frame = frame, health = health, power = power, name = group == "party" and frame.name or frame:CreateFontString(nameName) }
end
M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_ENTERING_WORLD")
local S = addon.Settings
local function set(id, value) assert(S:Set(id, value), id) end

-- The value text drawn over one bar.
local function on(bar)
    for _, region in ipairs(M.frames) do
        if region.kind == "FontString" and region.parent and region.parent.anchor == bar and region:IsShown() then
            return region
        end
    end
end
for _, row in ipairs(rows) do
    local group = row[1]
    local prefix, parts = "unit." .. group .. ".", made[group]
    set(prefix .. "health", "always"); set(prefix .. "power", "always")
    set(prefix .. "format", "max"); set(prefix .. "powerFormat", "percent")
    set(prefix .. "size", 12); set(prefix .. "powerSize", 10)
    set(prefix .. "valX", 6); set(prefix .. "powerY", -3)
    set(prefix .. "nameClassColor", true)
    addon.RefreshUnitValues()
    local health, power = on(parts.health), on(parts.power)
    assert(health and power, group .. ": value text missing")
    assert(health:GetText() == "41 / 82" and power:GetText() == "78%", group .. ": formats")
    assert(health.fontSize == 12 and power.fontSize == 10, group .. ": font sizes")
    assert(health.point[4] == 6 and health.point[5] == 0, group .. ": health offset")
    assert(power.point[4] == 0 and power.point[5] == -3, group .. ": power offset")
    assert(parts.name:GetTextColor() == 0.25, group .. ": name class colour")
end
-- With custom text off, the Text tab says so above those settings and offers to turn it on.
set("unit.target.health", "legacy")
addon.Layout = { DB = function() return { settingsPage = { category = "Unit Frames", page = "Target", tab = "Text" } } end }
M.load(addon, "settings_window.lua")
S:Open()
local function shown(text)
    for _, frame in ipairs(M.frames) do
        local row = frame.parent
        if frame.text == text and frame:IsShown() and (not row or row:IsShown()) then return frame end
    end
end
local turnOn = assert(shown("Turn on"), "no notice for text that is off")
assert(shown("Custom health text is off: these settings do nothing yet."), "notice text")
assert(not shown("Custom power text is off: these settings do nothing yet."), "notice on text that is on")
turnOn.scripts.OnClick(turnOn)
assert(S:Get("unit.target.health") == "always", "Turn on did nothing")
assert(not shown("Turn on"), "notice stayed")
print("Unit text settings: all nine other frame types take separate health, power and name class colour passed")
