-- The redrawn target of target, focus target and pet frames: one shared box and ring, bars
-- under the portrait, debuffs and the pet's mood following the bars, the pet's combat glow,
-- and the focus target's bar images and text.
local M = ...
local addon = M.addon()
local methods = getmetatable(UIParent).__index
function methods:GetNumPoints() return self.point and 1 or 0 end
function methods:GetPoint() if self.point then return unpack(self.point, 1, 5) end end
function methods:SetPoint(...) self.point = { ... } end
function methods:ClearAllPoints() self.point = nil end
function methods:GetHitRectInsets() return 0, 0, 0, 0 end
function methods:SetHitRectInsets() end
function methods:GetBottom() return self.bottom end
function methods:GetTop() return self.top end
function methods:GetDrawLayer() return self.layer end
function methods:SetDrawLayer(layer) self.layer = layer end
function methods:GetCenter() return 0, 0 end
function methods:SetTexCoord(...) self.coords = { ... } end
function methods:GetTexCoord() return 0, 0, 0, 1, 1, 0, 1, 1 end
function methods:SetVertexColor(r, g, b, a) self.vertex = { r, g, b }; if a then self.alpha = a end end
function methods:SetParent(parent) self.parent = parent end
function methods:SetStatusBarColor(r, g, b) self.barColor = { r, g, b } end
function methods:SetJustifyH(value) self.justify = value end
function methods:GetJustifyH() return self.justify end
function methods:CreateTexture(name, layer)
    local texture = CreateFrame("Texture", name, self)
    texture.layer = layer or "ARTWORK"
    return texture
end
function methods:CreateFontString(name) return CreateFrame("FontString", name, self) end

local powerToken = "MANA"
function UnitPowerType() return 0, powerToken end
local numbers = { targettarget = 900, focustarget = 700, pet = 500 }
M.units = { targettarget = "a", focustarget = "b", pet = "c", focus = "d", target = "e" }
function UnitHealth(unit) return numbers[unit] or 100 end
function UnitHealthMax() return 1000 end
function UnitPower(unit) return numbers[unit] or 100 end
function UnitPowerMax() return 1000 end
function UnitIsDeadOrGhost() return false end
function UnitIsConnected() return true end
function PetFrame_Update() end

local PLAIN = "Interface\\TargetingFrame\\UI-StatusBar"
local function statusBar(name, parent, width, height, image)
    local bar = CreateFrame("StatusBar", name, parent)
    bar:SetSize(width, height)
    bar:SetMinMaxValues(0, 1000)
    local fill = bar:CreateTexture()
    fill:SetTexture(image)
    function bar:GetStatusBarTexture() return fill end
    bar.fill = fill
    return bar
end

-- The stock frames as the addon's own layout leaves them.
local function build(name, art, healthImage, powerImage, powerName, drop)
    local unit = CreateFrame("Button", name, UIParent)
    unit.level, unit.left, unit.bottom = 3, 0, 0
    local portraitName = name == "PetFrame" and "PetPortrait" or name .. "Portrait"
    local size = name == "PetFrame" and 37 or 35
    local portrait = unit:CreateTexture(portraitName, name == "PetFrame" and "BACKGROUND" or "BORDER")
    portrait:SetSize(size, size)
    portrait:SetPoint("TOPLEFT", unit, "TOPLEFT", 5, -5)
    portrait.left, portrait.right, portrait.top, portrait.bottom = 5, 5 + size, 40, 40 - size
    local texts = CreateFrame("Frame", name .. "TextureFrame", unit)
    texts.level = 4
    _G[name .. "TextureFrameName"] = texts:CreateFontString()
    local health = statusBar(name .. "HealthBar", unit, 70.5, 10, healthImage)
    health:SetPoint("LEFT", portrait, "RIGHT", name == "PetFrame" and .5 or 2, drop or 0)
    health.left, health.right, health.top, health.bottom = 42, 112.5, 28, 18
    local power = statusBar(powerName or name .. "ManaBar", unit, 74, 7.5, powerImage)
    power:SetPoint("LEFT", portrait, "RIGHT", name == "PetFrame" and -3 or -1.5, -9)
    power.left, power.right, power.top, power.bottom = 38.5, 112.5, 17.75, 10.25
    health.level, power.level = 10, 10
    if powerName then statusBar(name .. "ManaBar", unit, 74, 7.5, PLAIN):Hide() end
    unit:CreateTexture(art .. "Background"):SetTexture("stock back")
    health:CreateTexture(art .. "Border"):SetTexture("stock border")
    if name ~= "PetFrame" then
        unit:CreateTexture(name .. "Background"):SetTexture("black patch")
        for i = 1, 4 do CreateFrame("Frame", name .. "Debuff" .. i, unit) end
    else
        CreateFrame("Button", "PetFrameDebuff1", unit)
        CreateFrame("Frame", "PetFrameHappiness", unit)
        _G.PetName = texts:CreateFontString("PetName")
    end
    return { unit = unit, portrait = portrait, health = health, power = power, texts = texts }
