-- The combat glow: whole frame at stock and resized sizes, the ring option, and the pet glow.
local M = ...
local addon = M.addon()
local methods = getmetatable(UIParent).__index
function methods:GetNumPoints() return self.point and 1 or 0 end
function methods:GetPoint() return unpack(self.point, 1, 5) end
function methods:ClearAllPoints() self.point = nil end
function methods:SetAllPoints(other) self.anchor = other end
function methods:GetHitRectInsets() return 0, 0, 0, 0 end
function methods:SetHitRectInsets() end
function methods:GetBottom() return self.bottom end
function methods:GetTop() return self.top end
function methods:GetDrawLayer() return "OVERLAY" end
function methods:SetTexCoord(...) self.coords = { ... } end
function methods:GetTexCoord()
    local c = self.coords or { 0, 1, 0, 1 }
    return c[1], c[3], c[1], c[4], c[2], c[3], c[2], c[4]
end
function methods:SetVertexColor(...) self.vertex = { ... } end
function methods:GetVertexColor() return unpack(self.vertex or { 1, 1, 1, 1 }) end
function methods:GetCenter() return (self.left + self.right) / 2, (self.top + self.bottom) / 2 end
local function rect(region, left, top, width, height)
    region.left, region.right, region.top, region.bottom = left, left + width, top, top - height
    region.width, region.height = width, height
    return region
end

-- The stock player frame, laid out in screen coordinates. The health corner is at 100, 500.
local player = rect(CreateFrame("Button", "PlayerFrame", UIParent), 20, 530, 232, 100)
PlayerPortrait = rect(player:CreateTexture("PlayerPortrait"), 43, 512, 56, 56)
local health = rect(CreateFrame("StatusBar", "PlayerFrameHealthBar", player), 100, 500, 125, 20)
health:SetPoint("LEFT", PlayerPortrait, "RIGHT", 1, 0)
local mana = rect(CreateFrame("StatusBar", "PlayerFrameManaBar", player), 100, 477.5, 125, 8)
mana:SetPoint("LEFT", PlayerPortrait, "RIGHT", 1, -16.5)
local background = rect(player:CreateTexture("DragonflightUIPlayerFrameBackground"), 33, 525.5, 198, 71)
background:SetTexture("frame art")
local border = rect(health:CreateTexture("DragonflightUIPlayerFrameBorder"), 33, 525.5, 256, 128)
border:SetTexture("border art")
-- The glow proxy is placed from the border; give new textures on the player frame that rectangle.
local create = methods.CreateTexture
function methods:CreateTexture(name, layer)
    local texture = create(self, name, layer)
    if self == player and not name then rect(texture, 34, 526.5, 192, 71) end
    return texture
end

PlayerName = player:CreateFontString("PlayerName")
PlayerName:SetWidth(100)

M.load(addon, "settings_profiles.lua")
M.load(addon, "unit_portraits.lua")
M.load(addon, "unit_bar_sizes.lua")
M.load(addon, "stock_unit_bar_sizes.lua")
local S = addon.Settings
M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_ENTERING_WORLD")

local function glowTextures()
    local list = {}
    for _, item in ipairs(M.frames) do
        local path = item.kind == "Texture" and item:GetTexture()
        if path and item.blend == "ADD" and item:IsShown() then list[#list + 1] = item end
    end
    return list
end
local function isRing(texture) return texture:GetTexture():match("PortraitGlow$") ~= nil end

M.combat = false
M.tick(.1)
assert(#glowTextures() == 0)
M.combat = true
M.tick(.1)
local shown = glowTextures()
assert(#shown == 1 and not isRing(shown[1]) and shown[1].width == 192, "stock size shows the whole-frame art")

-- Resizing happens out of combat; the glow is then built from a ring piece and grid cells.
M.combat = false
M.tick(.1)
assert(S:Set("unit.player.healthWidth", 225) and S:Set("unit.player.powerWidth", 225))
-- The name grows with the bar, and the frame art is rebuilt rather than boxed.
assert(PlayerName:GetWidth() == 200, PlayerName:GetWidth())
local function pieces(path)
    local list = {}
    for _, item in ipairs(M.frames) do
        if item.kind == "Texture" and item ~= background and item ~= border and item.blend ~= "ADD"
            and item:GetTexture() == path and item:IsShown() then list[#list + 1] = item end
    end
    return list
end
assert(#pieces("frame art") == 11 and #pieces("border art") == 11, #pieces("frame art"))
assert(background:GetAlpha() == 0 and border:GetAlpha() == 0)
-- Frame art pieces take on the combat tint the addon puts on the original.
background:SetVertexColor(1, 0, 0, 1)
for _, piece in ipairs(pieces("frame art")) do assert(piece.vertex[1] == 1 and piece.vertex[2] == 0) end
background:SetVertexColor(1, 1, 1, 1)
-- Moving the frame afterwards must not move any cut.
local before = {}
for i, piece in ipairs(pieces("frame art")) do before[i] = piece.width end
-- Everything anchored to the frame moves with it, the glow's own region included.
for _, region in ipairs(M.frames) do
    if region.left then region.left, region.right = region.left + 300, region.right + 300 end
end
assert(S:Set("unit.player.healthWidth", 226) and S:Set("unit.player.healthWidth", 225))
assert(#before == 11 and #pieces("frame art") == 11, "pieces lost when the frame moved")
for i, piece in ipairs(pieces("frame art")) do
    assert(math.abs(piece.width - before[i]) < 1e-6, "cut moved with the frame")
end
M.combat = true
M.tick(.1)
shown = glowTextures()
assert(#shown == 11, #shown)
local far = 0
for _, texture in ipairs(shown) do
    assert(not isRing(texture) and texture.vertex[1] == 1 and texture.vertex[2] < .2)
    if texture.point[2] == health then far = math.max(far, texture.point[4] + texture.width) end
end
-- The stock glow ends 126 past the health corner; 100 longer bars move that to 226.
assert(math.abs(far - 226) < 1e-6, far)

-- The ring option.
assert(S:Set("unit.player.combatGlowStyle", "ring"))
M.tick(.1)
shown = glowTextures()
assert(#shown == 1 and isRing(shown[1]))
assert(S:Set("unit.player.combatGlowStyle", "frame"))
M.tick(.1)
assert(#glowTextures() == 11)
assert(S:Set("unit.player.combatGlow", false))
M.tick(.1)
assert(#glowTextures() == 0)
assert(S:Set("unit.player.combatGlow", true))

-- Back to stock size: the single piece again, with no stretched leftovers.
M.combat = false
S:Reset("Unit Frames")
assert(PlayerName:GetWidth() == 100 and background:GetAlpha() == 1 and border:GetAlpha() == 1)
assert(#pieces("frame art") == 0 and #pieces("border art") == 0)
M.combat = true
M.tick(.1)
shown = glowTextures()
assert(#shown == 1 and shown[1].width == 192, #shown)
M.combat = false
M.tick(.1)
assert(#glowTextures() == 0)
print("Combat glow and frame art: stock, resized, tint, moved frame, names, ring option, off and reset passed")
