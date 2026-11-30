-- The redrawn player frame: separate ring and box parts that follow any size.
local M = ...
local addon = M.addon()
local methods = getmetatable(UIParent).__index
function methods:GetNumPoints() return self.point and 1 or 0 end
function methods:GetPoint() return unpack(self.point, 1, 5) end
function methods:ClearAllPoints() self.point = nil end
function methods:SetDrawLayer(layer) self.layer = layer end
function methods:CreateTexture(name, layer)
    local texture = CreateFrame("Texture", name, self)
    texture.layer = layer or "ARTWORK"
    return texture
end
function methods:GetHitRectInsets() return 0, 0, 0, 0 end
function methods:SetHitRectInsets() end
function methods:GetBottom() return self.bottom end
function methods:GetTop() return self.top end
function methods:GetDrawLayer() return "OVERLAY" end
function methods:GetCenter() return 0, 0 end
function methods:SetTexCoord(...) self.coords = { ... } end
function methods:GetTexCoord() return 0, 0, 0, 1, 1, 0, 1, 1 end
-- As in the client, a colour with an alpha argument also sets the texture's alpha.
function methods:SetVertexColor(r, g, b, a) self.vertex = { r, g, b }; if a then self.alpha = a end end

local player = CreateFrame("Button", "PlayerFrame", UIParent)
PlayerPortrait = player:CreateTexture("PlayerPortrait")
PlayerPortrait:SetSize(56, 56)
-- The portrait needs a screen position before the resize code will scale it.
PlayerPortrait.left, PlayerPortrait.right, PlayerPortrait.top, PlayerPortrait.bottom = 62, 118, 85, 29
player.left, player.bottom = 20, 0
function PlayerPortrait:GetCenter() return 90, 57 end
local health = CreateFrame("StatusBar", "PlayerFrameHealthBar", player)
health:SetSize(125, 20); health:SetPoint("LEFT", PlayerPortrait, "RIGHT", 1, 0)
local mana = CreateFrame("StatusBar", "PlayerFrameManaBar", player)
mana:SetSize(125, 8); mana:SetPoint("LEFT", PlayerPortrait, "RIGHT", 1, -16.5)
health.bottom, mana.top = 90, 87.5
local back = player:CreateTexture("DragonflightUIPlayerFrameBackground")
back:SetTexture("stock back")
local border = health:CreateTexture("DragonflightUIPlayerFrameBorder")
border:SetTexture("stock border")
PlayerName = player:CreateFontString("PlayerName")
PlayerName:SetWidth(100)

M.load(addon, "settings_profiles.lua")
M.load(addon, "unit_portraits.lua")
M.load(addon, "unit_bar_sizes.lua")

-- Missing texture files (added while the game was running): the stock art stays.
local setTexture = methods.SetTexture
function methods:SetTexture(path, ...)
    if tostring(path):match("UnitFrame") then return end
    return setTexture(self, path, ...)
end
M.load(addon, "unit_frame_art.lua")
assert(not addon.FrameArt.PlayerFrame:Active() and back:IsShown() and border:IsShown())
methods.SetTexture = setTexture

M.load(addon, "unit_frame_art.lua")
local F = addon.FrameArt.PlayerFrame
M.load(addon, "stock_unit_bar_sizes.lua")
local S = addon.Settings
M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_ENTERING_WORLD")
assert(F:Active() and not back:IsShown() and not border:IsShown())

