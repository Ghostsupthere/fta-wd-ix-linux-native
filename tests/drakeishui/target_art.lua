-- The redrawn target and focus frames: portrait on the right, a round ring, the power bar
-- reaching under it only as far as the size needs, and the elite dragon on top.
local M = ...
local addon = M.addon()
local methods = getmetatable(UIParent).__index
function methods:GetNumPoints() return self.point and 1 or 0 end
function methods:GetPoint() return unpack(self.point, 1, 5) end
function methods:ClearAllPoints() self.point = nil end
function methods:GetHitRectInsets() return 0, 0, 0, 0 end
function methods:SetHitRectInsets() end
function methods:GetBottom() return self.bottom end
function methods:GetTop() return self.top end
function methods:GetDrawLayer() return "OVERLAY" end
function methods:GetCenter() return 0, 0 end
function methods:SetTexCoord(...) self.coords = { ... } end
function methods:GetTexCoord() return 0, 0, 0, 1, 1, 0, 1, 1 end
function methods:SetVertexColor(r, g, b, a) self.vertex = { r, g, b }; if a then self.alpha = a end end
function methods:SetParent(parent) self.parent = parent end
function methods:SetDrawLayer(layer) self.layer = layer end
function methods:CreateTexture(name, layer)
    local texture = CreateFrame("Texture", name, self)
    texture.layer = layer or "ARTWORK"
    return texture
end

-- The stock layout, in the frame's own coordinates with y from its bottom.
local function build(name)
    local unit = CreateFrame("Button", name, UIParent)
    unit.left, unit.bottom = 0, 0
    local portrait = unit:CreateTexture(name .. "Portrait")
    portrait:SetSize(56, 56)
    portrait:SetPoint("TOPRIGHT", unit, "TOPRIGHT", -47, -15)
    portrait.left, portrait.right, portrait.top, portrait.bottom = 129, 185, 85, 29
    function portrait:GetCenter() return 157, 57 end
    local health = CreateFrame("StatusBar", name .. "HealthBar", unit)
    health:SetSize(125, 20); health:SetPoint("RIGHT", portrait, "LEFT", -1, 0)
    health.left, health.right, health.bottom = 3, 128, 47
    local power = CreateFrame("StatusBar", name .. "ManaBar", unit)
    power:SetSize(132, 9); power:SetPoint("RIGHT", portrait, "LEFT", 6.5, -16.5)
    power.left, power.right, power.top = 3.5, 135.5, 45
    -- The game gives the bars the frame's level; one raised here must be put back.
    unit.level, health.level, power.level = 2, 3, 2
    local healthFill, powerFill = health:CreateTexture(), power:CreateTexture()
    healthFill:SetTexture("x\\UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health")
    powerFill:SetTexture("x\\UI-HUD-UnitFrame-Target-PortraitOn-Bar-Energy")
    function health:GetStatusBarTexture() return healthFill end
    function power:GetStatusBarTexture() return powerFill end
    local back = unit:CreateTexture("DragonflightUI" .. name .. "Background")
    back:SetTexture("stock back")
    local border = unit:CreateTexture("DragonflightUI" .. name .. "Border")
    border:SetTexture("stock border")
    local texts = CreateFrame("Frame", name .. "TextureFrame", unit)
    texts.level = 3
    local dragon = unit:CreateTexture("DragonflightUI" .. name .. "PortraitExtra")
    dragon:SetSize(80, 79); dragon:SetPoint("CENTER", portrait, "CENTER", 4, 1)
    dragon.UpdateStyle = function()
        local boss = M.boss
        dragon:SetSize(boss and 99 or 80, boss and 81 or 79)
        dragon:SetPoint("CENTER", portrait, "CENTER", boss and 13 or 4, 1)
    end
    local flash = unit:CreateTexture("DragonflightUI" .. name .. "Flash")
    flash:Hide()
    _G[name .. "TextureFrameName"] = texts:CreateFontString()
    _G[name .. "TextureFrameName"]:SetWidth(100)
    return { unit = unit, portrait = portrait, health = health, power = power, back = back, border = border,
        texts = texts, dragon = dragon, flash = flash, healthFill = healthFill, powerFill = powerFill }
