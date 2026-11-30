local M = ...
local addon = M.addon()

-- Minimal mocks for PlayerFrame, GameTooltip (with OnTooltipLayout & GetSpell), and settings UI.
local player = CreateFrame("Frame", "PlayerFrame", UIParent)
player.healthbar = CreateFrame("StatusBar", "PlayerFrameHealthBar", player)
player.healthbar:SetSize(120, 14)
player.manabar = CreateFrame("StatusBar", "PlayerFrameManaBar", player)
player.manabar:SetSize(120, 12)
PlayerFrameHealthBarText = player.healthbar:CreateFontString("PlayerFrameHealthBarText")
PlayerFrameManaBarText = player.manabar:CreateFontString("PlayerFrameManaBarText")
PlayerName = player:CreateFontString("PlayerName")
local capturedNameFont
local nameFont, namePoints, nameJustify = {}, {}, "CENTER"
function PlayerName:SetFont(path, size, flags)
    capturedNameFont, nameFont = path, { path, size, flags }
    return true
end
function PlayerName:GetFont() return unpack(nameFont) end
function PlayerName:SetPoint(point, relative, relativePoint, x, y)
    local anchor = { point, relative, relativePoint, x or 0, y or 0 }
    for i, old in ipairs(namePoints) do
        if old[1] == point then namePoints[i] = anchor; return end
    end
    namePoints[#namePoints + 1] = anchor
end
function PlayerName:ClearAllPoints() namePoints = {} end
function PlayerName:GetNumPoints() return #namePoints end
function PlayerName:GetPoint(i) local point = namePoints[i or 1]; if point then return unpack(point) end end
function PlayerName:SetJustifyH(value) nameJustify = value end
function PlayerName:GetJustifyH() return nameJustify end
local function nameAt(point, x, y)
    return #namePoints == 1 and namePoints[1][1] == point and namePoints[1][4] == x and namePoints[1][5] == y
end
PlayerName:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
PlayerName:SetPoint("CENTER", player, "TOP", 0, -10)

UnitExists = function(u) return u == "player" or u == "target" end
UnitHealth = function() return 1200 end
UnitHealthMax = function() return 1500 end
UnitPower = function() return 800 end
UnitPowerMax = function() return 1000 end
UnitIsDeadOrGhost = function() return false end
UnitIsConnected = function() return true end
UnitClass = function() return "Paladin", "PALADIN" end
UnitPowerType = function() return 0, "MANA" end
GetSpellInfo = function(id)
    if id == 19740 then return "Blessing of Might", "Rank 1", "Interface\\Icons\\Spell_Holy_FistOfJustice" end
end

local tip = GameTooltip or CreateFrame("GameTooltip", "GameTooltip", UIParent)
GameTooltip = tip
tip.scripts = tip.scripts or {}
tip.HasScript = function(_, name)
    return name == "OnTooltipLayout" or name == "OnTooltipSetSpell" or name == "OnTooltipCleared" or name == "OnShow"
end
tip.GetSpell = function() return "Blessing of Might", "Rank 1", 19740 end
tip.GetItem = function() return nil end
tip.GetUnit = function() return nil end
tip.GetOwner = function() return nil end
tip.SetOwner = function() end
tip.FadeOut = function() end
tip.GetAnchorType = function() return "ANCHOR_NONE" end
tip.SetAnchorType = function() end
tip.GetBackdrop = function() return { bgFile = "", edgeFile = "" } end
tip.GetBackdropColor = function() return 0, 0, 0, 1 end
tip.GetBackdropBorderColor = function() return 1, 1, 1, 1 end
tip.GetEffectiveScale = function(self) return self:GetScale() end
local origCreateTex = tip.CreateTexture
tip.CreateTexture = function(self, ...)
    local t = origCreateTex(self, ...)
    t.SetGradientAlpha = function() end
    t.SetBlendMode = function() end
    return t
end
tip.lines = {}
tip.NumLines = function(self) return #self.lines end
tip.AddLine = function(self, leftText, r, g, b)
    local idx = #self.lines + 1
    local left = self:CreateFontString("GameTooltipTextLeft" .. idx)
    left:SetFont("Fonts\\FRIZQT__.TTF", idx == 1 and 14 or 12, "")
    left:SetText(leftText or "")
    left:SetTextColor(r or 1, g or 1, b or 1)
    left.GetTextColor = function() return r or 1, g or 1, b or 1 end
    left.GetStringWidth = function() return #(left:GetText() or "") * 6 end
    left.GetHeight = function() return 14 end
    left.GetNumPoints = function() return 0 end
    left.GetPoint = function() return nil end
    local right = self:CreateFontString("GameTooltipTextRight" .. idx)
    right:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
    right:SetText("")
    right:Hide()
    right.GetStringWidth = function() return #(right:GetText() or "") * 6 end
    right.GetHeight = function() return 14 end
    right.GetNumPoints = function() return 0 end
    right.GetPoint = function() return nil end
    self.lines[idx] = { left = left, right = right }
end
IsAltKeyDown = function() return false end
GetCVar = function(k) if k == "gxResolution" then return "1920x1080" end end
geterrorhandler = function() return error end

M.load(addon, "settings_profiles.lua")
M.load(addon, "settings_window.lua")
M.load(addon, "appearance.lua")
M.load(addon, "unit_values.lua")
M.load(addon, "tooltip_options.lua")
M.load(addon, "pretty_tooltip.lua")
M.load(addon, "pretty_spell_tooltip.lua")
M.event("ADDON_LOADED", "DrakeishUI")

local S = addon.Settings

-- 1. Shared font catalog has all 16 fonts across appearance and unit_values.
assert(#addon.FontCatalog == 16)
assert(#S.byID["appearance.font"].choices == 17)
assert(#S.byID["unit.target.font"].choices == 17)
assert(#S.byID["unit.player.nameFont"].choices == 17)
assert(addon.ResolveFontPath("ptsans"):find("PTSansNarrow.ttf", 1, true))
assert(addon.ResolveFontPath("morpheus") == "Fonts\\MORPHEUS.TTF")

-- 2. Player frame values & name text customization.
M.event("PLAYER_ENTERING_WORLD")
assert(S:Set("unit.player.health", "always"))
assert(S:Set("unit.player.valAnchor", "LEFT") and S:Set("unit.player.valX", 6))
assert(S:Set("unit.player.nameFont", "firasans") and S:Set("unit.player.nameSize", 14))
assert(S:Set("unit.player.nameMode", "never"))
assert(PlayerName:GetAlpha() == 0)
assert(S:Set("unit.player.nameMode", "always"))
assert(PlayerName:GetAlpha() == 1)
local _, pSize = PlayerName:GetFont()
assert(capturedNameFont and capturedNameFont:find("FiraSans-Regular.ttf", 1, true) and pSize == 14)

-- A unit's own name settings win over "Unit frame text", also after the appearance code styles names again.
assert(S:Set("unit.player.nameFont", "inherit"))
assert(S:Set("appearance.units.size", 11) and S:Set("appearance.units.outline", "OUTLINE"))
local function nameIs(size, flags, what)
    local _, gotSize, gotFlags = PlayerName:GetFont()
    assert(gotSize == size and gotFlags == flags, what .. ": " .. tostring(gotSize) .. " " .. tostring(gotFlags))
end
assert(S:Set("unit.player.nameSize", 18))
nameIs(18, "OUTLINE", "name size lost to the Unit frame text size")
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "UNIT_SPELLCAST_STOP", "PLAYER_ENTERING_WORLD" }) do
    M.event(event)
    nameIs(18, "OUTLINE", "name size lost after " .. event)
end
assert(S:Set("unit.player.nameOutline", "THICKOUTLINE"))
M.event("UNIT_SPELLCAST_STOP")
nameIs(18, "THICKOUTLINE", "name outline")
assert(S:Set("unit.player.nameFont", "firasans"))
M.event("UNIT_SPELLCAST_STOP")
assert(PlayerName:GetFont():find("FiraSans", 1, true), "name font lost after a spell cast")
assert(S:Set("unit.player.nameFont", "inherit") and S:Set("unit.player.nameSize", 0) and
    S:Set("unit.player.nameOutline", "legacy"))
nameIs(11, "OUTLINE", "back to Unit frame text")
assert(S:Set("appearance.units.size", 14))
nameIs(14, "OUTLINE", "Unit frame text size")
assert(S:Set("appearance.units.size", 0) and S:Set("appearance.units.outline", "current"))
nameIs(11, "", "back to the game's font")

-- Values: the same rule. A changed size or outline wins; the defaults follow Unit frame text.
local function valueFont()
    for _, frame in ipairs(M.frames) do
        if frame.kind == "FontString" and frame.drakeishBar == player.healthbar then
            local _, size, flags = frame:GetFont()
            return size, flags
        end
    end
end
player.healthbar:SetSize(120, 30)
assert(S:Set("appearance.units.size", 12))
M.event("UNIT_HEALTH", "player")
assert(valueFont() == 12, "default value size should follow Unit frame text, got " .. tostring(valueFont()))
assert(S:Set("unit.player.size", 20))
assert(valueFont() == 20, "value size lost to the Unit frame text size, got " .. tostring(valueFont()))
assert(S:Set("unit.player.size", 9) and S:Set("appearance.units.size", 0))

-- Offsets move the name from where it is; they must not jump to the middle of the health bar.
assert(S:Set("unit.player.nameX", 5) and nameAt("CENTER", 5, -10), "horizontal offset")
assert(S:Set("unit.player.nameY", 3) and nameAt("CENTER", 5, -7), "vertical offset piled up or jumped")
-- The game or a bar size change anchors it again: the offset follows.
PlayerName:ClearAllPoints()
PlayerName:SetPoint("BOTTOMLEFT", player.healthbar, "TOPLEFT", 0, 2)
assert(nameAt("BOTTOMLEFT", 5, 5), "offset not applied to the new place")
assert(S:Set("unit.player.nameAnchor", "RIGHT") and nameAt("RIGHT", 5, 3) and nameJustify == "RIGHT", "anchor point")
PlayerName:ClearAllPoints()
PlayerName:SetPoint("BOTTOMLEFT", player.healthbar, "TOPLEFT", 0, 4)
assert(nameAt("RIGHT", 5, 3), "chosen anchor was undone")
assert(S:Set("unit.player.nameAnchor", "legacy") and S:Set("unit.player.nameX", 0) and S:Set("unit.player.nameY", 0))
assert(nameAt("BOTTOMLEFT", 0, 4) and nameJustify == "CENTER", "did not go back to the latest place")

-- In a vehicle the player frame shows the vehicle, so its text must too.
player.unit = "vehicle"
local exists, health = UnitExists, UnitHealth
UnitExists = function(u) return u == "vehicle" or exists(u) end
UnitHealth = function(u) return u == "vehicle" and 4321 or health(u) end
M.event("UNIT_HEALTH", "vehicle")
local shown
for _, frame in ipairs(M.frames) do
    if frame.kind == "FontString" and frame.drakeishBar == player.healthbar then shown = frame:GetText() end
end
assert(shown == "4.3k", "vehicle health not shown: " .. tostring(shown))
player.unit, UnitExists, UnitHealth = nil, exists, health

-- 3. Tooltip scale applies and restores cleanly.
tip:SetScale(1)
assert(S:Set("tooltip.scale", 1.25))
assert(math.abs(tip:GetScale() - 1.25) < 0.001)
assert(S:Set("tooltip.scale", 1))
assert(math.abs(tip:GetScale() - 1) < 0.001)

-- 4. Pretty spell tooltip formats icon, header, divider, body, and Alt Spell ID.
tip:AddLine("Blessing of Might", 1, 1, 1)
GameTooltipTextRight1:SetText("Rank 1")
GameTooltipTextRight1:Show()
tip:AddLine("25 Mana", 1, 1, 1)
tip:AddLine("Places a Blessing on the friendly target, increasing attack power.", 1, 0.82, 0)
tip:Show()
tip.scripts.OnTooltipSetSpell(tip)
tip.scripts.OnTooltipLayout(tip)
local st = addon.PrettyTooltip.states[tip]
assert(st.kind == "spell" and st.active and st.spellArt)
assert(st.spellArt.icon:IsShown())
assert(not st.spellArt.spellID:IsShown())
IsAltKeyDown = function() return true end
tip.scripts.OnTooltipLayout(tip)
assert(st.spellArt.spellID:IsShown() and st.spellArt.spellID:GetText() == "Spell ID 19740")

print("To-Do polish: fonts, player/unit text, tooltip scale and pretty spell tooltips passed")
