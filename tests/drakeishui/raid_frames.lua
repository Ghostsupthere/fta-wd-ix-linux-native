-- Turning compact raid frames on with a raid present: every member gets a sized, shown cell.
local mock = ...
local base = CreateFrame
local noop = function() end
function CreateFrame(...)
    local frame = base(...)
    for _, name in ipairs({ "RegisterForClicks", "SetStatusBarColor", "SetAttribute", "SetWordWrap",
        "SetNonSpaceWrap" }) do rawset(frame, name, noop) end
    return frame
end

local members = 25
GetNumRaidMembers = function() return members end
GetNumPartyMembers = function() return 4 end
GetRaidRosterInfo = function(i)
    if i > members then return nil end
    return "Member" .. i, 0, math.floor((i - 1) / 5) + 1
end
UnitGUID = function(unit) return unit and unit:match("^raid") and unit or nil end
UnitExists = function(unit) return UnitGUID(unit) ~= nil end
UnitName = function(unit) return "Averylongname " .. unit end
UnitIsUnit = function() return false end
UnitIsConnected = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitIsGhost = function() return false end
UnitIsDead = function() return false end
UnitClass = function() return "Paladin", "PALADIN" end
UnitHealth = function() return 50 end
UnitHealthMax = function() return 100 end
UnitPower = function() return 50 end
UnitPowerMax = function() return 100 end
UnitPowerType = function() return 0 end
UnitInRange = function() return true end
CheckInteractDistance = function() return true end
RAID_CLASS_COLORS = { PALADIN = { r = 1, g = 0.5, b = 0.7 } }

local addon = mock.addon()
assert(loadfile(mock.directory .. "/modules/raidframes.lua"))("DrakeishUI", addon)
DrakeishUI_GetRaidFramesState = function() return 1 end
party_state, hide_pet_frame_state = 0, 1
DrakeishUI_UpdateRaidFrames()

assert(DrakeishUI_RaidFrames:IsShown(), "raid frames hidden")
local shown = 0
for i = 1, 40 do
    local cell = _G["DrakeishUI_RaidUnit" .. i]
    if cell:IsShown() then
        shown = shown + 1
        assert(cell:GetWidth() == 72 and cell:GetHeight() == 36, "cell size")
    end
end
assert(shown == members, "expected " .. members .. " cells, got " .. shown)
local cell = DrakeishUI_RaidUnit1
assert(cell.nameText:GetText() == "Averylongname raid1", "name cut by the add-on")
assert(cell.nameWide == false, "name runs into the corner percentage")
cell.healthText:SetAlpha(0) -- what custom health values do
addon.LayoutRaidName(cell)
assert(cell.nameWide == true and cell.nameText.point[1] == "TOPRIGHT", "name does not use the free corner")
DrakeishUI_UpdateRaidFrames()
assert(cell.nameWide == true, "full-width name lost on the next update")

-- With the custom health values loaded too, a full cell's name must still reach the right edge.
mock.load(addon, "settings_profiles.lua")
mock.load(addon, "unit_values.lua")
mock.event("ADDON_LOADED", "DrakeishUI")
mock.event("PLAYER_ENTERING_WORLD")
cell.healthText:SetAlpha(1)
addon.Settings:Set("unit.raid.health", "always")
addon.RefreshUnitValues()
assert(mock.find("FontString", "50", true) or cell.healthText:GetAlpha() == 0, "custom values not active")
local function wide(when)
    assert(cell.nameText.point[1] == "TOPRIGHT", when .. ": name stops at " .. tostring(cell.nameText.point[1]))
end
wide("custom values on")
DrakeishUI_UpdateRaidFrames()
wide("after a raid update")

-- Health and power text move independently, each from its own row.
local function at(text)
    local found = mock.find("FontString", text, true)
    return found.point[4], found.point[5]
end
addon.Settings:Set("unit.raid.format", "max")
addon.Settings:Set("unit.raid.separator", " h ")
addon.Settings:Set("unit.raid.powerFormat", "max")
addon.Settings:Set("unit.raid.powerSeparator", " h ")
addon.Settings:Set("unit.raid.power", "always")
UnitPower, UnitPowerMax = function() return 7 end, function() return 9 end
addon.RefreshUnitValues()
local _, powerRow = at("7 h 9")
addon.Settings:Set("unit.raid.valX", 6)
local hx, hy = at("50 h 100")
local px, py = at("7 h 9")
assert(hx == 6 and hy == 0, "health offset")
assert(px == 0 and py == powerRow and py < 0, "health offset moved the power text")
addon.Settings:Set("unit.raid.powerY", 3)
hx, hy = at("50 h 100")
px, py = at("7 h 9")
assert(hx == 6 and hy == 0 and px == 0 and py == powerRow + 3, "power offset")

-- Power has its own format.
addon.Settings:Set("unit.raid.powerFormat", "percent")
assert(mock.find("FontString", "50 h 100", true), "power format changed the health text")
assert(mock.find("FontString", "78%", true), "power format")
addon.Settings:Set("unit.raid.format", "current")
assert(mock.find("FontString", "78%", true), "health format changed the power text")

-- And its own font size.
local function sized(text) return mock.find("FontString", text, true).fontSize end
local healthSize = sized("50")
addon.Settings:Set("unit.raid.powerSize", 14)
assert(sized("78%") == 14 and sized("50") == healthSize, "power font size")
addon.Settings:Set("unit.raid.size", 12)
assert(sized("50") == 12 and sized("78%") == 14, "health font size")

-- Class coloured names survive other colouring and give it back when turned off.
local function color() local r, g, b = cell.nameText:GetTextColor(); return r .. " " .. g .. " " .. b end
cell.nameText:SetTextColor(0.2, 0.3, 0.4)
addon.Settings:Set("unit.raid.nameClassColor", true)
assert(color() == "1 0.5 0.7", "class colour: " .. color())
cell.nameText:SetTextColor(0.6, 0.6, 0.6)
assert(color() == "1 0.5 0.7", "class colour lost: " .. color())
addon.Settings:Set("unit.raid.nameClassColor", false)
assert(color() == "0.6 0.6 0.6", "colour not given back: " .. color())
CreateFrame = base
print("Compact raid frames: turned on in a raid, one sized cell per member and full names passed")