end
local DF = "x\\UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-"
local frames = {
    TargetFrameToT = build("TargetFrameToT", "DragonflightUITargetFrameToT", DF .. "Health", DF .. "Mana",
        "DragonflightUIToTManaBar"),
    FocusFrameToT = build("FocusFrameToT", "DragonflightUIFocusFrameToT", PLAIN, PLAIN, nil, 1),
    PetFrame = build("PetFrame", "DragonflightUIPetFrame", DF .. "Health", DF .. "Mana"),
}

M.load(addon, "settings_profiles.lua")
M.load(addon, "appearance.lua")
M.load(addon, "unit_values.lua")
M.load(addon, "unit_portraits.lua")
M.load(addon, "unit_bar_sizes.lua")
M.load(addon, "unit_frame_art.lua")
M.load(addon, "stock_unit_bar_sizes.lua")
local S = addon.Settings
M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_ENTERING_WORLD")

local function near(a, b) return math.abs(a - b) < 1e-6 end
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
-- Only a frame level or a draw layer decides what the engine draws on top.
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local function rank(item) return item.parent:GetFrameLevel() * 10 + LAYER[item.layer] end
local function above(upper, lower, what)
    assert(#upper > 0 and #lower > 0, what .. ": nothing to compare")
    for _, a in ipairs(upper) do
        for _, b in ipairs(lower) do assert(rank(a) > rank(b), what .. " is not guaranteed to be on top") end
    end
end
local function ringAt(art, x, y, size)
    local list = shown(art, "SmallFrameRing")
    assert(#list == 1, "one ring, got " .. #list)
    local r = list[1]
    assert(r.point[1] == "TOPLEFT" and r.point[2] == art.portrait and r.point[3] == "CENTER")
    assert(near(r.point[4], x) and near(r.point[5], y), ("ring at %s %s"):format(r.point[4], r.point[5]))
    assert(near(r:GetWidth(), size) and near(r:GetHeight(), size), "ring not round")
end
-- The furthest the borders reach from the health bar's portrait-side edge.
local function farEdge(art)
    local far = 0
    for _, item in ipairs(shown(art, "SmallFrameLines")) do far = math.max(far, item.point[4] + item:GetWidth()) end
    return far
end
local SQUARE = "Player%-PortraitOn%-Bar%-"

for name, art in pairs(frames) do
    assert(addon.FrameArt[name]:Active(), name)
    local prefix = "DragonflightUI" .. name
    assert(not _G[prefix .. "Background"]:IsShown() and not _G[prefix .. "Border"]:IsShown(), name .. " old art")
    assert(#shown(art, "SmallFrameLines") > 0 and #shown(art, "SmallFrameShadow") > 0, name)
    assert(near(farEdge(art), 84.5), name .. " borders end " .. farEdge(art)) -- 14 past the bars' end
    -- Shadow under the portrait, fills too; the ring above the borders; the names above the ring.
    assert(art.portrait.layer == "ARTWORK", name .. " portrait layer")
    above({ art.portrait }, shown(art, "SmallFrameShadow"), name .. " portrait over shadow")
    local power = name == "TargetFrameToT" and DragonflightUIToTManaBar or art.power
    for _, bar in ipairs({ art.health, power }) do
        assert(bar:GetFrameLevel() == art.unit:GetFrameLevel() and bar.fill.layer == "BORDER", name .. " bar level")
        above({ art.portrait }, { bar.fill }, name .. " portrait trims the fill")
    end
    above(shown(art, "SmallFrameRing"), shown(art, "SmallFrameLines"), name .. " ring")
    assert(art.health.fill:GetTexture():find(SQUARE .. "Health$"), name .. " " .. art.health.fill:GetTexture())
    assert(power.fill:GetTexture():find(SQUARE .. "Mana$"), name .. " " .. power.fill:GetTexture())
end
ringAt(frames.TargetFrameToT, -26.13, 24.73, 52)
ringAt(frames.FocusFrameToT, -26.13, 25.73, 52)
ringAt(frames.PetFrame, -26.13, 24.73, 52)
for _, name in ipairs({ "TargetFrameToT", "FocusFrameToT" }) do
    assert(not _G[name .. "Background"]:IsShown(), "the game's black patch is left showing")
    assert(frames[name].texts:GetFrameLevel() > shown(frames[name], "SmallFrameRing")[1].parent:GetFrameLevel())
end

-- The longer image name is swapped first; it ends in the shorter one.
local totFill = DragonflightUIToTManaBar.fill
totFill:SetTexture("x\\UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-RunicPower")
assert(totFill:GetTexture() == "x\\UI-HUD-UnitFrame-Player-PortraitOn-Bar-RunicPower", totFill:GetTexture())

-- The focus target's and the pet's power image follows the power, and keeps its own colour
-- when the game tints the bar.
for _, name in ipairs({ "FocusFrameToT", "PetFrame" }) do
    local bar = frames[name].power
    for token, image in pairs({ RAGE = "Rage", ENERGY = "Energy", FOCUS = "Focus", RUNIC_POWER = "RunicPower",
        MANA = "Mana" }) do
        powerToken = token
        bar.fill.vertex = { 0, 0, 1 }
        bar:SetStatusBarColor(0, 0, 1)
        assert(bar.fill:GetTexture():find(SQUARE .. image .. "$"), name .. " " .. bar.fill:GetTexture())
        assert(bar.fill.vertex[1] == 1 and bar.fill.vertex[2] == 1, name .. " tinted")
    end
    -- A vehicle's own power keeps the game's look.
    powerToken, bar.fill.vertex = "PYRITE", { .2, .3, .4 }
    bar:SetStatusBarColor(.2, .3, .4)
    assert(bar.fill.vertex[1] == .2)
    powerToken = "MANA"
    bar:SetStatusBarColor(0, 0, 1)
end

-- Debuffs and the pet's mood stay clear of the bars, at stock size and after resizing.
local function debuffAt(name, corner, x, y)
    local point = _G[name .. "Debuff1"].point
    assert(point and point[1] == "TOPLEFT" and point[2] == _G[name .. "HealthBar"] and point[3] == corner
        and near(point[4], x) and near(point[5], y), ("%s debuffs at %s %s %s"):format(name,
        tostring(point and point[3]), tostring(point and point[4]), tostring(point and point[5])))
end
debuffAt("TargetFrameToT", "TOPRIGHT", 5, 3)
debuffAt("FocusFrameToT", "TOPRIGHT", 5, 3)
debuffAt("PetFrame", "BOTTOMLEFT", 3.5, -12.5)
local mood = PetFrameHappiness.point
assert(mood[1] == "LEFT" and mood[2] == PetFrameHealthBar and near(mood[4], 6) and near(mood[5], -10.75))

local art = frames.TargetFrameToT
assert(S:Set("unit.targettarget.healthWidth", 120) and S:Set("unit.targettarget.powerWidth", 120))
assert(art.health:GetWidth() == 120 and DragonflightUIToTManaBar:GetWidth() == 123.5, DragonflightUIToTManaBar:GetWidth())
assert(near(farEdge(art), 134), farEdge(art))
debuffAt("TargetFrameToT", "TOPRIGHT", 5, 3)
-- A longer power bar pushes the debuffs further out.
assert(S:Set("unit.targettarget.powerWidth", 150))
assert(near(farEdge(art), 164), farEdge(art))
debuffAt("TargetFrameToT", "TOPRIGHT", 35, 3)
assert(near(farEdge(frames.FocusFrameToT), 84.5), "focus target follows its own settings")
assert(S:Set("unit.pet.powerHeight", 20) and S:Set("unit.pet.healthWidth", 140))
debuffAt("PetFrame", "BOTTOMLEFT", 3.5, -25)
assert(PetName:GetWidth() == 120, "the pet's name leaves room for its level: " .. PetName:GetWidth())
S:Reset("Unit Frames")
assert(near(farEdge(art), 84.5) and DragonflightUIToTManaBar:GetWidth() == 74)
debuffAt("TargetFrameToT", "TOPRIGHT", 5, 3)
debuffAt("PetFrame", "BOTTOMLEFT", 3.5, -12.5)

-- The pet's combat glow comes from the new art, and the game's old one stays blank.
local coords = {}
PetAttackModeTexture = CreateFrame("Texture", "PetAttackModeTexture", PetFrame)
PetAttackModeTexture:Show()
function PetAttackModeTexture:SetTexCoord(...) coords = { ... } end
M.tick(.1)
local pet = frames.PetFrame
local ringGlow = shown(pet, "SmallFrameRingGlow")
assert(#ringGlow == 1 and ringGlow[1].blend == "ADD" and #shown(pet, "SmallFrameLineGlow") > 0, "no pet glow")
above(ringGlow, shown(pet, "SmallFrameRing"), "ring glow")
above(shown(pet, "SmallFrameLineGlow"), shown(pet, "SmallFrameLines"), "border glow")
assert(coords[1] == 0 and coords[2] == 0 and coords[4] == 0, "the old pet glow is showing")
PetAttackModeTexture:Hide()
M.tick(.1)
assert(#shown(pet, "SmallFrameRingGlow") == 0 and #shown(pet, "SmallFrameLineGlow") == 0)

-- The focus target has text settings of its own; they start on what the frame did before.
assert(S.byID["unit.focustarget.health"].default == "legacy" and S.byID["unit.focustarget.power"].default == "legacy")
local function value(bar)
    for _, item in ipairs(M.frames) do
        if item.kind == "FontString" and item.drakeishBar == bar and item:IsShown() then return item:GetText() end
    end
end
assert(value(FocusFrameToTHealthBar) == nil, "new text appeared by itself")
assert(S:Set("unit.focustarget.health", "always") and value(FocusFrameToTHealthBar) == "700")
-- The game sends no events for these units; the text follows the bars.
for _, case in ipairs({ { "focustarget", FocusFrameToTHealthBar },
    { "targettarget", TargetFrameToTHealthBar } }) do
    local unit, bar = case[1], case[2]
    numbers[unit] = 450
    bar:SetValue(450)
    assert(value(bar) == "450", unit .. " text is stale: " .. tostring(value(bar)))
end
numbers.targettarget = 320
TargetFrameToTManaBar:SetMinMaxValues(0, 1000)
TargetFrameToTManaBar:SetValue(320)
assert(value(DragonflightUIToTManaBar) == "320", "power text is stale: " .. tostring(value(DragonflightUIToTManaBar)))
numbers.focustarget = 610
M.event("UNIT_TARGET", "focus")
assert(value(FocusFrameToTHealthBar) == "610", "focus changing target")

-- Its name settings win over "Unit frame text", also after the appearance code styles names again.
assert(S:Set("appearance.units.size", 11) and S:Set("unit.focustarget.nameSize", 18))
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_SPELLCAST_STOP" }) do
    M.event(event)
    local _, size = FocusFrameToTTextureFrameName:GetFont()
    assert(size == 18, "name size lost after " .. event .. ": " .. tostring(size))
end
assert(S:Set("unit.focustarget.nameSize", 0))
local _, size = FocusFrameToTTextureFrameName:GetFont()
assert(size == 11, "back to Unit frame text: " .. tostring(size))

-- Every size the sliders allow: no inverted or surplus pieces.
for name in pairs(frames) do
    local F = addon.FrameArt[name]
    for _, hw in ipairs({ 32, 70.5, 360 }) do
        for _, hh in ipairs({ 6, 10, 18, 60 }) do
            for _, pw in ipairs({ 24, 74, 360 }) do
                for _, ph in ipairs({ 3, 7.5, 40 }) do
                    for _, scale in ipairs({ .5, 1, 1.5, 2 }) do
                        local inset = F:PowerInset(hw, hh, pw, ph, scale)
                        assert(inset >= 0 and inset <= 3.5, inset)
                        F:Apply(hw, hh, pw, ph, scale)
                        for _, kind in ipairs({ "SmallFrameLines", "SmallFrameShadow" }) do
                            for _, item in ipairs(shown(frames[name], kind)) do
                                assert(item:GetWidth() > 0 and item:GetHeight() > 0, "inverted piece")
                                assert(item.point[1] == "TOPLEFT" and item.point[2] == frames[name].health)
                            end
                        end
                        assert(#F:GlowPieces() > 1)
                    end
                end
            end
        end
    end
end
print("Redrawn small frames: ring, layers, bar images, debuffs, pet glow, focus target text, reset and all sizes passed")
