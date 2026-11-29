-- The player, target and focus frames drawn from separate parts, so that each resizes
-- on its own: the ring scales with the portrait and stays round, and the bar borders
-- grow with the bars and tuck under it. The textures are made by
-- tools/drakeishui-art/frame_parts.py in the client source, and the numbers below must
-- match that script.
--
-- Positions are given as d, the distance along a bar from the health bar's portrait-side
-- edge (growing away from the portrait), and y, upwards from the health bar's top. That
-- makes the same code work with the portrait on either side.
local _, addon = ...
local B = addon.UnitBarSizes
local frames = {}
addon.FrameArt = frames

local ASSETS = "Interface\\AddOns\\DrakeishUI\\assets\\"

-- The bar box on its texture: interface units on the stock 198x71 player art. Target and
-- focus use the same box, mirrored.
local LINE_TOP, LINE_MID, LINE_BOTTOM, LINE_RIGHT = 25.5, 46.5, 57.5, 192.5
local BOX = {width = 200, height = 72, u = 400 / 512, v = 144 / 256}
local HEALTH_LEFT = 67                               -- the health bar's left edge on the art
local STRIP_RISE = LINE_TOP - 12.5                    -- the name strip's height above health
-- The bars the box was drawn around.
local ART = {hw = 125, hh = 20, pw = 125, ph = 8, gap = 2.5, mid = 1, foot = 1.5}

local RING_SIZE, RING_UV = 76, 152 / 256
local PORTRAIT_RADIUS = 28
-- Half the width of the mirrored near end, in units either side of its edge.
local END_REACH = 3.5
local LEVEL = .75                                    -- bar ends closer than this are level
local MAX_CELLS = 40

-- ringBox: the ring texture's top left from the ring's centre, and ringDx, ringDy: that
-- centre from the portrait's, both on screen at stock portrait size. gap and foot: from
-- the health bar down to the power bar, and from there to the bottom border. start: where
-- the power bar begins (below zero, it runs further under the portrait than health).
local PLAYER = {
    frame = "PlayerFrame", side = "left", health = "PlayerFrameHealthBar", portrait = "PlayerPortrait",
    art = "DragonflightUIPlayerFrame", deco = "DragonflightUIPlayerFrameDeco", method = "ChangePlayerframe",
    ring = "UnitFrameRing", ringBox = {-36.75, 36.6}, ringOuter = 31.35, ringDx = -1.25, ringDy = .9,
    square = true, stock = {hw = 125, hh = 20, pw = 125, ph = 8}, gap = 2.5, foot = 1.5, start = 0,
}

-- Target and focus: a round ring on the right.
local function mirrored(name, method)
    return {
        frame = name, side = "right", health = name .. "HealthBar", portrait = name .. "Portrait",
        art = "DragonflightUI" .. name, method = method,
        dragon = "DragonflightUI" .. name .. "PortraitExtra", textFrame = name .. "TextureFrame",
        ring = "TargetFrameRing", ringBox = {-38, 38}, ringOuter = 30.1, ringDx = -.85, ringDy = .65,
        underPortrait = true,
        stock = {hw = 125, hh = 20, pw = 132, ph = 9}, gap = 2, foot = 1, start = -7.5,
    }
end

-- The ring's centre and radius for the current sizes. A larger portrait pushes the
-- health bar further from its centre.
local function geometry(spec, m)
    local s = m.scale
    local outward = spec.side == "left" and spec.ringDx or -spec.ringDx
    return -(PORTRAIT_RADIUS * s + 1) + outward * s, -m.hh / 2 + spec.ringDy * s, spec.ringOuter * s
end

-- The d where the ring ends at height y, or nil above and below it.
local function ringEdge(spec, m, y)
    local ringD, ringY, radius = geometry(spec, m)
    local dy = ringY - y
    if math.abs(dy) > radius then return end
    if dy < 0 or not spec.square then return ringD + math.sqrt(radius * radius - dy * dy) end
    return ringD + radius -- the player ring's lower quarter is square