local function shown(name, parent)
    local list = {}
    for _, item in ipairs(M.frames) do
        local path = item.kind == "Texture" and item:GetTexture()
        if path and path:match("\\" .. name .. "$") and item:IsShown() and item.point then list[#list + 1] = item end
    end
    return list
end
local function ring() local list = shown("UnitFrameRing"); assert(#list == 1, #list); return list[1] end
-- What the engine guarantees: frames of one level are drawn together, one draw layer at
-- a time, sorted by texture file within it. So art that must be on top of other art needs
-- a higher frame level or draw layer.
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local function rank(item) return item.parent:GetFrameLevel() * 10 + LAYER[item.layer] end
local function above(upper, lower, what)
    assert(#upper > 0 and #lower > 0, what .. ": nothing to compare")
    for _, a in ipairs(upper) do
        for _, b in ipairs(lower) do assert(rank(a) > rank(b), what .. " is not guaranteed to be on top") end
    end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end
-- The box's own left end is the only mirrored art.
local function ends(list)
    local result = {}
    for _, item in ipairs(list) do
        if item.coords[1] > item.coords[2] then result[#result + 1] = item end
    end
    return result
end
local function checkRing(scale)
    local r = ring()
    assert(r.point[1] == "TOPLEFT" and r.point[2] == PlayerPortrait and r.point[3] == "CENTER")
    assert(near(r.point[4], -38 * scale) and near(r.point[5], 37.5 * scale), "ring off the portrait")
    assert(near(r:GetWidth(), 76 * scale) and near(r:GetHeight(), 76 * scale), "ring not round")
end
local function farEdge(list)
    local far = 0
    for _, item in ipairs(list) do far = math.max(far, item.point[4] + item:GetWidth()) end
    return far
end
local function checkPieces(list)
    for _, item in ipairs(list) do
        assert(item:GetWidth() > 0 and item:GetHeight() > 0, "inverted piece")
        assert(item.point[1] == "TOPLEFT" and item.point[2] == health)
    end
end

-- Stock size: no left end, since the ring covers it.
checkRing(1)
assert(#ends(shown("UnitFrameLines")) == 0 and #ends(shown("UnitFrameShadow")) == 0)
assert(near(farEdge(shown("UnitFrameLines")), 133), farEdge(shown("UnitFrameLines")))
checkPieces(shown("UnitFrameLines")); checkPieces(shown("UnitFrameShadow"))

assert(S:Set("unit.player.healthWidth", 225))
assert(near(farEdge(shown("UnitFrameLines")), 233) and #ends(shown("UnitFrameLines")) == 0)
assert(PlayerName:GetWidth() == 200 and not back:IsShown() and not border:IsShown())
for _, item in ipairs(M.frames) do assert(not (item.kind == "Texture" and item:GetTexture() == "stock back" and item ~= back)) end

-- Tall bars show left of the ring, so both left corners get bevelled ends joined by a side.
assert(S:Set("unit.player.healthHeight", 40) and S:Set("unit.player.powerHeight", 20))
local lineEnds, shadowEnds = ends(shown("UnitFrameLines")), ends(shown("UnitFrameShadow"))
assert(#lineEnds == 3 and #shadowEnds >= 2, #lineEnds .. " " .. #shadowEnds)
table.sort(lineEnds, function(a, b) return a.point[5] > b.point[5] end)
local bottomLine = -(40 + 2.5 + 20 + 1.5)
assert(near(lineEnds[1].point[5], 1.5) and near(lineEnds[3].point[5] - lineEnds[3]:GetHeight(), bottomLine - 4.5))
for i = 2, 3 do
    assert(near(lineEnds[i - 1].point[5] - lineEnds[i - 1]:GetHeight(), lineEnds[i].point[5]), "gap in the left side")
end
checkPieces(shown("UnitFrameLines")); checkPieces(shown("UnitFrameShadow"))
-- No horizontal border runs past the left end.
for _, item in ipairs(shown("UnitFrameLines")) do
    local y, low = item.point[5], item.point[5] - item:GetHeight()
    for _, line in ipairs({ 0, bottomLine }) do
        if item.coords[1] < item.coords[2] and line < y and line > low then assert(item.point[4] >= 3.5 - 1e-6) end
    end
end

-- A large portrait: the ring grows with it and stays round.
assert(S:Set("unit.player.portraitScale", 150))
checkRing(1.5); checkPieces(shown("UnitFrameLines")); checkPieces(shown("UnitFrameShadow"))

-- Combat glow comes from the matching parts, at the same place as the ring.
M.combat = true
M.tick(.1)
local glow = shown("UnitFrameRingGlow")
assert(#glow == 1 and glow[1].blend == "ADD" and near(glow[1]:GetWidth(), ring():GetWidth()))
assert(#shown("UnitFrameLineGlow") > 0 and glow[1].vertex[1] == 1)
above({ ring() }, shown("UnitFrameLines"), "ring")
above(shown("UnitFrameLineGlow"), shown("UnitFrameLines"), "border glow")
above(glow, { ring() }, "ring glow")
above({ ring() }, shown("UnitFrameLineGlow"), "ring over the border glow")
-- The player's name and icons are on a frame one level above the health bar, with the
-- name in BACKGROUND (text draws after a layer's textures) and icons higher.
assert(rank(ring()) == (health:GetFrameLevel() + 1) * 10 + 1, "ring over the icons")
-- The addon's combat tint must not bring the old art back.
back:SetVertexColor(1, 0, 0, 1); border:SetVertexColor(1, 1, 1, 1)
assert(not back:IsShown() and not border:IsShown())
assert(S:Set("unit.player.combatGlowStyle", "ring"))
M.tick(.1)
assert(#shown("UnitFrameRingGlow") == 0 and #shown("UnitFrameLineGlow") == 0)
assert(S:Set("unit.player.combatGlowStyle", "frame"))
M.combat = false
M.tick(.1)
assert(#shown("UnitFrameRingGlow") == 0 and #shown("UnitFrameLineGlow") == 0)

S:Reset("Unit Frames")
checkRing(1)
assert(#ends(shown("UnitFrameLines")) == 0 and near(farEdge(shown("UnitFrameLines")), 133))
assert(PlayerName:GetWidth() == 100 and not back:IsShown())

-- Every size the sliders allow must lay out without inverted or surplus pieces.
for _, hw in ipairs({ 32, 125, 360 }) do
    for _, hh in ipairs({ 6, 20, 60 }) do
        for _, ph in ipairs({ 3, 8, 40 }) do
            for _, scale in ipairs({ .5, 1, 2 }) do
                F:Apply(hw, hh, hw, ph, scale)
                checkPieces(shown("UnitFrameLines")); checkPieces(shown("UnitFrameShadow"))
                assert(#F:GlowPieces() > 1)
            end
        end
    end
end
print("Redrawn player frame: missing files, ring, ends for tall bars, combat, reset and all sizes passed")
