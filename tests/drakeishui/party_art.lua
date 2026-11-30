-- The redrawn party frames, built by the addon's own party code: a smaller box and round
-- ring, the level and name kept on the name strip, the threat glow, and the old art
-- when the new files cannot be loaded.
local M = ...
local file = io.open(M.directory .. "/modules/DragonflightUI/Modules/partyframes.lua")
if not file then
    print("Redrawn party frames skipped (no modules/DragonflightUI/Modules/partyframes.lua)")
    return
end
file:close()
local addon = M.addon()
addon.config = {}
local methods = getmetatable(UIParent).__index
-- The party code stores its own "name" and "level" fields on the frames.
function methods:GetName() return self.globalName end
function methods:SetFrameLevel(value) self.depth = value end
function methods:GetFrameLevel() return self.depth or 2 end
local realCreate = CreateFrame
function CreateFrame(kind, name, parent)
    local f = realCreate(kind, name, parent)
    f.globalName = name
    return f
end
function methods:SetPoint(...) self.point = { ... } end
function methods:SetDrawLayer(layer) self.layer = layer end
function methods:CreateTexture(name, layer)
    local texture = CreateFrame("Texture", name, self)
    texture.layer = layer or "ARTWORK"
    return texture
end
function methods:ClearAllPoints() self.point = nil end
function methods:GetNumPoints() return self.point and 1 or 0 end
function methods:GetPoint() return unpack(self.point, 1, 5) end
function methods:SetTexCoord(...) self.coords = { ... } end
function methods:SetVertexColor(r, g, b, a) self.vertex = { r, g, b }; if a then self.alpha = a end end
function methods:GetStringWidth() return #tostring(self:GetText()) * 6 end
for _, key in ipairs({ "RegisterForClicks", "SetAttribute", "SetWordWrap", "SetNonSpaceWrap", "SetStatusBarColor",
    "SetPushedTexture", "SetHighlightTexture" }) do
    methods[key] = function() end
end
local function button() return { set_atlas = function() end, SetAlpha = function() end, SetBlendMode = function() end } end
function methods:GetNormalTexture() return button() end
methods.GetPushedTexture, methods.GetHighlightTexture = methods.GetNormalTexture, methods.GetNormalTexture
-- The fourth frame's new art "was added while the game was running".
local setTexture = methods.SetTexture
function methods:SetTexture(...)
    if tostring((...)):match("PartyFrameRing$") and self.parent == _G.CustomPartyFrame4 then
        self.texture = nil
        return
    end
    return setTexture(self, ...)
end
GameFontNormal = { GetTextColor = function() return 1, .82, 0 end }
RAID_CLASS_COLORS, PowerBarColor = {}, { MANA = { r = 0, g = 0, b = 1 } }
local threat = 0
function UnitThreatSituation() return threat end
function UnitHealth() return 50 end
function UnitHealthMax() return 100 end
function UnitPower() return 50 end
function UnitPowerMax() return 100 end
function UnitPowerType() return 0 end
function UnitLevel() return 62 end
function SetPortraitTexture() end
function IsAddOnLoaded() return false end
party_state, unitframes_state = 0, 0
M.units = { party1 = "a", party2 = "b", party3 = "c", party4 = "d" }
local LONG = "Abcdefghijklmnopqrstuvwxyz"
function UnitName() return LONG end

for _, path in ipairs({ "settings_profiles.lua", "unit_portraits.lua", "unit_bar_sizes.lua", "unit_frame_art.lua",
    "modules/DragonflightUI/Modules/partyframes.lua", "modules/DragonflightUI/Modules/partyglow.lua" }) do
    M.load(addon, path)
end
local S = addon.Settings
M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_LOGIN")
M.event("PLAYER_ENTERING_WORLD")

