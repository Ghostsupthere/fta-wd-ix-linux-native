local _, addon = ...
local S, B = addon.Settings, addon.UnitBarSizes
local dimensionKeys = {"healthWidth", "healthHeight", "powerWidth", "powerHeight"}
local layouts = {
    {group="player", frame="PlayerFrame", portrait="PlayerPortrait", side="left", method="ChangePlayerframe",
        widen="PlayerName"},
    {group="target", frame="TargetFrame", portrait="TargetFramePortrait", side="right", method="ChangeTargetFrame",
        widen="TargetFrameTextureFrameName"},
    {group="targettarget", frame="TargetFrameToT", portrait="TargetFrameToTPortrait", side="left",
        method="ChangeToT", power="DragonflightUIToTManaBar", name="TargetFrameToTTextureFrameName"},
    {group="focus", frame="FocusFrame", portrait="FocusFramePortrait", side="right", method="ChangeFocusFrame",
        widen="FocusFrameTextureFrameName"},
    {group="focustarget", frame="FocusFrameToT", portrait="FocusFrameToTPortrait", side="left",
        method="ChangeFocusToT", name="FocusFrameToTTextureFrameName"},
    {group="pet", frame="PetFrame", portrait="PetPortrait", side="left", method="ChangePetFrame", name="PetName",
        nameRoom=20},
}
for i = 1, 5 do
    layouts[#layouts + 1] = {group="boss", frame="Boss" .. i .. "TargetFrame", side="right"}
    layouts[#layouts + 1] = {group="arena", frame="ArenaEnemyFrame" .. i, side="left"}
end

local function capture(region)
    local points = {}
    for i = 1, region:GetNumPoints() do
        local point, relative, relativePoint, x, y = region:GetPoint(i)
        if type(relative) == "number" then
            points[i] = {point, relative, relativePoint}
        else
            points[i] = {point, relative or UIParent, relativePoint, x, y}
        end
    end
    return {width = region:GetWidth(), height = region:GetHeight(), points = points}
end

local function restore(region, baseline)
    region:SetSize(baseline.width, baseline.height)
    region:ClearAllPoints()
    for _, point in ipairs(baseline.points) do region:SetPoint(unpack(point)) end
end

-- A region's rectangle and texture coordinates, measured from where the health bar's
-- portrait-side top corner sits at stock size. Relative, so moving the frame is harmless.
local function artRect(entry, frame, source)
    local fl, ft = frame:GetLeft(), frame:GetTop()
    local l, r, t, b = source:GetLeft(), source:GetRight(), source:GetTop(), source:GetBottom()
    if not (entry.origin and fl and ft and l and r and t and b) or r <= l or t <= b then return end
    local ox, oy = fl + entry.origin[1], ft + entry.origin[2]
    local ulx, uly, _, lly, urx = source:GetTexCoord()
    return {left = l - ox, right = r - ox, top = t - oy, bottom = b - oy, u0 = ulx, u1 = urx, v0 = uly, v1 = lly}
end

local function addEdge(entry, source, portrait, right)
    local left, rightEdge = source:GetLeft(), source:GetRight()
    local base = entry.portraitBase
    local cut
    if portrait then
        cut = base and (right and base.left or base.right) or right and portrait:GetLeft() or portrait:GetRight()
        if cut then cut = cut + (right and -4 or 4) end
    end
    local path = source:GetTexture()
    local art = entry.metrics and entry.arts[source]
    if not cut or not left or not rightEdge or rightEdge <= left or not path or path == "" then return end
    local width = rightEdge - left
    local split = (cut - left) / width
    if art then
        width = art.right - art.left
        split = ((right and -entry.cutD or entry.cutD) - art.left) / width
    end
    split = math.min(1, math.max(0, split))
    if split <= 0 or split >= 1 then return end
    local ulx, uly, llx, lly, urx, ury, lrx, lry = source:GetTexCoord()
    local function between(a, b) return a + (b - a) * split end
    local slice = entry.slices[source]
    if not slice then
        slice = source:GetParent():CreateTexture(nil, source:GetDrawLayer(), nil, 5)
        entry.slices[source] = slice
    end
    slice:SetTexture(path)
    slice:ClearAllPoints()
    -- A scaled portrait scales the baked ring with it, about the portrait centre.
    local scale = entry.scale or 1
    local scaled = scale ~= 1 and base and base.cx and source:GetTop()
    local ox, oy
    local height = art and art.top - art.bottom or source:GetHeight()
    if scaled and art then
        ox = ((right and art.right or art.left) - entry.portraitRel[1]) * scale
        oy = (art.top - entry.portraitRel[2]) * scale
    elseif scaled then
        ox = ((right and rightEdge or left) - (base.left + base.right) / 2) * scale
        oy = (source:GetTop() - (base.top + base.bottom) / 2) * scale
    end
    if right then
        slice:SetTexCoord(between(ulx, urx), between(uly, ury), between(llx, lrx), between(lly, lry), urx, ury, lrx, lry)
        if scaled then slice:SetPoint("TOPRIGHT", portrait, "CENTER", ox, oy)
        else slice:SetPoint("TOPRIGHT", source, "TOPRIGHT") end
        slice:SetSize(width * (1 - split) * (scaled and scale or 1), height * (scaled and scale or 1))
    else
        slice:SetTexCoord(ulx, uly, llx, lly, between(ulx, urx), between(uly, ury), between(llx, lrx), between(lly, lry))
        if scaled then slice:SetPoint("TOPLEFT", portrait, "CENTER", ox, oy)
        else slice:SetPoint("TOPLEFT", source, "TOPLEFT") end
        slice:SetSize(width * split * (scaled and scale or 1), height * (scaled and scale or 1))
    end
    slice:SetAlpha(entry.hidden[source] or source:GetAlpha())
    if source.GetVertexColor then slice:SetVertexColor(source:GetVertexColor()) end
    if source:IsShown() then slice:Show() else slice:Hide() end
    return slice
end

-- The frame art module draws this frame itself, from separate parts.
local function ownArt(spec)
    local art = addon.FrameArt and addon.FrameArt[spec.frame]
    if art and art:Active() then return art end
end

local function artSources(spec, frame)
    local result, seen = {}, {}
    if ownArt(spec) then return result end
    local function add(texture)
        if texture and texture.GetTexture and not seen[texture] then
            result[#result + 1], seen[texture] = texture, true
        end
    end
    local f = spec.frame
    add(_G["DragonflightUI" .. f .. "Background"])
    add(_G["DragonflightUI" .. f .. "Border"])
    add(_G[f .. "NameBackground"])
    if not spec.method then
        add(_G[f .. "Texture"])
        add(_G[f .. "TextureFrameTexture"])
        add(frame.texture)
    end
    return result
end

local function hidePool(pool)
    for _, texture in ipairs(pool) do texture:Hide() end
end

-- Grid cells covering the rest of one art layer (everything past the portrait piece).
local function addCells(entry, source, health, right)
    local pool = entry.cells[source]
    if not pool then
        pool = {}
        entry.cells[source] = pool
    end
    B:PlaceCells(pool, B:SliceCells(entry.arts[source], entry.metrics), source:GetParent(),
        source:GetDrawLayer(), source:GetTexture(), health, right and "right" or "left")
    for i = 1, pool.used do
        local texture = pool[i]
        texture:SetAlpha(entry.hidden[source] or source:GetAlpha())
        if source.GetVertexColor then texture:SetVertexColor(source:GetVertexColor()) end
        if source:IsShown() then texture:Show() else texture:Hide() end
    end
    return pool
end

-- The addon tints the frame art red in combat; the pieces standing in for it must follow.
local function followTint(entry, source)
    if entry.tinted[source] or not source.SetVertexColor then return end
    entry.tinted[source] = true
    hooksecurefunc(source, "SetVertexColor", function(_, r, g, b, a)
        if not entry.active or entry.hidden[source] == nil then return end
        -- The tint sets alpha too, which would bring the replaced art back.
        source:SetAlpha(0)
        local slice, pool = entry.slices[source], entry.cells[source]
        if slice then slice:SetVertexColor(r, g, b, a or 1) end
        if pool then
            for i = 1, pool.used do pool[i]:SetVertexColor(r, g, b, a or 1) end
        end
    end)
end

local function enableArt(entry, spec, frame, health, power)
    local portrait = _G[spec.portrait or spec.frame .. "Portrait"] or frame.portrait
    local right = spec.side == "right"
    local gridded = false
    for _, source in ipairs(artSources(spec, frame)) do
        local nameStrip = source == _G[spec.frame .. "NameBackground"]
        -- The portrait end keeps its shape; the rest is rebuilt around the resized bars.
        local keep = addEdge(entry, source, portrait, right)
        if keep and not nameStrip and entry.metrics and entry.arts[source] then
            followTint(entry, source)
            if addCells(entry, source, health, right).used > 0 then gridded = true end
        elseif entry.cells[source] then
            hidePool(entry.cells[source])
        end
        if keep or not portrait or nameStrip then
            if entry.hidden[source] == nil then entry.hidden[source] = source:GetAlpha() end
            source:SetAlpha(0)
        end
    end
    if ownArt(spec) then gridded = true end
    -- Plain backings only where there is no frame art to stretch.
    if not gridded then
        if not entry.healthBacking then entry.healthBacking = B:CreateBacking(health) end
        if power and not entry.powerBacking then entry.powerBacking = B:CreateBacking(power) end
    end
    if entry.healthBacking then
        if gridded then entry.healthBacking:Hide() else entry.healthBacking:Show() end
    end
    if entry.powerBacking then
        if gridded then entry.powerBacking:Hide() else entry.powerBacking:Show() end
    end
end

local function resetArt(entry)
    if entry.healthBacking then entry.healthBacking:Hide() end
    if entry.powerBacking then entry.powerBacking:Hide() end
    for source, alpha in pairs(entry.hidden) do source:SetAlpha(alpha) end
    for _, slice in pairs(entry.slices) do slice:Hide() end
    for _, pool in pairs(entry.cells) do hidePool(pool) end
    wipe(entry.hidden)
end

local function findBars(f, frame)
    return _G[f .. "HealthBar"] or _G[f .. "Health"] or frame.healthbar or frame.healthBar or frame.HealthBar,
        _G[f .. "ManaBar"] or _G[f .. "PowerBar"] or _G[f .. "Mana"] or frame.manabar or frame.manaBar
            or frame.powerbar or frame.powerBar or frame.PowerBar
end

local function portraitScale(group)
    local value = S:Get("unit." .. group .. ".portraitScale")
    if type(value) ~= "number" or value <= 0 then return 1 end
    return value / 100
end

local function deactivate(entry, spec, frame, health)
    restore(health, entry.health)
    if entry.primary and entry.power then restore(entry.primary, entry.power) end
    if entry.name then restore(entry.name, entry.nameLayout) end
    if entry.widen then entry.widen.region:SetWidth(entry.widen.width) end
    if entry.portraitMoved and entry.portraitBase then
        restore(_G[spec.portrait], entry.portraitBase.layout)
        entry.portraitMoved = nil
    end
    frame:SetHitRectInsets(unpack(entry.insets))
    resetArt(entry)
    entry.active = nil
    entry.revision = entry.revision + 1
    local own = ownArt(spec)
    if own then own:Apply() end
    B:PlaceTargetAuras(frame)
    B:PlaceSmallExtras(frame)
end

-- Where the stock layout puts the health bar and each art layer, for the grid.
local function captureArt(entry, spec, frame, health)
    entry.origin, entry.cutD, entry.portraitRel = nil, nil, nil
    entry.arts = {}
    local right, base = spec.side == "right", entry.portraitBase
    local fl, ft = frame:GetLeft(), frame:GetTop()
    local top = health:GetTop()
    local x
    if right then x = health:GetRight() else x = health:GetLeft() end
    if not (base and fl and ft and top and x) then return end
    entry.origin = {x - fl, top - ft}
    entry.portraitRel = {(base.left + base.right) / 2 - x, (base.top + base.bottom) / 2 - top}
    if right then entry.cutD = x - (base.left - 4) else entry.cutD = base.right + 4 - x end
    for _, source in ipairs(artSources(spec, frame)) do entry.arts[source] = artRect(entry, frame, source) end
end

local function barMetrics(entry, spec, power, hw, hh, pw, ph, scale)
    if not entry.origin then return end
    local right, base = spec.side == "right", entry.portraitBase
    local centre = right and -entry.portraitRel[1] or entry.portraitRel[1]
    -- A health bar anchored to the portrait moves out as the portrait grows.
    local shift = 0
    local anchor = entry.health.points[1]
    if anchor and anchor[2] == _G[spec.portrait or ""] then shift = (base.right - base.left) / 2 * (scale - 1) end
    local both = power and entry.power
    return {
        side = right and "right" or "left", cut = entry.cutD,
        dcut = centre + (entry.cutD - centre) * scale - shift,
        gap = entry.gap, pstart = right and -entry.powerX or entry.powerX,
        base = {hw = entry.health.width, hh = entry.health.height,
            pw = both and entry.power.width or nil, ph = both and entry.power.height or nil},
        now = {hw = hw, hh = hh, pw = both and pw or nil, ph = both and ph or nil},
    }
end

-- Buffs, debuffs and the cast bar of the target and focus frames. The game hangs auras
-- from the bottom of the unit frame, well below the bars, and the addon also kept a cast
-- bar's height free above them. They follow the bars instead, and the cast bar goes
-- under whatever auras there are.
local AURA_GAP, CASTBAR_GAP = 5, 6
local SHORT_BARS = 105 -- with shorter bars than this, a row of auras reaches the portrait
local auraFrames = {TargetFrame = true, FocusFrame = true}

-- Where auras start, from the health bar's bottom left corner.
local function auraCorner(name, frame)
    local health, power = findBars(name, frame)
    if not health then return end
    local left, bottom, right = health:GetLeft(), health:GetBottom(), health:GetRight()
    if not (left and bottom and right) then return end
    local healthLeft, healthBottom = left, bottom
    if power then
        local l, b = power:GetLeft(), power:GetBottom()
        if l and b then left, bottom = math.min(left, l), math.min(bottom, b) end
    end
    local portrait = _G[name .. "Portrait"]
    if right - left < SHORT_BARS and portrait and portrait:GetBottom() then
        bottom = math.min(bottom, portrait:GetBottom())
    end
    return health, left - healthLeft, bottom - AURA_GAP - healthBottom
end

local function lowestAura(name)
    local lowest
    for _, kind in ipairs({"Buff", "Debuff"}) do
        local i = 1
        while _G[name .. kind .. i] do
            local aura = _G[name .. kind .. i]
            local bottom = aura:IsShown() and aura:GetBottom()
            if bottom and (not lowest or bottom < lowest) then lowest = bottom end
            i = i + 1
        end
    end
    return lowest
end

function B:PlaceTargetCastbar(frame)
    local name = frame and frame:GetName()
    local bar = auraFrames[name or ""] and _G[name .. "SpellBar"]
    if not bar then return end
    local health, x, y = auraCorner(name, frame)
    if not health then return end
    local lowest = lowestAura(name)
    if lowest then y = math.min(y, lowest - CASTBAR_GAP - health:GetBottom()) end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", health, "BOTTOMLEFT", x + 2, y)
end

-- Moves the first aura, which the others hang from, and then the cast bar.
function B:PlaceTargetAuras(frame)
    local name = frame and frame:GetName()
    if not auraFrames[name or ""] then return end
    local health, x, y = auraCorner(name, frame)
    if not health then return end
    for _, kind in ipairs({"Buff", "Debuff"}) do
        local aura = _G[name .. kind .. "1"]
        if aura and aura:IsShown() and aura:GetNumPoints() > 0 then
            local _, anchor = aura:GetPoint(1)
            -- Only the first group hangs from the frame (or from health, once moved).
            if anchor == frame or anchor == health then
                aura:ClearAllPoints()
                aura:SetPoint("TOPLEFT", health, "BOTTOMLEFT", x, y)
            end
        end
    end
    self:PlaceTargetCastbar(frame)
end

if Target_Spellbar_AdjustPosition then
    hooksecurefunc("Target_Spellbar_AdjustPosition", function(bar) B:PlaceTargetCastbar(bar:GetParent()) end)
end

-- The debuffs of the small frames, and the pet's mood, are placed by the game around its
-- own shorter bars. They follow the bars: the target of target's debuffs go past the end of
-- the bars, the pet's go below them, and the pet's mood sits past the end.
local SMALL_FRAMES = {TargetFrameToT = "beside", FocusFrameToT = "beside", PetFrame = "below"}
local SMALL_POWER_START = -3.5 -- where the power bar starts, from the health bar's end by the portrait

local function barEnds(name, frame)
    local health, power = findBars(name, frame)
    if name == "TargetFrameToT" then power = DragonflightUIToTManaBar or power end
    if not health then return end
    local past, height = 0, 7.5
    if power then
        local _, anchor, _, x = power:GetPoint(1)
        local start = anchor == health and x or SMALL_POWER_START
        past = math.max(0, start + (power:GetWidth() or 0) - (health:GetWidth() or 0))
        height = power:GetHeight() or height
    end
    return health, past, height
end

function B:PlaceSmallExtras(frame)
    local name = frame and frame:GetName()
    local place = SMALL_FRAMES[name or ""]
    if not place then return end
    local health, past, powerHeight = barEnds(name, frame)
    if not health then return end
    local debuff = _G[name .. "Debuff1"]
    if debuff then
        debuff:ClearAllPoints()
        if place == "beside" then debuff:SetPoint("TOPLEFT", health, "TOPRIGHT", past + 5, 3)
        else debuff:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 3.5, -(powerHeight + 5)) end
    end
    local mood = name == "PetFrame" and PetFrameHappiness
    if mood then
        mood:ClearAllPoints()
        mood:SetPoint("LEFT", health, "TOPRIGHT", past + 6, -((health:GetHeight() or 10) + powerHeight) / 2 - 2)
    end
end

local function resize(spec, rebuilt)
    if not S:IsReady() or InCombatLockdown() then return end
    local f = spec.frame
    local frame = _G[f]
    if not frame then return end
    local health, power = findBars(f, frame)
    power = _G[spec.power or ""] or power
    if not health or not health:GetWidth() or health:GetWidth() <= 0 then return end

    local entry = spec.entry
    local requested = false
    for _, key in ipairs(dimensionKeys) do
        if (S:Get("unit." .. spec.group .. "." .. key) or -1) > 0 then requested = true; break end
    end
    local scale = portraitScale(spec.group)
    if scale ~= 1 then requested = true end
    if not requested and not (entry and entry.active) then return end
    if not entry then
        entry = {hidden = {}, slices = {}, cells = {}, arts = {}, tinted = {}, revision = 0}
        spec.entry = entry
        frame:HookScript("OnShow", function() resize(spec) end)
    end
    -- A frame resized before it had a screen position gets its art measured once it has one.
    if entry.active and not entry.origin and not rebuilt and entry.portraitBase
        and frame:GetLeft() and frame:GetTop() and health:GetTop() then
        deactivate(entry, spec, frame, health)
    end
    if not entry.active or rebuilt then
        entry.health = capture(health)
        entry.power = power and capture(power)
        entry.primary = power
        if not entry.active then entry.insets = {frame:GetHitRectInsets()} end
        -- The portrait is captured before anything scales it; the ring slices and the
        -- scaled size both work from this baseline.
        local portrait = _G[spec.portrait or ""]
        entry.portraitMoved = nil
        entry.portraitBase = nil
        if portrait and portrait.GetCenter and portrait.GetWidth then
            local pl, pr, pt, pb = portrait:GetLeft(), portrait:GetRight(), portrait:GetTop(), portrait:GetBottom()
            local fl, fb = frame:GetLeft(), frame:GetBottom()
            if pl and pr and pt and pb and fl and fb then
                entry.portraitBase = {
                    left = pl, right = pr, top = pt, bottom = pb,
                    cx = (pl + pr) / 2 - fl, cy = (pt + pb) / 2 - fb,
                    layout = capture(portrait),
                }
            end
        end
        local name = _G[spec.name or ""]
        if name and name.GetNumPoints then
            entry.name = name
            if not entry.active or name:GetNumPoints() ~= 1 or select(2, name:GetPoint(1)) ~= health then
                entry.nameLayout = capture(name)
            end
        end
        local right = spec.side == "right"
        local hx, px = right and health:GetRight() or health:GetLeft(), nil
        if power then px = right and power:GetRight() or power:GetLeft() end
        entry.powerX = hx and px and px - hx or 0
        local bottom, top = health:GetBottom(), power and power:GetTop()
        entry.gap = bottom and top and math.max(-2, math.min(12, bottom - top)) or 2
        local widen = _G[spec.widen or ""]
        if widen and not entry.active then
            local width = widen:GetWidth()
            entry.widen = width and width > 0 and {region = widen, width = width} or nil
        end
        captureArt(entry, spec, frame, health)
    end
    if power ~= entry.primary then
        if entry.powerBacking then entry.powerBacking:Hide(); entry.powerBacking = nil end
        entry.primary, entry.power = power, power and capture(power)
    end
    local hw, hh, pw, ph = B:LinkedDimensions(spec.group, entry.health.width, entry.health.height,
        entry.power and entry.power.width, entry.power and entry.power.height)
    if not entry.portraitBase then scale = 1 end
    entry.scale = scale
    local custom = hw ~= entry.health.width or hh ~= entry.health.height
        or power and entry.power and (pw ~= entry.power.width or ph ~= entry.power.height)
        or scale ~= 1
    if not custom then
        if entry.active then deactivate(entry, spec, frame, health) end
        return
    end

    local base = entry.portraitBase
    local portraitRegion = base and _G[spec.portrait]
    if portraitRegion and scale ~= 1 then
        portraitRegion:ClearAllPoints()
        portraitRegion:SetPoint("CENTER", frame, "BOTTOMLEFT", base.cx, base.cy)
        portraitRegion:SetSize((base.right - base.left) * scale, (base.top - base.bottom) * scale)
        entry.portraitMoved = true
    elseif portraitRegion and entry.portraitMoved then
        restore(portraitRegion, base.layout)
        entry.portraitMoved = nil
    end
    entry.metrics = barMetrics(entry, spec, power, hw, hh, pw, ph, scale)
    enableArt(entry, spec, frame, health, power)
    health:ClearAllPoints()
    local first = entry.health.points[1]
    if first then health:SetPoint(unpack(first))
    else health:SetPoint("TOPLEFT", frame, "TOPLEFT") end
    health:SetSize(hw, hh)
    local own = ownArt(spec)
    if power and entry.power then
        local right = spec.side == "right"
        -- Redrawn art may ask the power bar not to reach as far under the portrait.
        local inset = own and own:PowerInset(hw, hh, pw, ph, scale) or 0
        power:ClearAllPoints()
        power:SetPoint(right and "TOPRIGHT" or "TOPLEFT", health,
            right and "BOTTOMRIGHT" or "BOTTOMLEFT", entry.powerX + (right and -inset or inset), -entry.gap)
        power:SetSize(pw - inset, ph)
    end
    if entry.name then
        entry.name:ClearAllPoints()
        entry.name:SetPoint("BOTTOMLEFT", health, "TOPLEFT", 0, 1)
        -- The pet's level sits at the far end of its name strip.
        entry.name:SetWidth(spec.nameRoom and math.max(30, hw - spec.nameRoom) or hw)
    end
    -- Names grow with the bar, so a longer frame shows more of them.
    if entry.widen then entry.widen.region:SetWidth(math.max(30, entry.widen.width + hw - entry.health.width)) end
    local extraW = math.max(0, hw - entry.health.width, entry.power and pw - entry.power.width or 0)
    if base and scale > 1 then extraW = extraW + (base.right - base.left) * (scale - 1) / 2 end
    local extraH = math.max(0, hh - entry.health.height) + math.max(0, entry.power and ph - entry.power.height or 0)
    local left, right, top, bottom = unpack(entry.insets)
    if spec.side == "right" then left = left - extraW else right = right - extraW end
    frame:SetHitRectInsets(left, right, top - extraH / 2, bottom - extraH)
    entry.active = true
    entry.revision = entry.revision + 1
    if own then
        own:Apply(hw, hh, entry.power and pw, entry.power and ph, scale)
    end
    B:PlaceTargetAuras(frame)
    B:PlaceSmallExtras(frame)
end

-- Stretches another art layer (the combat glow) along with a resized frame. source must
-- sit where it belongs on the stock frame. Returns the pieces to colour and show, or
-- nothing while the frame is at stock size. The second value changes on every resize.
function B:ResizedArt(frameName, source)
    local spec
    for _, candidate in ipairs(layouts) do
        if candidate.frame == frameName then spec = candidate; break end
    end
    local entry, frame = spec and spec.entry, _G[frameName]
    if not entry or not entry.active or not entry.metrics or not frame then return end
    entry.arts[source] = entry.arts[source] or artRect(entry, frame, source)
    if not entry.arts[source] then return end
    local health = findBars(frameName, frame)
    local portrait = _G[spec.portrait or ""] or frame.portrait
    local right = spec.side == "right"
    local ring = addEdge(entry, source, portrait, right)
    if not ring or not health then return end
    local pool = addCells(entry, source, health, right)
    local pieces = {ring}
    for i = 1, pool.used do pieces[#pieces + 1] = pool[i] end
    return pieces, entry.revision
end

function B:ResizeRevision(frameName)
    for _, spec in ipairs(layouts) do
        if spec.frame == frameName then
            local entry = spec.entry
            if entry and entry.active and entry.metrics then return entry.revision end
            return
        end
    end
end

local function refresh()
    for _, spec in ipairs(layouts) do resize(spec) end
    -- At stock size too, where nothing else moves them off the longer bars.
    if S:IsReady() and not InCombatLockdown() then
        for name in pairs(SMALL_FRAMES) do B:PlaceSmallExtras(_G[name]) end
    end
    if addon.RefreshUnitValues then addon.RefreshUnitValues() end
end

for _, group in ipairs({"player", "target", "targettarget", "focus", "focustarget", "pet", "boss", "arena"}) do
    B:Register(group, "Unit Frames", refresh)
end
for _, group in ipairs({"player", "target", "targettarget", "focus", "focustarget", "pet"}) do
    S:Register({
        id = "unit." .. group .. ".portraitScale", name = "Portrait size", category = "Unit Frames",
        group = "Portrait", type = "slider", default = 100, min = 50, max = 200, step = 5, protected = true,
        desc = "Percent of the normal portrait size. The ring around it scales too.",
        keywords = group .. " portrait scale size bigger smaller",
        validate = function(n)
            if type(n) ~= "number" or n ~= n or math.abs(n) == math.huge then return end
            return math.max(50, math.min(200, math.floor(n / 5 + .5) * 5))
        end,
        apply = refresh,
    })
end

local lib = LibStub and LibStub("AceAddon-3.0", true)
local dragonflight = lib and lib:GetAddon("DragonflightUI", true)
local unitframe = dragonflight and dragonflight:GetModule("Unitframe", true)
if unitframe then
    for _, spec in ipairs(layouts) do
        local method = spec.method
        if method and unitframe[method] then hooksecurefunc(unitframe, method, function() resize(spec, true) end) end
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "UNIT_TARGET", "UNIT_PET", "PLAYER_REGEN_ENABLED", "ADDON_LOADED"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "ADDON_LOADED" and unit ~= "DrakeishUI" and unit ~= "Blizzard_ArenaUI" then return end
    if event == "UNIT_TARGET" and unit ~= "target" and unit ~= "focus" then return end
    if event == "UNIT_PET" and unit ~= "player" then return end
    refresh()
end)
