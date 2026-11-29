local M = ...
local addon = M.addon()
local frame = CreateFrame("Button", "CustomPartyFrame1", UIParent)
frame:SetSize(140, 40)
frame.portrait = frame:CreateTexture()
frame.level = frame:CreateFontString()
frame.name = frame:CreateFontString()
frame.overlayFrame = CreateFrame("Frame", nil, frame)
frame.overlay, frame.background = frame.overlayFrame:CreateTexture(), frame:CreateTexture()
frame.healthBar, frame.powerBar = CreateFrame("StatusBar", nil, frame), CreateFrame("StatusBar", nil, frame)
frame.healthBar:SetSize(85, 11)
frame.powerBar:SetSize(87, 7)
local raid = CreateFrame("Button", "DrakeishUI_RaidUnit1", UIParent)
raid.health = CreateFrame("StatusBar", nil, raid)
raid.bg, raid.border = raid:CreateTexture(), raid:CreateTexture()
raid.powerText = raid:CreateFontString()
M.load(addon, "settings_profiles.lua")
M.load(addon, "unit_bar_sizes.lua")
local S, B = addon.Settings, addon.UnitBarSizes
function DrakeishUI_RefreshPartyFrames() B:ResizeParty(frame) end
function DrakeishUI_UpdateRaidFrames() B:ResizeRaid(raid, B:RaidMetrics(72, 36, false)) end
M.event("ADDON_LOADED", "DrakeishUI")
assert(frame:GetWidth() == 140 and frame.overlay:IsShown() and not raid.drakeishPowerBar)
-- Each width slider leaves the other bar alone.
assert(S:Set("unit.party.healthWidth", 120))
assert(frame.healthBar:GetWidth() == 120 and frame.powerBar:GetWidth() == 87)
assert(S:Set("unit.party.healthWidth", -1))
assert(S:Set("unit.party.powerWidth", 150))
assert(frame.healthBar:GetWidth() == 85)
-- The chosen power length shows past the 2 units tucked under the portrait.
assert(frame:GetWidth() == 205 and frame.powerBar:GetWidth() == 152 and frame.healthBar:GetWidth() == 85)
-- The party art is rebuilt from a portrait piece and grid cells instead of flat boxes.
local art = frame.drakeishArt
assert(not frame.overlay:IsShown() and art.front.ring:IsShown() and art.back.ring:IsShown())
-- Power now ends past health, so the middle border gains a corner (3 pieces more than the 10).
assert(art.front.cells.used == 13 and art.back.cells.used == 13 and art.front.cells[1]:IsShown())
local function farEdge(pool)
    local far = 0
    for i = 1, pool.used do far = math.max(far, pool[i].point[4] + pool[i]:GetWidth()) end
    return far
end
-- Health is stock (85) and the chosen power length 150: the art ends 16 past the longer one.
assert(farEdge(art.front.cells) == 166, farEdge(art.front.cells))
-- The ring must land where the stock 150x75 art has it: centred on the frame, 9 below.
-- Portrait centre is (24, -20) in the frame, so the art's top left is 29 left and 28.5 up.
local function placed(ring, x, y)
    local p = ring.point
    return p[1] == "TOPLEFT" and p[2] == frame.portrait and p[3] == "CENTER" and p[4] == x and p[5] == y
end
assert(placed(art.front.ring, -29, 28.5), "front ring misplaced")
assert(placed(art.back.ring, -29, 28.5), "back ring misplaced")
assert(not B:PartyFlash({}, true))
assert(B:PartyFlash(frame, true) and art.flash.ring:IsShown() and art.flash.cells[1].blend == "ADD")
assert(B:PartyFlash(frame, false) and not art.flash.ring:IsShown() and not art.flash.cells[1]:IsShown())
M.combat = true
assert(S:Set("unit.party.healthHeight", 30) and S.pending["unit.party.healthHeight"])
assert(frame.healthBar:GetHeight() == 11)
M.combat = false
M.event("PLAYER_REGEN_ENABLED")
assert(frame.healthBar:GetHeight() == 30 and frame:GetHeight() == 65)
assert(S:Set("unit.party.portraitScale", 150))
assert(frame.portrait:GetWidth() == 60 and frame.portrait.point[1] == "CENTER" and frame.portrait.point[5] == -30)
assert(frame.healthBar.point[5] == -22 and art.front.ring:GetHeight() == 112.5 and art.front.ring.point[2] == frame.portrait)
assert(frame:GetHeight() == 65 and frame:GetWidth() == 35 + 30 + 150)
assert(S:Set("unit.party.portraitScale", 100) and frame.portrait:GetWidth() == 40 and frame.healthBar.point[5] == -12)
assert(S:Set("unit.raid.powerBar", true))
assert(S:Set("unit.raid.powerWidth", 130))
assert(S:Set("unit.raid.healthHeight", 25))
assert(raid:GetWidth() == 130 and raid:GetHeight() == 33)
assert(raid.health:GetHeight() == 25 and raid.powerText.point[2] == raid.drakeishPowerBar)
assert(raid.bg.anchor == raid.health and raid.border.anchor == raid.health)
assert(B:RaidMetrics(72, 18, true) == 72)
function UnitPowerType() return 1, "RAGE" end
function UnitIsDeadOrGhost() return M.dead end
function UnitIsConnected() return true end
PowerBarColor = { RAGE = {r=1,g=0,b=0} }
local power = raid.drakeishPowerBar
function power:SetStatusBarColor(r,g,b) self.rgb = {r,g,b} end
B:UpdateRaidPower(raid, "raid1", 30, 100)
assert(power.value == 30 and power.rgb[1] == 1)
M.dead = true
B:UpdateRaidPower(raid, "raid1", 30, 100)
assert(power.value == 0)
S:Reset("Party and Raid")
assert(frame:GetWidth() == 140 and frame:GetHeight() == 40 and frame.overlay:IsShown() and not art.front.ring:IsShown())
assert(not art.front.cells[1]:IsShown() and not art.back.cells[1]:IsShown() and frame.level.point[1] == "RIGHT")
assert(not frame.drakeishCustom and not B:PartyFlash(frame, true))
assert(not power:IsShown() and raid:GetWidth() == 72 and raid:GetHeight() == 36)
assert(raid.health.anchor == raid and raid.powerText.point[2] == raid.health)
print("Party and raid bar sizes, power strip, combat queue, and stock reset passed")
