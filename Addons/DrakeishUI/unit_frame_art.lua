-- The player frame drawn from separate parts, so that each resizes on its own: the ring
-- scales with the portrait and stays round, and the bar borders grow with the bars and
-- tuck under it. The textures are made by tools/drakeishui-art/frame_parts.py in the
-- client source, and the numbers below must match that script.
local _, addon = ...
local B = addon.UnitBarSizes
local F = {revision = 0}
addon.FrameArt = F

local ASSETS = "Interface\\AddOns\\DrakeishUI\\assets\\"

-- Interface units on the stock 198x71 art.
local CX, CY, OUTER = 36.75, 34.6, 31.35            -- ring centre and outer radius
local LINE_TOP, LINE_MID, LINE_BOTTOM, LINE_RIGHT = 25.5, 46.5, 57.5, 192.5
local RING = {left = 0, top = -2, width = 76, height = 76, u = 152 / 256, v = 152 / 256}
local BOX = {width = 200, height = 72, u = 400 / 512, v = 144 / 256}
local HEALTH_LEFT = 67                               -- the health bar's left edge on the art
local STOCK = {hw = 125, hh = 20, pw = 125, ph = 8, gap = 2.5}
-- The ring's centre relative to the portrait's, at stock portrait size.
local RING_DX, RING_DY = -1.25, .9
local PORTRAIT_RADIUS = 28

-- The box art measured from the health bar's top left corner.
local BOX_ART = {
    left = -HEALTH_LEFT, right = BOX.width - HEALTH_LEFT, top = LINE_TOP, bottom = LINE_TOP - BOX.height,
    u0 = 0, u1 = BOX.u, v0 = 0, v1 = BOX.v,
}

local MAX_CELLS = 40
local parts

-- The ring's centre and radius for the current sizes, from the health bar's top left
-- corner with y upwards. A larger portrait pushes the health bar further from its centre.
local function geometry(m)
    local s = m.scale
    local ringX = -(PORTRAIT_RADIUS * s + 1) + RING_DX * s
    local ringY = -m.hh / 2 + RING_DY * s
    return ringX, ringY, OUTER * s
end

-- Half the width of the mirrored left end, in units either side of the health bar's edge.
local END_REACH = 3.5

-- The ring's right edge at height y, from the health bar's left, or nil above and below it.
local function ringEdge(m, y)
    local ringX, ringY, radius = geometry(m)
    local dy = ringY - y
    if math.abs(dy) > radius then return end
    if dy < 0 then return ringX + math.sqrt(radius * radius - dy * dy) end
    return ringX + radius -- the lower right quarter is square
end

local function lineHeights(m)
    return {0, -(m.hh + 1), -(m.hh + STOCK.gap + m.ph + 1.5)}
end

-- Where the box shows left of the ring and so needs its own left border: the heights
-- it spans, top first. At stock size the ring covers all of it and there are none.
local function openSides(m)
    local _, ringY, radius = geometry(m)
    local bottomLine = lineHeights(m)[3]
    local edge = ringEdge(m, 0)
    local top = not edge or edge < -1.5
    local bottom = bottomLine < ringY - radius + 1.5
    return top, bottom, ringY, bottomLine
end