local function near(a, b) return math.abs(a - b) < 1e-6 end
local function shown(frame, kind)
    local list = {}
    for _, item in ipairs(M.frames) do
        local path = item.kind == "Texture" and item:GetTexture()
        -- A plain-colour texture has no path.
        if type(path) == "string" and path:match("\\" .. kind .. "$") and item:IsShown() and item.point
            and (item.parent == frame.overlayFrame or item.parent == frame.bgFrame
                or item.parent.parent == frame.overlayFrame) then
            list[#list + 1] = item
        end
    end
    return list
end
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
local function checkRing(frame, scale)
    local list = shown(frame, "PartyFrameRing")
    assert(#list == 1, #list)
    local r = list[1]
    assert(rank(r) > frame.healthBar:GetFrameLevel() * 10 + 3, "the ring must be above the bars")
    above(list, shown(frame, "PartyFrameLines"), "ring")
    assert(r.point[1] == "TOPLEFT" and r.point[2] == frame.portrait and r.point[3] == "CENTER")
    assert(near(r.point[4], -30.97 * scale) and near(r.point[5], 31.24 * scale), "ring off the portrait")
    assert(near(r:GetWidth(), 60 * scale) and near(r:GetHeight(), 60 * scale), "ring not round")
end
local function checkPieces(frame)
    for kind, holder in pairs({ PartyFrameLines = frame.overlayFrame, PartyFrameShadow = frame.bgFrame }) do
        local list = shown(frame, kind)
        assert(#list > 0, "no " .. kind)
        for _, item in ipairs(list) do
            assert(item.parent == holder, kind .. " on the wrong layer")
            assert(item:GetWidth() > 0 and item:GetHeight() > 0, "inverted piece")
            assert(item.point[1] == "TOPLEFT" and item.point[2] == frame.healthBar)
        end
    end
end
local function farEdge(frame)
    local far = 0
    for _, item in ipairs(shown(frame, "PartyFrameLines")) do far = math.max(far, item.point[4] + item:GetWidth()) end
    return far
end
-- A mirrored far end standing at the portrait side has its texture coordinates reversed.
local function ends(list)
    local result = {}
    for _, item in ipairs(list) do
        if item.coords[1] > item.coords[2] then result[#result + 1] = item end
    end
    return result
end
-- Backing pieces that reach above the top border (one unit above the health bar).
local function strip(frame)
    local nearest, list = 1e9, {}
    for _, item in ipairs(shown(frame, "PartyFrameShadow")) do
        if item.point[5] > 1.1 then
            nearest = math.min(nearest, item.point[4])
            list[#list + 1] = item
        end
    end
    return nearest, ends(list)
end
local function powerAt(frame) return frame.powerBar.point[4], frame.powerBar:GetWidth() end
local function checkName(frame, width)
    local name = frame.name:GetText()
    assert(name:match("%.%.$"), "the long name should be shortened")
    local room = width - 10 - frame.level:GetStringWidth() - 4 - 5
    assert(frame.name:GetWidth() == room and frame.name:GetStringWidth() <= room, frame.name:GetWidth())
    assert(frame.name:GetStringWidth() > room - 6, "the name could be longer")
end
local function checkStock(frame)
    assert(not frame.background:IsShown() and not frame.overlay:IsShown(), "old art left showing")
    checkRing(frame, 1); checkPieces(frame)
    assert(#shown(frame, "PartyFrames") == 0 and #shown(frame, "PartyFramesBackground") == 0)
    assert(#ends(shown(frame, "PartyFrameLines")) == 0 and near(farEdge(frame), 92), farEdge(frame))
    local nearest, mirrored = strip(frame)
    assert(nearest < -15 and #mirrored == 0, "the name strip must run into the ring: " .. nearest)
    local x, width = powerAt(frame)
    assert(x == -2 and width == 87 and frame.healthBar:GetWidth() == 85)
    checkName(frame, 85)
end

local one, two, four = CustomPartyFrame1, CustomPartyFrame2, CustomPartyFrame4
DrakeishUI_RefreshPartyFrames()
checkStock(one); checkStock(two)
assert(one.level.point[1] == "RIGHT" and one.level.point[2] == one and one.level.point[4] == -16)

-- New files missing: the old art stays, and resizing still cuts it into a grid.
assert(four.background:IsShown() and four.overlay:IsShown() and #shown(four, "PartyFrameLines") == 0)

-- Longer bars: the art follows, and the level and name keep to the health bar.
assert(S:Set("unit.party.healthWidth", 150) and S:Set("unit.party.powerWidth", 150))
assert(near(farEdge(one), 157), farEdge(one))
checkPieces(one); checkPieces(two); checkRing(one, 1)
checkName(one, 150)
local function levelOnStrip(frame)
    local p = frame.level.point
    assert(p[1] == "RIGHT" and p[2] == frame.healthBar and p[3] == "TOPRIGHT" and p[4] == -5 and p[5] == 9)
end
levelOnStrip(one)
assert(not four.background:IsShown() and #shown(four, "PartyFrames") > 1, "no old-art grid on the fallback frame")

-- A longer power bar leaves the health bar's art, level and name where they were.
assert(S:Set("unit.party.healthWidth", -1) and S:Set("unit.party.powerWidth", 200))
levelOnStrip(one); checkName(one, 85); checkPieces(one)
assert(farEdge(one) > 200)
S:Reset("Party and Raid")

-- With only the power bar showing below the ring, it keeps its reach under the portrait.
assert(S:Set("unit.party.healthHeight", 18) and S:Set("unit.party.powerHeight", 12))
local x, width = powerAt(one)
assert(x == -2 and width == 87, ("short reach: %s %s"):format(x, width))
checkPieces(one)

-- Once health shows below the ring too, the bars start level and get one closed end:
-- an upright side and a bottom corner, the ring covering the top corner.
assert(S:Set("unit.party.healthHeight", 34) and S:Set("unit.party.powerHeight", 18))
x, width = powerAt(one)
assert(x == 0 and width == 85, ("level ends: %s %s"):format(x, width))
local closed = ends(shown(one, "PartyFrameLines"))
assert(#closed >= 2 and #ends(shown(one, "PartyFrameShadow")) >= 2)
for _, item in ipairs(closed) do assert(near(item.point[4], -3.5), "near end off the health bar: " .. item.point[4]) end
checkPieces(one)
S:Reset("Party and Raid")

-- A small portrait no longer reaches the name strip, which gets an end like the far one.
assert(S:Set("unit.party.portraitScale", 60))
checkRing(one, .6); checkPieces(one)
local nearest, mirrored = strip(one)
assert(#mirrored == 1 and near(nearest, -3.5), "name strip end: " .. nearest)
assert(S:Set("unit.party.portraitScale", 150))
checkRing(one, 1.5); checkPieces(one); levelOnStrip(one)
S:Reset("Party and Raid")
checkStock(one)
assert(one.level.point[2] == one and one.level.point[4] == -16 and one.level.point[5] == 17)
assert(four.background:IsShown() and four.overlay:IsShown())
assert(#shown(four, "PartyFrames") == 1, "grid pieces left on the fallback frame")

-- Threat glow, at stock size and resized, from this frame's own parts.
local function glowing(frame) return #shown(frame, "PartyFrameRingGlow"), #shown(frame, "PartyFrameLineGlow") end
local function stockGlowShown(frame)
    for _, item in ipairs(M.frames) do
        if item.globalName and item.globalName:match("^PartyGlow_") and item.parent == frame.overlayFrame
            and item:IsShown() then return true end
    end
    return false
end
local function threatChange(value, unit)
    threat = value
    M.event("UNIT_THREAT_SITUATION_UPDATE", unit)
end
for _, size in ipairs({ -1, 140 }) do
    assert(S:Set("unit.party.healthWidth", size))
    threatChange(3, "party1")
    local ring, lines = glowing(one)
    assert(ring == 1 and lines > 0 and not stockGlowShown(one), "threat glow at " .. size)
    above(shown(one, "PartyFrameLineGlow"), shown(one, "PartyFrameLines"), "border glow")
    above(shown(one, "PartyFrameRingGlow"), shown(one, "PartyFrameRing"), "ring glow")
    above(shown(one, "PartyFrameRing"), shown(one, "PartyFrameLineGlow"), "ring over the border glow")
    for _, item in ipairs(shown(one, "PartyFrameRingGlow")) do
        assert(item.blend == "ADD" and item.alpha == .5 and item.vertex[1] == 1 and item.vertex[2] == 0)
    end
    assert(glowing(two) == 0)
    threatChange(0, "party1")
    ring, lines = glowing(one)
    assert(ring == 0 and lines == 0 and not stockGlowShown(one))
end
S:Reset("Party and Raid")

-- In combat the secure button must not be resized, and the art must still match it.
M.combat = true
S:Set("unit.party.healthWidth", 140)
DrakeishUI_RefreshPartyFrames()
assert(one.healthBar:GetWidth() == 85 and near(farEdge(one), 92))
M.combat = false
S:Reset("Party and Raid")

-- Every size the sliders allow: no inverted or surplus pieces, and the power bar never
-- gives up more reach than it has.
local art = addon.FrameArt.CustomPartyFrame1
for _, hw in ipairs({ 32, 85, 360 }) do
    for _, hh in ipairs({ 6, 11, 20, 60 }) do
        for _, pw in ipairs({ 24, 87, 360 }) do
            for _, ph in ipairs({ 3, 7, 40 }) do
                for _, scale in ipairs({ .5, 1, 1.5, 2 }) do
                    local inset = art:PowerInset(hw, hh, pw, ph, scale)
                    assert(inset >= 0 and inset <= 2, inset)
                    art:Apply(hw, hh, pw, ph, scale)
                    checkPieces(one)
                    assert(#art:GlowPieces() > 1)
                end
            end
        end
    end
end
print("Redrawn party frames: ring, layers, name strip, level and name, threat glow, combat, old art fallback and all sizes passed")

-- Your target is marked in yellow, with textures of its own beside the red threat glow.
function UnitIsUnit(a, b) return UnitGUID(a) ~= nil and UnitGUID(a) == UnitGUID(b) end
function methods:SetGradientAlpha(...) self.gradient = { ... } end
S:Reset("Party and Raid")
threatChange(0, "party1")
local function tick()
    for _, item in ipairs(M.frames) do
        if item.scripts and item.scripts.OnUpdate then item.scripts.OnUpdate(item, .2) end
    end
end
local function target(guid)
    M.units.target = guid
    M.event("PLAYER_TARGET_CHANGED")
end
local function coloured(frame, kind, green)
    local list = {}
    for _, item in ipairs(shown(frame, kind)) do
        if item.vertex and item.vertex[1] == 1 and (green and item.vertex[2] > .5 or not green and item.vertex[2] == 0) then
            list[#list + 1] = item
        end
    end
    return list
end
local function yellow(frame) return #coloured(frame, "PartyFrameRingGlow", true), #coloured(frame, "PartyFrameLineGlow", true) end
local function unmarked(frame) local ring, lines = yellow(frame); return ring == 0 and lines == 0 end
target(nil)
assert(unmarked(one) and unmarked(two))
target("a")
local ring, lines = yellow(one)
assert(ring == 2 and lines > 0 and unmarked(two), "target glow on the first frame")
local strengths = {}
for _, item in ipairs(coloured(one, "PartyFrameRingGlow", true)) do
    assert(item.blend == "ADD")
    strengths[#strengths + 1] = item.alpha
end
table.sort(strengths)
assert(strengths[1] == .7 and strengths[2] == 1, "two passes, the second fainter")
local fullLines = lines
above(coloured(one, "PartyFrameLineGlow", true), shown(one, "PartyFrameLines"), "target border glow")
above(coloured(one, "PartyFrameRingGlow", true), shown(one, "PartyFrameRing"), "target ring glow")
-- Threat at the same time: both stay, and ending one leaves the other.
threatChange(3, "party1"); tick()
assert(yellow(one) == 1 and #coloured(one, "PartyFrameRingGlow", false) == 1, "red and yellow together")
assert(select(2, yellow(one)) == fullLines / 2, "the second pass must go beside the red")
for _, item in ipairs(coloured(one, "PartyFrameRingGlow", true)) do assert(item.alpha == 1) end
threatChange(0, "party1"); tick()
assert(yellow(one) == 2 and #coloured(one, "PartyFrameRingGlow", false) == 0)
assert(select(2, yellow(one)) == fullLines)
threatChange(3, "party1"); target("b")
assert(unmarked(one) and yellow(two) == 2 and #coloured(one, "PartyFrameRingGlow", false) == 1, "threat lost with the target")
threatChange(0, "party1")
-- A size change while targeted: the glow follows the new shape.
target("a")
assert(S:Set("unit.party.healthWidth", 150)); tick()
local far = 0
for _, item in ipairs(coloured(one, "PartyFrameLineGlow", true)) do far = math.max(far, item.point[4] + item:GetWidth()) end
assert(far > 150 and yellow(one) == 2, "glow kept the old size: " .. far)
S:Reset("Party and Raid"); tick()
far = 0
for _, item in ipairs(coloured(one, "PartyFrameLineGlow", true)) do far = math.max(far, item.point[4] + item:GetWidth()) end
assert(far > 85 and far < 110, "glow kept the longer size: " .. far)
-- Off and on again, and a hidden frame.
assert(S:Set("unit.targetHighlight", false)); assert(unmarked(one))
tick(); assert(unmarked(one))
assert(S:Set("unit.targetHighlight", true)); assert(yellow(one) == 2)
one:Hide(); tick(); assert(unmarked(one) or not one:IsShown()); one:Show(); tick(); assert(yellow(one) == 2)
-- Old art (new files missing): one stand-in glow.
target("d")
local glow = assert(four.drakeishTargetGlow, "no glow on the old art")
assert(glow:IsShown() and glow.vertex[2] > .5 and glow.parent == four.overlayFrame and unmarked(one))
target(nil)
assert(not glow:IsShown())

-- Compact raid cells: a yellow edge above the cell's own border, following the unit in the cell.
local cell = CreateFrame("Button", "DrakeishUI_RaidUnit1", UIParent)
local holder = CreateFrame("Frame", nil, cell)
holder:SetFrameLevel(6)
cell.border = holder:CreateTexture(nil, "OVERLAY")
cell.unit = "raid1"
M.units.raid1 = "r"
tick(); assert(not cell.drakeishMark, "a cell that is not your target got a glow")
target("r")
local mark = assert(cell.drakeishMark)
assert(mark:IsShown() and mark:GetFrameLevel() == 7 and mark.parent == cell)
local solid, soft = 0, 0
for _, item in ipairs(M.frames) do
    if item.kind == "Texture" and item.parent == mark then
        if item.gradient then soft = soft + 1 else solid = solid + 1 end
    end
end
assert(solid == 4 and soft == 4, solid .. " " .. soft)
target("a")
assert(not mark:IsShown() and yellow(one) == 2)
cell.unit = nil; target("r"); assert(not mark:IsShown(), "an emptied cell stayed lit")
target(nil)
print("Target highlight: party and raid frames, beside the threat glow, resizing, option and old art passed")
