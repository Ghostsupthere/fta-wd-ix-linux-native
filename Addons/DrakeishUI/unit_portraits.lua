local _, addon = ...
local S = addon.Settings
local groups = {
    player = { "player", "PlayerPortrait" },
    target = { "target", "TargetFramePortrait" },
    focus = { "focus", "FocusFramePortrait" },
    targettarget = { "targettarget", "TargetFrameToTPortrait" },
    party = { "party1", "party2", "party3", "party4" },
}
local order = { "player", "target", "focus", "targettarget", "party" }
local portraits = {}
local probe = CreateFrame("PlayerModel", nil, UIParent)
probe:Hide()
local supports3D = probe.SetClipCircle and probe:SetClipCircle(false)

local choices = {
    { value = "2d", name = "2D" },
    { value = "class", name = "Class icon" },
    { value = "off", name = "Off" },
}
if supports3D then table.insert(choices, 2, { value = "3d", name = "3D" }) end

local function setBaseVisible(entry, visible)
    if visible and entry.baseAlpha then
        entry.base:SetAlpha(entry.baseAlpha)
        entry.baseAlpha = nil
    elseif not visible and not entry.baseAlpha then
        entry.baseAlpha = entry.base:GetAlpha()
        entry.base:SetAlpha(0)
    end
end

local function stopModel(entry)
    if not entry.model then return end
    entry.model:Hide()
    entry.model:SetScript("OnUpdate", nil)
    entry.guid = nil
end

local function requestModel(entry, guid)
    local model = entry.model
    if not model then
        model = CreateFrame("PlayerModel", nil, entry.parent)
        model:SetAllPoints(entry.base)
        model:SetFrameLevel(entry.parent:GetFrameLevel())
        model:EnableMouse(false)
        model:SetClipCircle(true)
        entry.model = model
    end

    -- Clear the previous unit first so a load failure can only reveal the 2D face.
    entry.guid = guid
    model:ClearModel()
    model:Show()
    model:SetUnit(entry.unit)
    if model:GetModel() then
        model:SetScript("OnUpdate", nil)
        return
    end

    local elapsed = 0
    model:SetScript("OnUpdate", function(self, dt)
        elapsed = elapsed + dt
        if elapsed < .25 then return end
        elapsed = 0
        if UnitGUID(entry.unit) ~= entry.guid then
            self:ClearModel()
            self:SetScript("OnUpdate", nil)
            return
        end
        self:SetUnit(entry.unit)
        if self:GetModel() then self:SetScript("OnUpdate", nil) end
    end)
end

local function refresh(entry, reload)
    local mode = S:Get("unit." .. entry.group .. ".portrait") or "2d"
    local guid = entry.parent:IsVisible() and UnitGUID(entry.unit)
    if mode ~= "3d" or not guid then
        stopModel(entry)
    elseif entry.guid ~= guid or reload then
        requestModel(entry, guid)
    end

    local class
    if mode == "class" and guid and UnitIsPlayer(entry.unit) then
        local _, token = UnitClass(entry.unit)
        class = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
    end
    if class then
        if not entry.icon then
            entry.icon = entry.parent:CreateTexture(nil, "OVERLAY", nil, 0)
            entry.icon:SetAllPoints(entry.base)
            entry.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        end
        entry.icon:SetTexCoord(unpack(class))
        entry.icon:Show()
    elseif entry.icon then
        entry.icon:Hide()
    end
    setBaseVisible(entry, not class and mode ~= "off")
end

local function adopt(group, unit, base)
    if not base then return end
    local entry = portraits[unit]
    if not entry then
        entry = { group = group, unit = unit, base = base, parent = base:GetParent() }
        portraits[unit] = entry
        entry.parent:HookScript("OnShow", function() refresh(entry, true) end)
        entry.parent:HookScript("OnHide", function() stopModel(entry) end)
    end
    return entry
end

local function refreshAll()
    for _, group in ipairs(order) do
        local definition = groups[group]
        if group == "party" then
            for i, unit in ipairs(definition) do
                local frame = _G["CustomPartyFrame" .. i]
                adopt(group, unit, frame and frame.portrait)
            end
        else
            adopt(group, definition[1], _G[definition[2]])
        end
    end
    for _, entry in pairs(portraits) do refresh(entry, false) end
end

-- Custom party buttons are created after the settings profile applies. The
-- packager calls this once after each portrait region is attached.
function addon.RegisterPartyPortrait(unit, base)
    local entry = adopt("party", unit, base)
    if entry then refresh(entry, false) end
end

for _, group in ipairs(order) do
    S:Register({
        id = "unit." .. group .. ".portrait", name = "Portrait", category = "Unit Frames",
        group = "Portrait", type = "dropdown", default = "2d", choices = choices,
        keywords = group .. " face class icon round portrait", apply = refreshAll,
        validate = function(value)
            -- Retain a saved 3D selection when booting an older client, while
            -- the effective choice falls back to 2D for this session.
            if value == "3d" then return supports3D and value or "2d" end
            if value == "2d" or value == "class" or value == "off" then return value end
        end,
    })