end

local function lineHeights(m)
    return {0, -(m.hh + ART.mid), -(m.hh + ART.gap + m.ph + ART.foot)}
end

-- Whether the box shows past the ring at the top and at the bottom, so that those
-- corners need an end of their own. At stock size the ring covers both.
local function findOpenSides(spec, m)
    local _, ringY, radius = geometry(spec, m)
    local bottomLine = lineHeights(m)[3]
    local edge = ringEdge(spec, m, 0)
    local top = not edge or edge < -1.5
    local bottom
    if spec.square then
        bottom = bottomLine < ringY - radius + 1.5
    else
        edge = ringEdge(spec, m, bottomLine)
        bottom = not edge or edge < spec.start - 1.5
    end
    return top, bottom
end

local function openSides(spec, m)
    local _, ringY = geometry(spec, m)
    return m.openTop, m.openBottom, ringY, lineHeights(m)[3]
end

-- How far above or below its centre a round ring still covers an end standing at d, or
-- nil if it never reaches that far.
local function covered(spec, m, d)
    local ringD, _, radius = geometry(spec, m)
    local across = d + 1 - ringD
    if across >= radius then return end
    return math.sqrt(radius * radius - math.max(0, across) ^ 2)
end

-- The upright parts of the near end, top first: heights {from, to} at d = e.
local function closedRanges(spec, m)
    local top, bottom, ringY, bottomLine = openSides(spec, m)
    local ranges = {}
    -- A square corner hides the whole upright up to the ring's centre. A round ring
    -- hides it only where it reaches past the end, and from there on it must stop.
    local topReach, bottomReach
    if not spec.square then topReach, bottomReach = covered(spec, m, 0), covered(spec, m, m.start) end
    if top and bottom and m.start == 0 and not topReach then
        ranges[1] = {1.5, bottomLine - 4.5, e = 0, top = true, bottom = true}
    else
        if top then
            local to = ringY + (topReach or 0)
            ranges[#ranges + 1] = {1.5, math.min(to, -4.5), e = 0, top = true}
        end
        if bottom then
            local from = ringY - (bottomReach or 0)
            ranges[#ranges + 1] = {math.max(from, bottomLine + 4.5), bottomLine - 4.5, e = m.start, bottom = true}
        end
    end
    return ranges
end

-- Where a border line should start: at the near end's corner or side, else under the ring.
local function lineStart(spec, m, index, y)
    local top, bottom = openSides(spec, m)
    if index == 1 and top then return END_REACH end
    if index == 3 and bottom then return m.start + END_REACH end
    if index == 2 then
        for _, range in ipairs(closedRanges(spec, m)) do
            if y < range[1] and y > range[2] then return range.e end
        end
    end
    local edge = ringEdge(spec, m, y)
    if not edge then return m.start - 1 end
    return math.min(-.5, edge - .8 * m.scale)
end

-- A cell's texture coordinates at its d0 and d1 ends. They run the other way on screen
-- with the portrait on the right.
local function coordinateKeys(spec)
    if spec.side == "right" then return "u1", "u0" end
    return "u0", "u1"
end

local function copy(cell)
    local result = {}
    for key, value in pairs(cell) do result[key] = value end
    return result
end

-- The part of a cell beyond d = start.
local function trimNear(spec, cell, start)
    if start <= cell.d0 then return cell end
    if start >= cell.d1 then return end
    local near, far = coordinateKeys(spec)
    local result = copy(cell)
    result.d0 = start
    result[near] = cell[near] + (cell[far] - cell[near]) * (start - cell.d0) / (cell.d1 - cell.d0)
    return result
end

-- Splits a cell at height y into the part above and the part below.
local function split(cell, y)
    if y >= cell.y0 then return nil, cell end
    if y <= cell.y1 then return cell, nil end
    local v = cell.v0 + (cell.v1 - cell.v0) * (cell.y0 - y) / (cell.y0 - cell.y1)
    local above, below = copy(cell), copy(cell)
    above.y1, above.v1 = y, v
    below.y0, below.v0 = y, v
    return above, below
end

-- The box art's rectangle from the health bar's top corner on the portrait side, in
-- screen units. Mirrored art has its texture coordinates swapped.
local function boxArt(spec)
    local art = {top = LINE_TOP, bottom = LINE_TOP - BOX.height, v0 = 0, v1 = BOX.v}
    if spec.side == "right" then
        art.left, art.right, art.u0, art.u1 = HEALTH_LEFT - BOX.width, HEALTH_LEFT, BOX.u, 0
    else
        art.left, art.right, art.u0, art.u1 = -HEALTH_LEFT, BOX.width - HEALTH_LEFT, 0, BOX.u
    end
    return art
end

local function boxCells(spec, m)
    local ringD = geometry(spec, m)
    return B:SliceCells(boxArt(spec), {
        side = spec.side, cut = ringD, gap = ART.gap, pstart = 0, mid = ART.mid, foot = ART.foot,
        base = {hw = ART.hw, hh = ART.hh, pw = ART.pw, ph = ART.ph},
        now = {hw = m.hw, hh = m.hh, pw = m.pw, ph = m.ph},
    })
end

-- A piece of the box art's far end, mirrored to stand at the near end d = e. Source
-- heights are measured down from the top of the art.
local function nearEndCell(spec, e, y0, y1, sourceTop, sourceBottom)
    local near, far = coordinateKeys(spec)
    local function across(x) return x / BOX.width * BOX.u end
    -- d = e - 0.5 shows the art's metal line, as far outside the bar as at the far end.
    local cell = {
        d0 = e - END_REACH, d1 = e + END_REACH, y0 = y0, y1 = y1,
        v0 = sourceTop / BOX.height * BOX.v, v1 = sourceBottom / BOX.height * BOX.v,
    }
    cell[near] = across(LINE_RIGHT - .5 + END_REACH)
    cell[far] = across(LINE_RIGHT - .5 - END_REACH)
    return cell
end

-- The box's near end, cut from the art's far end and mirrored: bevelled corners joined
-- by an upright side that runs up beside the portrait, under the ring.
local function endCells(spec, m)
    local _, _, _, bottomLine = openSides(spec, m)
    local cells = {}
    local function add(e, y0, y1, sourceTop, sourceBottom)
        if y0 - y1 < .01 then return end
        cells[#cells + 1] = nearEndCell(spec, e, y0, y1, sourceTop, sourceBottom)
    end
    for _, range in ipairs(closedRanges(spec, m)) do
        local from, to, e = range[1], range[2], range.e
        if range.top then
            add(e, 1.5, -4.5, LINE_TOP - 1.5, LINE_TOP + 4.5)
            from = -4.5
        end
        local upright = range.bottom and bottomLine + 4.5 or to
        -- These source rows hold only the upright edge, so they can stretch.
        add(e, from, upright, LINE_MID - 11, LINE_MID - 5)
        if range.bottom then
            add(e, math.min(from, bottomLine + 4.5), to, LINE_BOTTOM - 4.5, LINE_BOTTOM + 4.5)
        end
    end
    return cells
end

-- Borders and their glow: each line starts at the ring or at the near end.
local function lineCells(spec, m)
    local heights, result = lineHeights(m), {}
    for _, cell in ipairs(boxCells(spec, m)) do
        if cell.d0 < END_REACH then
            local start = -1
            for index, y in ipairs(heights) do
                if y > cell.y1 - 1 and y < cell.y0 + 1 then start = lineStart(spec, m, index, y); break end
            end
            cell = trimNear(spec, cell, start)
        end
        if cell then result[#result + 1] = cell end
    end
    for _, cell in ipairs(endCells(spec, m)) do result[#result + 1] = cell end
    return result
end

-- The backing goes under the portrait. Where the box has its own near end the backing
-- takes that shape, and whatever would hang outside the ring is trimmed.
local function shadowCells(spec, m)
    local _, openBottom, ringY, bottomLine = openSides(spec, m)
    local _, _, radius = geometry(spec, m)
    local art = boxArt(spec)
    local result = boxCells(spec, m)
    -- Passes each cell's part between two heights through trimNear.
    local function trimRange(from, to, start)
        local out = {}
        for _, cell in ipairs(result) do
            if cell.d0 >= start then out[#out + 1] = cell
            else
                local above, rest = split(cell, from)
                local middle, below
                if rest then middle, below = split(rest, to) end
                if above then out[#out + 1] = above end
                if middle then
                    middle = trimNear(spec, middle, start)
                    if middle then out[#out + 1] = middle end
                end
                if below then out[#out + 1] = below end
            end
        end
        result = out
    end
    -- The name strip above the top border is dealt with below.
    for _, range in ipairs(closedRanges(spec, m)) do
        trimRange(math.min(range[1], 0), range[2], range.e + END_REACH)
    end
    -- Below the box.
    if spec.square then
        trimRange(ringY - radius + 1.5, art.bottom - 1000, -2.5)
    elseif openBottom then
        trimRange(bottomLine - 4.5, art.bottom - 1000, m.start - 2.5)
    else
        trimRange(bottomLine - 1.4, art.bottom - 1000, lineStart(spec, m, 3, bottomLine))
    end
    for _, cell in ipairs(endCells(spec, m)) do
        -- Above the top border the name strip supplies the backing.
        local _, below = split(cell, 0)
        if below then result[#result + 1] = below end
    end
    -- The strip behind the name runs into the ring if the ring is tall enough to meet
    -- all of it. If not, it ends the way it does at the far end.
    if ringY + radius < STRIP_RISE then
        trimRange(art.top + 1000, 0, END_REACH)
        result[#result + 1] = nearEndCell(spec, 0, art.top, 0, 0, LINE_TOP)
    end
    return result
end

-- The sizes in the terms of the box art: pw becomes the d where the power bar ends, ph is
-- adjusted so the bottom border lands in the right place, and start is the power bar's d.
local function metrics(spec, hw, hh, pw, ph, scale)
    local m = {
        hw = hw, hh = hh, scale = scale, start = spec.start,
        ph = ph + spec.gap + spec.foot - ART.gap - ART.foot,
    }
    m.pw = spec.start + pw
    if spec.start ~= 0 and math.abs(m.pw - hw) < LEVEL then m.pw = hw end
    m.openTop, m.openBottom = findOpenSides(spec, m)
    -- With both ends in the open the bars start level, for one straight side.
    if spec.start < 0 and m.openTop and m.openBottom then m.start = 0 end
    return m
end

local function stockMetrics(spec, hw, hh, pw, ph, scale)
    local stock = spec.stock
    return metrics(spec, hw or stock.hw, hh or stock.hh, pw or stock.pw, ph or stock.ph, scale or 1)
end

local function placeRing(spec, texture, m)
    local s = m.scale
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", _G[spec.portrait], "CENTER",
        (spec.ringBox[1] + spec.ringDx) * s, (spec.ringBox[2] + spec.ringDy) * s)
    texture:SetSize(RING_SIZE * s, RING_SIZE * s)
end

local function place(spec, pool, cells, health, path)
    assert(#cells <= #pool, "not enough frame art textures")
    B:PlaceCells(pool, cells, health, "OVERLAY", path, health, spec.side)
    for i = 1, pool.used do pool[i]:Show() end
end

local function reserve(parent, layer, count)
    local pool = {}
    for i = 1, count do
        pool[i] = parent:CreateTexture(nil, layer)
        pool[i]:Hide()
    end
    return pool
end

-- The elite and rare dragon wraps the ring. It moves to the frame that holds the icons,
-- which is above the ring, and grows with the portrait. Names stay above it.
local function adoptDragon(spec)
    local dragon, holder = _G[spec.dragon or ""], _G[spec.textFrame or ""]
    if not (dragon and holder) then return end
    dragon:SetParent(holder)
    dragon:SetDrawLayer("BACKGROUND")
    local portrait = _G[spec.portrait]
    local scale, base = 1, nil
    local function read()
        local _, _, _, x, y = dragon:GetPoint(1)
        base = {dragon:GetWidth(), dragon:GetHeight(), x or 0, y or 0}
    end
    local function apply(factor)
        scale = factor
        dragon:SetSize(base[1] * scale, base[2] * scale)
        dragon:SetPoint("CENTER", portrait, "CENTER", base[3] * scale, base[4] * scale)
    end
    read()
    local style = dragon.UpdateStyle
    if style then
        -- The style code sets stock sizes, so give it those and scale what it leaves.
        dragon.UpdateStyle = function(...)
            local factor = scale
            apply(1)
            style(...)
            read()
            apply(factor)
        end
    end
    return apply
end

-- The game's target bar images have a slanted dark end painted on, made to sit under the
-- fixed frame art. A bar stretches its image, so a longer bar shows it. The player's
-- images have square ends.
local SHAPED, SQUARE = "Target%-PortraitOn%-Bar%-", "Player-PortraitOn-Bar-"
local function squareFill(texture)
    local function swap(self, path)
        if type(path) == "string" and path:find(SHAPED) then self:SetTexture((path:gsub(SHAPED, SQUARE))) end
    end
    hooksecurefunc(texture, "SetTexture", swap)
    swap(texture, texture:GetTexture())
end

-- With square ends the bars run under the portrait, whose round edge trims them along
-- the curve of the ring. Frames of one level draw layer by layer, so a fill one layer
-- below the portrait is covered by it, and by the 3D model drawn in the portrait's layer.
local function runUnderPortrait(art)
    local spec = art.spec
    local frame = _G[spec.frame]
    for _, name in ipairs({spec.health, spec.frame .. "ManaBar"}) do
        local bar = _G[name]
        local fill = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
        if fill then
            if bar:GetFrameLevel() ~= frame:GetFrameLevel() then bar:SetFrameLevel(frame:GetFrameLevel()) end
            fill:SetDrawLayer("BORDER")
            art.fills = art.fills or {}
            if not art.fills[fill] then
                art.fills[fill] = true
                squareFill(fill)
            end
        end
    end
end

local Art = {}
Art.__index = Art

-- Creates the textures. Returns false, leaving the stock art alone, if the frame is not
-- there yet or the new files cannot be loaded (added while the game was running).
function Art:Install()
    if self.parts then return true end
    if self.unavailable then return false end
    local spec = self.spec
    local frame, health = _G[spec.frame], _G[spec.health]
    local back, border = _G[spec.art .. "Background"], _G[spec.art .. "Border"]
    if not (frame and health and _G[spec.portrait] and back and border) then return false end
    local probe = frame:CreateTexture(nil, "BACKGROUND")
    probe:SetTexture(ASSETS .. spec.ring)
    probe:Hide()
    if not probe:GetTexture() then
        self.unavailable = true
        return false
    end
    -- Within one layer the newest texture is on top, so create them from the bottom up:
    -- borders, border glow, ring, ring glow. The health bar keeps them above the portrait.
    local made = {back = back, border = border}
    made.shadow = reserve(frame, "BACKGROUND", MAX_CELLS)
    made.lines = reserve(health, "OVERLAY", MAX_CELLS)
    made.lineGlow = reserve(health, "OVERLAY", MAX_CELLS)
    for _, texture in ipairs(made.lineGlow) do texture:SetBlendMode("ADD") end
    made.ring = health:CreateTexture(nil, "OVERLAY")
    made.ring:SetTexture(ASSETS .. spec.ring)
    made.ring:SetTexCoord(0, RING_UV, 0, RING_UV)
    made.ringGlow = health:CreateTexture(nil, "OVERLAY")
    made.ringGlow:SetTexture(ASSETS .. spec.ring .. "Glow")
    made.ringGlow:SetTexCoord(0, RING_UV, 0, RING_UV)
    made.ringGlow:SetBlendMode("ADD")
    made.ringGlow:Hide()
    made.dragon = adoptDragon(spec)
    self.parts = made
    return true
end

function Art:Draw()
    local spec, parts, m = self.spec, self.parts, self.current
    local health = _G[spec.health]
    -- Hidden rather than made transparent: the combat tint sets their alpha again.
    parts.back:Hide()
    parts.border:Hide()
    local deco = _G[spec.deco or ""]
    if deco then deco:SetAlpha(0) end
    if spec.underPortrait then runUnderPortrait(self) end
    place(spec, parts.shadow, shadowCells(spec, m), health, ASSETS .. "UnitFrameShadow")
    place(spec, parts.lines, lineCells(spec, m), health, ASSETS .. "UnitFrameLines")
    placeRing(spec, parts.ring, m)
    parts.ring:Show()
    if parts.dragon then parts.dragon(m.scale) end
end

function Art:Active()
    if self.parts then return true end
    if not self:Install() then return false end
    self:Draw()
    return true
end

-- How much of the power bar's reach under the portrait to give up at these sizes.
function Art:PowerInset(hw, hh, pw, ph, scale)
    return stockMetrics(self.spec, hw, hh, pw, ph, scale).start - self.spec.start
end

-- Called with the bar sizes and portrait scale now in effect. pw is the power width
-- before PowerInset is taken off it.
function Art:Apply(hw, hh, pw, ph, scale)
    if not self:Active() then return end
    self.current = stockMetrics(self.spec, hw, hh, pw, ph, scale)
    self.revision = self.revision + 1
    self:Draw()
end

-- Re-applies the art after the stock layout code has run again.
function Art:Refresh()
    if self:Active() then self:Draw() end
end

-- The textures of the combat glow at the current size, hidden; the caller colours and
-- shows them. The second value changes whenever the size does.
function Art:GlowPieces()
    if not self:Active() then return end
    if self.glowRevision ~= self.revision then
        local spec, parts = self.spec, self.parts
        place(spec, parts.lineGlow, lineCells(spec, self.current), _G[spec.health], ASSETS .. "UnitFrameLineGlow")
        placeRing(spec, parts.ringGlow, self.current)
        local pieces = {parts.ringGlow}
        for i = 1, parts.lineGlow.used do pieces[#pieces + 1] = parts.lineGlow[i] end
        for _, texture in ipairs(pieces) do texture:Hide() end
        self.glowRevision, self.glow = self.revision, pieces
    end
    return self.glow, self.revision
end

local lib = LibStub and LibStub("AceAddon-3.0", true)
local dragonflight = lib and lib:GetAddon("DragonflightUI", true)
local unitframe = dragonflight and dragonflight:GetModule("Unitframe", true)

local list = {PLAYER, mirrored("TargetFrame", "ChangeTargetFrame"), mirrored("FocusFrame", "ChangeFocusFrame")}
for _, spec in ipairs(list) do
    local art = setmetatable({spec = spec, revision = 0, current = stockMetrics(spec)}, Art)
    frames[spec.frame] = art
    if unitframe and unitframe[spec.method] then
        hooksecurefunc(unitframe, spec.method, function() art:Refresh() end)
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"ADDON_LOADED", "PLAYER_ENTERING_WORLD"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name ~= "DrakeishUI" then return end
    for _, spec in ipairs(list) do frames[spec.frame]:Active() end
end)