end
local frames = { TargetFrame = build("TargetFrame"), FocusFrame = build("FocusFrame") }

M.load(addon, "settings_profiles.lua")
M.load(addon, "unit_portraits.lua")
M.load(addon, "unit_bar_sizes.lua")
M.load(addon, "unit_frame_art.lua")
M.load(addon, "stock_unit_bar_sizes.lua")
local S = addon.Settings
M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_ENTERING_WORLD")

local function near(a, b) return math.abs(a - b) < 1e-6 end
-- The shown art of one kind belonging to a frame.
local function shown(art, kind)
    local list = {}
    for _, item in ipairs(M.frames) do
        local path = item.kind == "Texture" and item:GetTexture()
        if path and path:match("\\" .. kind .. "$") and item:IsShown() and item.point
            and (item.parent == art.health or item.parent == art.unit or item.parent.parent == art.health) then
            list[#list + 1] = item
        end
    end
    return list
end
-- With the portrait on the right, mirrored art has its left coordinate above its right;
-- the near end is cut from the far end and mirrored back.
local function ends(list)
    local result = {}
    for _, item in ipairs(list) do
        if item.coords[1] < item.coords[2] then result[#result + 1] = item end
    end
    return result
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
local function checkRing(art, scale)
    local list = shown(art, "TargetFrameRing")
    assert(#list == 1, #list)
    local r = list[1]
    assert(r.point[1] == "TOPLEFT" and r.point[2] == art.portrait and r.point[3] == "CENTER")
    assert(near(r.point[4], -38.85 * scale) and near(r.point[5], 38.65 * scale), "ring off the portrait")
    assert(near(r:GetWidth(), 76 * scale) and near(r:GetHeight(), 76 * scale), "ring not round")
end
local function checkPieces(art)
    for _, kind in ipairs({ "UnitFrameLines", "UnitFrameShadow" }) do
        for _, item in ipairs(shown(art, kind)) do
            assert(item:GetWidth() > 0 and item:GetHeight() > 0, "inverted piece")
            assert(item.point[1] == "TOPRIGHT" and item.point[2] == art.health)
        end
    end
end
-- The furthest the borders reach from the health bar's right edge.
local function farEdge(art)
    local far = 0
    for _, item in ipairs(shown(art, "UnitFrameLines")) do
        far = math.max(far, -item.point[4] + item:GetWidth())
    end
    return far
end
-- Where the power bar is anchored: its right edge from the health bar's, and its width.
local function powerAt(art) return art.power.point[4], art.power:GetWidth() end

for name, art in pairs(frames) do
    assert(addon.FrameArt[name]:Active())
    assert(not art.back:IsShown() and not art.border:IsShown(), name .. " stock art left showing")
    checkRing(art, 1); checkPieces(art)
    assert(#shown(art, "UnitFrameRing") == 0, "the player ring on " .. name)
    assert(#ends(shown(art, "UnitFrameLines")) == 0 and near(farEdge(art), 133), farEdge(art))
    -- The dragon moved above the ring, under the names, at its stock size.
    assert(art.dragon.parent == art.texts and art.dragon.layer == "BACKGROUND")
    assert(art.texts:GetFrameLevel() > shown(art, "TargetFrameRing")[1].parent:GetFrameLevel(), "names under the ring")
    above({ art.dragon }, shown(art, "TargetFrameRing"), name .. " dragon")
    above(shown(art, "TargetFrameRing"), shown(art, "UnitFrameLines"), name .. " ring")
    assert(art.dragon:GetWidth() == 80 and art.dragon.point[4] == 4)
    -- Fills with square ends, one layer below the portrait so that it trims them.
    for _, bar in ipairs({ { art.health, art.healthFill, "Health" }, { art.power, art.powerFill, "Energy" } }) do
        assert(bar[1].level == art.unit.level and bar[2].layer == "BORDER", name .. " bar not under the portrait")
        assert(bar[2]:GetTexture() == "x\\UI-HUD-UnitFrame-Player-PortraitOn-Bar-" .. bar[3], bar[2]:GetTexture())
    end
    -- The game and the addon set the shaped images again on every change.
    art.healthFill:SetTexture("x\\UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status")
    assert(art.healthFill:GetTexture() == "x\\UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status")
    -- Nothing about the stock bars changes until a size does.
    assert(art.power:GetWidth() == 132 and art.power.point[4] == 6.5)
end

local art = frames.TargetFrame
-- Backing pieces above the health bar: where the strip behind the name stands. Returns
-- the nearest d they reach and the pieces that are the mirrored far end.
local function strip(frame)
    local nearest, mirrored = 1e9, {}
    for _, item in ipairs(shown(frame, "UnitFrameShadow")) do
        if item.point[5] > .1 then
            local d = item.point[4] and -item.point[4]
            nearest = math.min(nearest, d)
            if item.coords[1] < item.coords[2] then mirrored[#mirrored + 1] = item end
        end
    end
    return nearest, mirrored
end
local nearest, mirrored = strip(art)
assert(nearest < -20 and #mirrored == 0, "the name strip must run into the ring: " .. nearest)
assert(S:Set("unit.target.healthWidth", 225) and S:Set("unit.target.powerWidth", 225))
local x, width = powerAt(art)
assert(art.health:GetWidth() == 225 and width == 232 and x == 7.5, "power must keep its reach at stock height")
assert(near(farEdge(art), 233) and #ends(shown(art, "UnitFrameLines")) == 0)
assert(frames.FocusFrame.health:GetWidth() == 125, "focus follows its own settings")
checkPieces(art)

-- Tall bars show past the ring: both bars start level and get one closed end.
assert(S:Set("unit.target.healthHeight", 44) and S:Set("unit.target.powerHeight", 22))
x, width = powerAt(art)
-- The stock art ends the power bar half a unit short of the health bar; that stays.
assert(x == 0 and width == 224.5, ("level ends: %s %s"):format(x, width))
assert(#ends(shown(art, "UnitFrameLines")) >= 3 and #ends(shown(art, "UnitFrameShadow")) >= 2)
-- The ring no longer reaches the name strip, so the strip gets an end like the far one.
nearest, mirrored = strip(art)
assert(#mirrored == 1 and near(nearest, -3.5), "name strip end: " .. nearest)
assert(near(mirrored[1].point[5], 25.5) and near(mirrored[1]:GetHeight(), 25.5))
checkPieces(art)
S:Reset("Unit Frames")

-- A larger portrait: the ring and dragon grow, and the power bar reaches less far so that
-- it does not show over the portrait.
assert(S:Set("unit.target.portraitScale", 150))
checkRing(art, 1.5); checkPieces(art)
x, width = powerAt(art)
-- The portrait covers the end of the bar, so it keeps its full reach.
assert(x == 7.5 and width == 132, "power reach " .. x)
assert(near(art.dragon:GetWidth(), 120) and near(art.dragon.point[4], 6) and near(art.dragon.point[5], 1.5))
-- The game restyles the dragon on every new target; it must come out scaled once.
M.boss = true
art.dragon.UpdateStyle()
assert(near(art.dragon:GetWidth(), 148.5) and near(art.dragon.point[4], 19.5))
art.dragon.UpdateStyle()
assert(near(art.dragon:GetWidth(), 148.5), "dragon scaled twice")
M.boss = false
art.dragon.UpdateStyle()
assert(near(art.dragon:GetWidth(), 120))

-- Threat glow: shown while the game's flash is, from this frame's own parts.
art.flash:Show()
M.tick(.1)
local glow = shown(art, "TargetFrameRingGlow")
assert(#glow == 1 and glow[1].blend == "ADD" and near(glow[1]:GetWidth(), 114))
assert(#shown(art, "UnitFrameLineGlow") > 0)
above(shown(art, "UnitFrameLineGlow"), shown(art, "UnitFrameLines"), "border glow")
above(glow, shown(art, "TargetFrameRing"), "ring glow")
above(shown(art, "TargetFrameRing"), shown(art, "UnitFrameLineGlow"), "ring over the border glow")
assert(#shown(frames.FocusFrame, "TargetFrameRingGlow") == 0)
art.flash:Hide()
M.tick(.1)
assert(#shown(art, "TargetFrameRingGlow") == 0 and #shown(art, "UnitFrameLineGlow") == 0)

S:Reset("Unit Frames")
checkRing(art, 1)
x, width = powerAt(art)
assert(width == 132 and art.power.point[1] == "RIGHT" and art.power.point[4] == 6.5, "stock power not restored")
assert(near(art.dragon:GetWidth(), 80) and art.dragon.point[4] == 4)
assert(#ends(shown(art, "UnitFrameLines")) == 0 and near(farEdge(art), 133))

-- Auras start just under the bars at their far end, with the cast bar under the last row.
local B = addon.UnitBarSizes
local function place(region, left, right, bottom)
    region.left, region.right, region.bottom = left, right, bottom
end
place(art.health, 3, 128, 47)
place(art.power, 3.5, 135.5, 36)
art.portrait.bottom = 29
local function aura(kind, i, anchor, bottom)
    local button = CreateFrame("Button", "TargetFrame" .. kind .. i, art.unit)
    button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 5, 32)
    button.bottom = bottom
    return button
end
local buff = aura("Buff", 1, art.unit, 14)
local second = aura("Buff", 2, buff, 14)
local debuff = aura("Debuff", 1, buff, -6)
local castbar = CreateFrame("StatusBar", "TargetFrameSpellBar", art.unit)
B:PlaceTargetAuras(art.unit)
assert(buff.point[2] == art.health and buff.point[3] == "BOTTOMLEFT" and buff.point[4] == 0)
assert(buff.point[5] == 36 - 5 - 47, "aura height " .. buff.point[5])
assert(second.point[2] == buff and debuff.point[2] == buff, "later auras keep their chain")
assert(castbar.point[2] == art.health and castbar.point[4] == 2 and castbar.point[5] == -6 - 6 - 47)
-- Running it again, as after a resize, moves what it moved before.
place(art.power, -40, 135.5, 20)
B:PlaceTargetAuras(art.unit)
assert(buff.point[4] == -43 and buff.point[5] == 20 - 5 - 47)
-- With no auras the cast bar sits right under the bars.
buff:Hide(); second:Hide(); debuff:Hide()
B:PlaceTargetCastbar(art.unit)
assert(castbar.point[5] == 20 - 5 - 47)
-- Short bars: a row of auras would run under the portrait, so start below it.
place(art.health, 48, 128, 47); place(art.power, 48, 135.5, 36)
B:PlaceTargetCastbar(art.unit)
assert(castbar.point[5] == 29 - 5 - 47)
B:PlaceTargetAuras(CreateFrame("Button", "Boss1TargetFrame", UIParent))

-- Every size the sliders allow: no inverted or surplus pieces, and the power bar never
-- gives up more reach than it has.
local F = addon.FrameArt.TargetFrame
for _, hw in ipairs({ 32, 125, 360 }) do
    for _, hh in ipairs({ 6, 20, 30, 60 }) do
        for _, pw in ipairs({ 24, 132, 360 }) do
            for _, ph in ipairs({ 3, 9, 40 }) do
                for _, scale in ipairs({ .5, 1, 1.5, 2 }) do
                    local inset = F:PowerInset(hw, hh, pw, ph, scale)
                    assert(inset >= 0 and inset <= 7.5, inset)
                    F:Apply(hw, hh, pw, ph, scale)
                    checkPieces(art)
                    assert(#F:GlowPieces() > 1)
                end
            end
        end
    end
end
assert(F:PowerInset(125, 20, 132, 9, 1) == 0)
print("Redrawn target and focus: ring, bar layering, name strip, dragon, threat glow, auras, reset and all sizes passed")