end

local events = CreateFrame("Frame")
for _, event in ipairs({
    "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "PARTY_MEMBERS_CHANGED", "UNIT_TARGET", "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED",
}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, unit)
    if not S:IsReady() then return end
    if event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED" then
        local guid = unit and UnitGUID(unit)
        if not guid then return end
        for token, entry in pairs(portraits) do
            if token == unit or UnitGUID(token) == guid then refresh(entry, true) end
        end
    elseif event ~= "UNIT_TARGET" or unit == "target" then
        refreshAll()
    end
end)

-- Combat glow ---------------------------------------------------------------
-- A red glow around the whole frame, cut and stretched along with resized bars (see
-- UnitBarSizes), or a pulsing ring sized from the portrait.
local GLOW_TEXTURE = "Interface\\AddOns\\DrakeishUI\\assets\\PortraitGlow"
local GLOW_SCALE = 1.5
local ATLAS = "Interface\\Addons\\DrakeishUI\\modules\\DragonflightUI\\Textures\\uiunitframe"
local TARGET_ART = "Interface\\Addons\\DrakeishUI\\modules\\DragonflightUI\\Textures\\Unitframe\\"
    .. "UI-HUD-UnitFrame-Target-PortraitOn-InCombat"
local PET_COORDS = { .3095703125, .4208984375, .3125, .404296875 }
local glows = {}

local function playerState()
    if UnitHasVehiclePlayerFrameUI and UnitHasVehiclePlayerFrameUI("player") then return nil end
    if UnitAffectingCombat("player") or PlayerFrame.onHateList or PlayerFrame.inCombat then return "combat" end
    if IsResting() then return "rest" end
end

local function petState()
    if (PetAttackModeTexture and PetAttackModeTexture:IsShown())
        or (PetFrameFlash and PetFrameFlash:IsShown()) then return "combat" end
end

-- Each place() puts the glow art where it belongs on the stock frame.
local glowSpecs = {
    { group = "player", portrait = "PlayerPortrait", frame = "PlayerFrame", state = playerState,
      needs = "DragonflightUIPlayerFrameBorder", path = ATLAS,
      coords = { 199 / 1024, 391 / 1024, 87 / 512, 158 / 512 },
      place = function(art)
          art:SetPoint("TOPLEFT", DragonflightUIPlayerFrameBorder, "TOPLEFT", 1, 1)
          art:SetSize(192, 71)
      end },
    { group = "target", portrait = "TargetFramePortrait", frame = "TargetFrame",
      flash = "DragonflightUITargetFrameFlash", path = TARGET_ART, coords = { 0, 1, 0, 1 } },
    { group = "focus", portrait = "FocusFramePortrait", frame = "FocusFrame",
      flash = "DragonflightUIFocusFrameFlash", path = TARGET_ART, coords = { 0, 1, 0, 1 } },
    -- The pet's stock-size glow is the game's own (petglow.lua); this one is for resized bars.
    { group = "pet", portrait = "PetPortrait", frame = "PetFrame", state = petState, resizedOnly = true,
      path = ATLAS, coords = PET_COORDS,
      place = function(art)
          art:SetPoint("CENTER", PetFrame, "CENTER", -4, 1)
          art:SetSize(116, 49)
      end },
}

local function attachGlow(spec)
    local glow = glows[spec.group]
    if glow then return glow end
    local portrait, frame = _G[spec.portrait], _G[spec.frame]
    if not portrait or not frame then return end
    local flash = spec.flash and _G[spec.flash]
    if spec.flash and not flash then return end
    local ring = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    ring:SetTexture(GLOW_TEXTURE)
    ring:SetBlendMode("ADD")
    ring:SetPoint("CENTER", portrait, "CENTER")
    ring:Hide()
    local art = frame:CreateTexture(nil, "OVERLAY")
    art:SetTexture(spec.path)
    art:SetTexCoord(unpack(spec.coords))
    art:SetBlendMode("ADD")
    if flash then art:SetAllPoints(flash)
    elseif not spec.needs then spec.place(art) end
    art:Hide()
    glow = { spec = spec, ring = ring, art = art, portrait = portrait, flash = flash, shown = {} }
    glows[spec.group] = glow
    if flash then
        flash:SetTexture("")
    elseif spec.group == "player" and _G.PlayerStatusTexture then
        -- Whatever draws it, the old frame-wide glow stays hidden.
        hooksecurefunc(PlayerStatusTexture, "Show", function(self) self:Hide() end)
        PlayerStatusTexture:Hide()
    end
    return glow
end

local function glowColour(state)
    if state == "rest" then return 1, .85, .25, .55 end
    return 1, .1, .08, 1