-- The heights covered by the left border, as {from, to} pairs with from above to.
local function closedRanges(m)
    local top, bottom, ringY, bottomLine = openSides(m)
    local ranges = {}
    if top and bottom then ranges[1] = {1.5, bottomLine - 4.5}
    else
        if top then ranges[#ranges + 1] = {1.5, math.min(ringY, -4.5)} end
        if bottom then ranges[#ranges + 1] = {math.max(ringY, bottomLine + 4.5), bottomLine - 4.5} end
    end
    return ranges
end

-- Where a border line should start: at the left border's corner or side, else under the ring.
local function lineStart(m, index, y)
    local top, bottom = openSides(m)
    if index == 1 and top or index == 3 and bottom then return END_REACH end
    if index == 2 then
        for _, range in ipairs(closedRanges(m)) do
            if y < range[1] and y > range[2] then return 0 end
        end
    end
    local edge = ringEdge(m, y)
    if not edge then return -1 end
    return math.min(-.5, edge - .8 * m.scale)
end

-- The part of a cell right of d = start.
local function trimLeft(cell, start)
    if start <= cell.d0 then return cell end
    if start >= cell.d1 then return end
    local u = cell.u0 + (cell.u1 - cell.u0) * (start - cell.d0) / (cell.d1 - cell.d0)
    return {d0 = start, d1 = cell.d1, y0 = cell.y0, y1 = cell.y1, u0 = u, u1 = cell.u1, v0 = cell.v0, v1 = cell.v1}
end

-- Splits a cell at height y into the part above and the part below.
local function split(cell, y)
    if y >= cell.y0 then return nil, cell end
    if y <= cell.y1 then return cell, nil end
    local v = cell.v0 + (cell.v1 - cell.v0) * (cell.y0 - y) / (cell.y0 - cell.y1)
    return {d0 = cell.d0, d1 = cell.d1, y0 = cell.y0, y1 = y, u0 = cell.u0, u1 = cell.u1, v0 = cell.v0, v1 = v},
        {d0 = cell.d0, d1 = cell.d1, y0 = y, y1 = cell.y1, u0 = cell.u0, u1 = cell.u1, v0 = v, v1 = cell.v1}
end

local function boxCells(m)
    local ringX = geometry(m)
    return B:SliceCells(BOX_ART, {
        side = "left", cut = ringX, gap = STOCK.gap, pstart = 0, mid = 1, foot = 1.5,
        base = {hw = STOCK.hw, hh = STOCK.hh, pw = STOCK.pw, ph = STOCK.ph},
        now = {hw = m.hw, hh = m.hh, pw = m.pw, ph = m.ph},
    })
end

-- The box's left end, cut from the art's right end and mirrored: bevelled corners joined
-- by an upright side that runs up beside the portrait, under the ring.
local function endCells(m)
    local top, bottom, _, bottomLine = openSides(m)
    local cells = {}
    local function add(y0, y1, sourceTop, sourceBottom)
        if y0 - y1 < .01 then return end
        -- d = -0.5 shows the art's metal line, as far outside the bar as on the right.
        cells[#cells + 1] = {
            d0 = -END_REACH, d1 = END_REACH, y0 = y0, y1 = y1,
            u0 = (LINE_RIGHT - .5 + END_REACH) / BOX.width * BOX.u,
            u1 = (LINE_RIGHT - .5 - END_REACH) / BOX.width * BOX.u,
            v0 = sourceTop / BOX.height * BOX.v, v1 = sourceBottom / BOX.height * BOX.v,
        }
    end
    for _, range in ipairs(closedRanges(m)) do
        local from, to = range[1], range[2]
        if top and from == 1.5 then
            add(1.5, -4.5, LINE_TOP - 1.5, LINE_TOP + 4.5)
            from = -4.5
        end
        local corner = bottom and to == bottomLine - 4.5
        local upright = corner and bottomLine + 4.5 or to
        -- These source rows hold only the upright edge, so they can stretch.
        add(from, upright, LINE_MID - 11, LINE_MID - 5)
        if corner then add(math.min(from, bottomLine + 4.5), to, LINE_BOTTOM - 4.5, LINE_BOTTOM + 4.5) end
    end
    return cells
end

-- Borders and their glow: each line starts at the ring or at the left border.
function F:LineCells(m)
    local heights, result = lineHeights(m), {}
    for _, cell in ipairs(boxCells(m)) do
        if cell.d0 < END_REACH then
            local start = -1
            for index, y in ipairs(heights) do
                if y > cell.y1 - 1 and y < cell.y0 + 1 then start = lineStart(m, index, y); break end
            end
            cell = trimLeft(cell, start)
        end
        if cell then result[#result + 1] = cell end
    end
    for _, cell in ipairs(endCells(m)) do result[#result + 1] = cell end
    return result
end

-- The backing goes under the portrait. Where the box has its own left end the backing
-- takes that shape, and whatever would hang below the ring is trimmed.
function F:ShadowCells(m)
    local _, ringY, radius = geometry(m)
    local result = boxCells(m)
    -- Passes each cell's part between two heights through trimLeft.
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
                    middle = trimLeft(middle, start)
                    if middle then out[#out + 1] = middle end
                end
                if below then out[#out + 1] = below end
            end
        end
        result = out
    end
    local ranges = closedRanges(m)
    for _, range in ipairs(ranges) do trimRange(range[1], range[2], END_REACH) end
    trimRange(ringY - radius + 1.5, BOX_ART.bottom - 1000, -2.5)
    -- Likewise the strip behind the name: with a left end of its own it starts there, and
    -- otherwise it stops where it would stand higher than the ring.
    local openTop = openSides(m)
    trimRange(BOX_ART.top + 1000, openTop and 1.5 or math.max(1.5, ringY + radius - 1.5), -2.5)
    for _, cell in ipairs(endCells(m)) do
        -- The name strip above the top line is already drawn by the box.
        local _, below = split(cell, 0)
        if below then result[#result + 1] = below end
    end
    return result
end

local function placeRing(texture, m)
    local s = m.scale
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", PlayerPortrait, "CENTER",
        (RING.left - CX + RING_DX) * s, (CY - RING.top + RING_DY) * s)
    texture:SetSize(RING.width * s, RING.height * s)
end

local function place(pool, cells, health, path)
    assert(#cells <= #pool, "not enough frame art textures")
    B:PlaceCells(pool, cells, health, "OVERLAY", path, health, "left")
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

-- Creates the textures. Returns false, leaving the stock art alone, if the frame is not
-- there yet or the new files cannot be loaded (added while the game was running).
local function install()
    if parts then return true end
    if F.unavailable then return false end
    local frame, health = _G.PlayerFrame, _G.PlayerFrameHealthBar
    local back, border = _G.DragonflightUIPlayerFrameBackground, _G.DragonflightUIPlayerFrameBorder
    if not (frame and health and _G.PlayerPortrait and back and border) then return false end
    local probe = frame:CreateTexture(nil, "BACKGROUND")
    probe:SetTexture(ASSETS .. "UnitFrameRing")
    probe:Hide()
    if not probe:GetTexture() then
        F.unavailable = true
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
    made.ring:SetTexture(ASSETS .. "UnitFrameRing")
    made.ring:SetTexCoord(0, RING.u, 0, RING.v)
    made.ringGlow = health:CreateTexture(nil, "OVERLAY")
    made.ringGlow:SetTexture(ASSETS .. "UnitFrameRingGlow")
    made.ringGlow:SetTexCoord(0, RING.u, 0, RING.v)
    made.ringGlow:SetBlendMode("ADD")
    made.ringGlow:Hide()
    parts = made
    return true
end

local function hideStock()
    -- Hidden rather than made transparent: the combat tint sets their alpha again.
    parts.back:Hide()
    parts.border:Hide()
    local deco = _G.DragonflightUIPlayerFrameDeco
    if deco then deco:SetAlpha(0) end
end

local current = {hw = STOCK.hw, hh = STOCK.hh, pw = STOCK.pw, ph = STOCK.ph, scale = 1}

local function draw()
    local health = _G.PlayerFrameHealthBar
    hideStock()
    place(parts.shadow, F:ShadowCells(current), health, ASSETS .. "UnitFrameShadow")
    place(parts.lines, F:LineCells(current), health, ASSETS .. "UnitFrameLines")
    placeRing(parts.ring, current)
    parts.ring:Show()
end

function F:Active()
    if parts then return true end
    if not install() then return false end
    draw()
    return true
end

-- Called with the bar sizes and portrait scale now in effect.
function F:Apply(hw, hh, pw, ph, scale)
    if not self:Active() then return end
    current = {hw = hw or STOCK.hw, hh = hh or STOCK.hh, pw = pw or STOCK.pw, ph = ph or STOCK.ph,
        scale = scale or 1}
    self.revision = self.revision + 1
    draw()
end

-- Re-applies the art after the stock layout code has run again.
function F:Refresh()
    if self:Active() then draw() end
end

-- The textures of the combat glow at the current size, hidden; the caller colours and
-- shows them. The second value changes whenever the size does.
function F:GlowPieces()
    if not self:Active() then return end
    if self.glowRevision ~= self.revision then
        place(parts.lineGlow, self:LineCells(current), _G.PlayerFrameHealthBar, ASSETS .. "UnitFrameLineGlow")
        placeRing(parts.ringGlow, current)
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
if unitframe and unitframe.ChangePlayerframe then
    hooksecurefunc(unitframe, "ChangePlayerframe", function() F:Refresh() end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"ADDON_LOADED", "PLAYER_ENTERING_WORLD"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name ~= "DrakeishUI" then return end
    F:Active()
end)