end

local function hidePieces(glow)
    for _, texture in ipairs(glow.shown) do texture:Hide() end
end

-- The textures making up the whole-frame glow at the frame's current size.
local function framePieces(glow)
    local own = glow.spec.group == "player" and addon.FrameArt
    if own and own:Active() then
        -- The redrawn player frame brings its own glow parts, laid out for its size.
        local pieces, revision = own:GlowPieces()
        if glow.revision ~= revision or glow.pieces ~= pieces then
            hidePieces(glow)
            glow.art:Hide()
            glow.pieces, glow.revision = pieces, revision
        end
        return glow.pieces
    end
    local needs = glow.spec.needs
    if needs and not glow.placed then
        -- Without the frame art to line up with, the ring is used instead.
        if not _G[needs] then return end
        glow.spec.place(glow.art)
        glow.placed = true
    end
    local sizes = addon.UnitBarSizes
    local revision = sizes and sizes.ResizeRevision and sizes:ResizeRevision(glow.spec.frame)
    if not revision then
        if glow.spec.resizedOnly then return end
        if glow.revision then hidePieces(glow); glow.revision, glow.pieces = nil, nil end
        glow.stock = glow.stock or { glow.art }
        return glow.stock
    end
    if glow.revision ~= revision then
        hidePieces(glow)
        glow.art:Hide()
        glow.pieces = sizes:ResizedArt(glow.spec.frame, glow.art)
        glow.revision = revision
        for _, texture in ipairs(glow.pieces or {}) do
            texture:SetBlendMode("ADD")
            texture:Hide()
        end
    end
    return glow.pieces
end

-- The game's fixed-size pet glow is blanked while the stretched one stands in for it.
-- petglow.lua sets these coordinates again whenever the pet frame updates.
local function stockPetGlow(glow, visible)
    if not visible then glow.blanked = true
    elseif not glow.blanked then return
    else glow.blanked = nil end
    for _, texture in ipairs({ _G.PetAttackModeTexture, _G.PetFrameFlash }) do
        if visible then texture:SetTexCoord(unpack(PET_COORDS)) else texture:SetTexCoord(0, 0, 0, 0) end
    end
end

local pulse = 0
local function updateGlow(glow)
    local spec = glow.spec
    local enabled = S:IsReady() and S:Get("unit." .. spec.group .. ".combatGlow") ~= false
    local pieces
    if spec.resizedOnly then
        pieces = framePieces(glow)
        stockPetGlow(glow, not pieces)
        if not pieces then hidePieces(glow); glow.shown = {}; return end
    end
    local state
    if enabled then
        if glow.flash then state = glow.flash:IsShown() and "combat" or nil
        else state = spec.state() end
    end
    local ring = glow.ring
    if not state or not glow.portrait:IsVisible() then
        ring:Hide()
        hidePieces(glow)
        return
    end
    local style = spec.resizedOnly and "frame" or S:Get("unit." .. spec.group .. ".combatGlowStyle")
    if style ~= "ring" then pieces = pieces or framePieces(glow) else pieces = nil end
    local r, g, b, a = glowColour(state)
    if state ~= "rest" then a = .35 + .65 * (.5 + .5 * math.sin(pulse * 4.5)) end
    if not pieces then
        hidePieces(glow)
        local size = (glow.portrait:GetWidth() or 56) * GLOW_SCALE
        ring:SetSize(size, size)
        ring:SetVertexColor(r, g, b)
        ring:SetAlpha(a)
        ring:Show()
        return
    end
    ring:Hide()
    if glow.shown ~= pieces then hidePieces(glow); glow.shown = pieces end
    for _, texture in ipairs(pieces) do
        texture:SetVertexColor(r, g, b)
        texture:SetAlpha(a)
        texture:Show()
    end
end

local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, elapsed)
    pulse = pulse + elapsed
    for _, spec in ipairs(glowSpecs) do
        local glow = glows[spec.group] or attachGlow(spec)
        if glow then updateGlow(glow) end
    end
end)

for _, spec in ipairs(glowSpecs) do
    if not spec.resizedOnly then
        S:Register({
            id = "unit." .. spec.group .. ".combatGlow", name = "Combat glow", category = "Unit Frames",
            group = "Portrait", type = "toggle", default = true,
            desc = "A pulsing red glow while in combat (soft gold while resting).",
            keywords = spec.group .. " combat glow pulse ring red flash",
        })
        S:Register({
            id = "unit." .. spec.group .. ".combatGlowStyle", name = "Combat glow shape", category = "Unit Frames",
            group = "Portrait", type = "dropdown", default = "frame",
            choices = { { value = "frame", name = "Whole frame" }, { value = "ring", name = "Portrait ring" } },
            keywords = spec.group .. " combat glow shape whole frame portrait ring",
            validate = function(value) if value == "frame" or value == "ring" then return value end end,
        })
    end
end
