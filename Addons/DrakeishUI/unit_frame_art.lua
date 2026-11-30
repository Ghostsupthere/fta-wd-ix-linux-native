-- The unit frames (player, target, focus, party, pet and the two "target of" frames) drawn
-- from separate parts, so that each resizes on its own: the ring scales with the portrait and stays round, and the bar borders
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

-- The bar boxes on their textures, in interface units. top, mid, bottom: the borders;
-- right: the far end's line; healthLeft: the health bar's left edge; stripRise: the name
-- strip's height above the top border; upright: source rows, as units above the middle
-- border, that hold only the far end's upright edge; art: the bars the box was drawn
-- around. The player's is on the stock 198x71 art. Target and focus use it mirrored.
local PLAYER_BOX = {
    top = 25.5, mid = 46.5, bottom = 57.5, right = 192.5, healthLeft = 67, stripRise = 13,
    width = 200, height = 72, u = 400 / 512, v = 144 / 256, upright = {11, 5},
    art = {hw = 125, hh = 20, pw = 125, ph = 8, gap = 2.5, mid = 1, foot = 1.5},
    lines = "UnitFrameLines", shadow = "UnitFrameShadow", glow = "UnitFrameLineGlow",
}
-- The party's top border is one unit above its health bar, so its heights are measured
-- from there and hh includes that unit.
local PARTY_BOX = {
    top = 20, mid = 33, bottom = 42, right = 137.5, healthLeft = 52, stripRise = 15,
    width = 144, height = 50, u = 288 / 512, v = 100 / 128, upright = {8, 3},
    art = {hw = 85, hh = 12, pw = 85, ph = 7, gap = 2, mid = 1, foot = 1},
    lines = "PartyFrameLines", shadow = "PartyFrameShadow", glow = "PartyFrameLineGlow",
}

-- The target of target, focus target and pet frames share a box, measured on their 128x64
-- art. The top border is half a unit above the health bar.
local SMALL_BOX = {
    top = 16.5, mid = 27.5, bottom = 35.5, right = 114.5, healthLeft = 43.5, stripRise = 12.5,
    width = 128, height = 42, u = 256 / 256, v = 84 / 128, upright = {6, 3},
    art = {hw = 70.5, hh = 10.5, pw = 70.5, ph = 7.5, gap = .25, mid = .5, foot = .75},
    lines = "SmallFrameLines", shadow = "SmallFrameShadow", glow = "SmallFrameLineGlow",
}

-- Half the width of the mirrored near end, in units either side of its edge.
local END_REACH = 3.5
local LEVEL = .75                                    -- bar ends closer than this are level
local MAX_CELLS = 40

-- ringBox: the ring texture's top left from the ring's centre, and ringDx, ringDy: that
-- centre from the portrait's, both on screen at stock portrait size. gap and foot: from
-- the health bar down to the power bar, and from there to the bottom border. start: where
-- the power bar begins (below zero, it runs further under the portrait than health).
-- The stock frame's pieces. The shadow goes on the frame, under the portrait, and the
-- borders on the health bar, above it.
local function namedRegions(spec)
    local frame, health = _G[spec.frame], _G[spec.health]
    return {
        frame = frame, health = health, portrait = _G[spec.portrait],
        back = _G[spec.art .. "Background"], border = _G[spec.art .. "Border"],
        under = frame, over = health,
    }
end

-- portraitRadius and portraitGap: at stock size, and from the portrait's edge to the
-- health bar.
local PLAYER = {
    frame = "PlayerFrame", side = "left", health = "PlayerFrameHealthBar", portrait = "PlayerPortrait",
    box = PLAYER_BOX, regions = namedRegions, ringSize = 76, ringUV = 152 / 256,
    portraitRadius = 28, portraitGap = 1,
    art = "DragonflightUIPlayerFrame", deco = "DragonflightUIPlayerFrameDeco", method = "ChangePlayerframe",
    ring = "UnitFrameRing", ringBox = {-36.75, 36.6}, ringOuter = 31.35, ringDx = -1.25, ringDy = .9,
    square = true, stock = {hw = 125, hh = 20, pw = 125, ph = 8}, gap = 2.5, foot = 1.5, start = 0,
}

-- Target and focus: a round ring on the right.
local function mirrored(name, method)
    return {
        frame = name, side = "right", health = name .. "HealthBar", portrait = name .. "Portrait",
        art = "DragonflightUI" .. name, method = method,
        box = PLAYER_BOX, regions = namedRegions, ringSize = 76, ringUV = 152 / 256,
        portraitRadius = 28, portraitGap = 1,
        dragon = "DragonflightUI" .. name .. "PortraitExtra", textFrame = name .. "TextureFrame",
        ring = "TargetFrameRing", ringBox = {-38, 38}, ringOuter = 30.1, ringDx = -.85, ringDy = .65,
        underPortrait = true,
        stock = {hw = 125, hh = 20, pw = 132, ph = 9}, gap = 2, foot = 1, start = -7.5,
    }
end

-- The three small frames: a round ring on the left, over the bars' near ends. The health
-- bar hangs from the middle of the portrait's side, so it grows both ways. drop: how far
-- below the top border the portrait's centre is, besides half the health bar's height.
-- background: the black patch the game keeps behind its own shorter bars.
local function small(name, health, portrait, art, method, extra)
    local spec = {
        frame = name, side = "left", box = SMALL_BOX, regions = namedRegions,
        health = health, portrait = portrait, art = art, method = method,
        ring = "SmallFrameRing", ringBox = {-26, 26}, ringOuter = 19.65, ringDx = -.13, ringDy = -1.27,
        ringSize = 52, ringUV = 104 / 128, portraitRadius = 17.5, portraitGap = 2, drop = .25, lift = .5,
        underPortrait = true, raisePortrait = true, stock = {hw = 70.5, hh = 10, pw = 74, ph = 7.5},
        gap = .25, foot = .75, start = -3.5,
    }
    for key, value in pairs(extra) do spec[key] = value end
    return spec
end

local function targetOf(name, method, extra)
    extra.background, extra.textFrame = name .. "Background", name .. "TextureFrame"
    return small(name, name .. "HealthBar", name .. "Portrait", "DragonflightUI" .. name, method, extra)
end

local function partyRegions(spec)
    local frame = _G[spec.frame]
    if not frame then return {} end
    return {
        frame = frame, health = frame.healthBar, portrait = frame.portrait,
        back = frame.background, border = frame.overlay,
        under = frame.bgFrame, over = frame.overlayFrame,
    }
end

-- portraitY: the portrait stays put when the health bar changes height. lift: how far the
-- top border sits above the health bar.
local function party(index)
    return {
        frame = "CustomPartyFrame" .. index, side = "left", box = PARTY_BOX, regions = partyRegions,
        ring = "PartyFrameRing", ringBox = {-30, 30}, ringOuter = 23.5, ringDx = -.97, ringDy = 1.24,
        ringSize = 60, ringUV = 120 / 128, portraitRadius = 20, portraitGap = 0, portraitY = -9, lift = 1,
        stock = {hw = 85, hh = 11, pw = 87, ph = 7}, gap = 2, foot = 1, start = -2, levelBeside = true,
    }
end

-- The ring's centre and radius for the current sizes. A larger portrait pushes the
-- health bar further from its centre.
local function geometry(spec, m)
    local s = m.scale
    local outward = spec.side == "left" and spec.ringDx or -spec.ringDx
    return -(spec.portraitRadius * s + spec.portraitGap) + outward * s,
        (spec.portraitY or -m.hh / 2) - (spec.drop or 0) + spec.ringDy * s, spec.ringOuter * s
end

-- The d where the ring ends at height y, or nil above and below it.
local function ringEdge(spec, m, y)
    local ringD, ringY, radius = geometry(spec, m)
    local dy = ringY - y
    if math.abs(dy) > radius then return end
    if dy < 0 or not spec.square then return ringD + math.sqrt(radius * radius - dy * dy) end
    return ringD + radius -- the player ring's lower quarter is square
end

local function lineHeights(spec, m)
    local art = spec.box.art
    return {0, -(m.hh + art.mid), -(m.hh + art.gap + m.ph + art.foot)}
end

-- Whether the box shows past the ring at the top and at the bottom, so that those
-- corners need an end of their own. At stock size the ring covers both.
local function findOpenSides(spec, m)
    local _, ringY, radius = geometry(spec, m)
    local bottomLine = lineHeights(spec, m)[3]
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
    return m.openTop, m.openBottom, ringY, lineHeights(spec, m)[3]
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

-- The box art's rectangle from the top border's end on the portrait side, in screen
-- units. Mirrored art has its texture coordinates swapped.
local function boxArt(spec)
    local box = spec.box
    local art = {top = box.top, bottom = box.top - box.height, v0 = 0, v1 = box.v}
    if spec.side == "right" then
        art.left, art.right, art.u0, art.u1 = box.healthLeft - box.width, box.healthLeft, box.u, 0
    else
        art.left, art.right, art.u0, art.u1 = -box.healthLeft, box.width - box.healthLeft, 0, box.u
    end
    return art
end

local function boxCells(spec, m)
    local ringD = geometry(spec, m)
    local art = spec.box.art
    return B:SliceCells(boxArt(spec), {
        side = spec.side, cut = ringD, gap = art.gap, pstart = 0, mid = art.mid, foot = art.foot,
        base = {hw = art.hw, hh = art.hh, pw = art.pw, ph = art.ph},
        now = {hw = m.hw, hh = m.hh, pw = m.pw, ph = m.ph},
    })
end

-- A piece of the box art's far end, mirrored to stand at the near end d = e. Source
-- heights are measured down from the top of the art.
local function nearEndCell(spec, e, y0, y1, sourceTop, sourceBottom)
    local box = spec.box
    local near, far = coordinateKeys(spec)
    local function across(x) return x / box.width * box.u end
    -- d = e - 0.5 shows the art's metal line, as far outside the bar as at the far end.
    local cell = {
        d0 = e - END_REACH, d1 = e + END_REACH, y0 = y0, y1 = y1,
        v0 = sourceTop / box.height * box.v, v1 = sourceBottom / box.height * box.v,
    }
    cell[near] = across(box.right - .5 + END_REACH)
    cell[far] = across(box.right - .5 - END_REACH)
    return cell
end

-- The box's near end, cut from the art's far end and mirrored: bevelled corners joined
-- by an upright side that runs up beside the portrait, under the ring.
local function endCells(spec, m)
    local _, _, _, bottomLine = openSides(spec, m)
    local box = spec.box
    local cells = {}
    local function add(e, y0, y1, sourceTop, sourceBottom)
        if y0 - y1 < .01 then return end
        cells[#cells + 1] = nearEndCell(spec, e, y0, y1, sourceTop, sourceBottom)
    end
    for _, range in ipairs(closedRanges(spec, m)) do
        local from, to, e = range[1], range[2], range.e
        if range.top then
            add(e, 1.5, -4.5, box.top - 1.5, box.top + 4.5)
            from = -4.5
        end
        local upright = range.bottom and bottomLine + 4.5 or to
        -- These source rows hold only the upright edge, so they can stretch.
        add(e, from, upright, box.mid - box.upright[1], box.mid - box.upright[2])
        if range.bottom then
            add(e, math.min(from, bottomLine + 4.5), to, box.bottom - 4.5, box.bottom + 4.5)
        end
    end
    return cells
end

-- Borders and their glow: each line starts at the ring or at the near end.
local function lineCells(spec, m)
    local heights, result = lineHeights(spec, m), {}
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
    if ringY + radius < spec.box.stripRise then
        trimRange(art.top + 1000, 0, END_REACH)
        result[#result + 1] = nearEndCell(spec, 0, art.top, 0, 0, spec.box.top)
    end
    return result
end

-- The sizes in the terms of the box art: pw becomes the d where the power bar ends, ph is
-- adjusted so the bottom border lands in the right place, and start is the power bar's d.
local function metrics(spec, hw, hh, pw, ph, scale)
    local art = spec.box.art
    local m = {
        hw = hw, hh = hh + (spec.lift or 0), scale = scale, start = spec.start,
        ph = ph + spec.gap + spec.foot - art.gap - art.foot,
    }
    m.pw = spec.start + pw
    if spec.start ~= 0 and math.abs(m.pw - hw) < LEVEL then m.pw = hw end
    m.openTop, m.openBottom = findOpenSides(spec, m)
    -- With both ends in the open the bars start level, for one straight side.
    if spec.start < 0 and m.openBottom then
        local level = m.openTop
        if spec.levelBeside and not level then
            -- The party's health bar grows downwards, so its top stays behind the ring.
            -- Level the bars once the upright side runs along the health bar.
            local _, ringY = geometry(spec, m)
            local reach = covered(spec, m, m.start)
            level = not reach or ringY - reach > 1 - m.hh
        end
        if level then m.start = 0 end
    end
    return m
end

local function stockMetrics(spec, hw, hh, pw, ph, scale)
    local stock = spec.stock
    return metrics(spec, hw or stock.hw, hh or stock.hh, pw or stock.pw, ph or stock.ph, scale or 1)
end

local function placeRing(spec, portrait, texture, m)
    local s = m.scale
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", portrait, "CENTER",
        (spec.ringBox[1] + spec.ringDx) * s, (spec.ringBox[2] + spec.ringDy) * s)
    texture:SetSize(spec.ringSize * s, spec.ringSize * s)
end

local function place(spec, pool, cells, health, path)
    assert(#cells <= #pool, "not enough frame art textures")
    if spec.lift then
        -- The cells are measured from the top border, and anchored to the health bar.
        for _, cell in ipairs(cells) do cell.y0, cell.y1 = cell.y0 + spec.lift, cell.y1 + spec.lift end
    end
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

-- The elite and rare dragon wraps the ring. It moves to the frame that holds the names
-- and icons, which is kept above the ring, and grows with the portrait. Names stay above it.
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

-- The game's target and small-frame bar images have a dark end painted on, made to sit
-- under the fixed frame art. A bar stretches its image, so a longer bar shows it. The
-- player's images have square ends.
local SHAPED, SQUARE = {"TargetofTarget%-PortraitOn%-Bar%-", "Target%-PortraitOn%-Bar%-"}, "Player-PortraitOn-Bar-"
local function squareFill(texture)
    local function swap(self, path)
        if type(path) ~= "string" then return end
        -- The longer name first: it ends in the shorter one.
        for _, shape in ipairs(SHAPED) do
            if path:find(shape) then self:SetTexture((path:gsub(shape, SQUARE))); return end
        end
    end
    hooksecurefunc(texture, "SetTexture", swap)
    swap(texture, texture:GetTexture())
end

-- The focus target keeps the game's plain bar images and the pet's power colour is the
-- game's own, unlike the target of target beside them. Both get the same images, and the
-- power image keeps its own colour when the game tints the bar.
local FILLS = "Interface\\Addons\\DrakeishUI\\modules\\DragonflightUI\\Textures\\Unitframe\\"
    .. "UI-HUD-UnitFrame-Player-PortraitOn-Bar-"
local POWER_IMAGES = {MANA = "Mana", FOCUS = "Focus", RAGE = "Rage", ENERGY = "Energy", RUNIC_POWER = "RunicPower"}

local function dressHealth(bar)
    local fill = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
    if fill then fill:SetTexture(FILLS .. "Health") end
end

local function dressPower(bar, unit)
    local fill = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
    if not fill then return end
    local _, token = UnitPowerType(bar.unit or unit)
    local image = POWER_IMAGES[token or ""]
    if not image then return end -- a vehicle's own power keeps the game's look
    if fill:GetTexture() ~= FILLS .. image then fill:SetTexture(FILLS .. image) end
    fill:SetVertexColor(1, 1, 1)
end

local function dressFills(art)
    local spec = art.spec
    if spec.dressHealth and not art.dressedHealth then
        art.dressedHealth = true
        dressHealth(_G[spec.health])
    end
    if not spec.dressPower then return end
    local bar = _G[spec.frame .. "ManaBar"]
    if not bar then return end
    if not art.dressedPower then
        art.dressedPower = true
        -- The game colours the bar whenever the unit or its kind of power changes.
        hooksecurefunc(bar, "SetStatusBarColor", function() dressPower(bar, spec.dressPower) end)
    end
    dressPower(bar, spec.dressPower)
end

-- With square ends the bars run under the portrait, whose round edge trims them along
-- the curve of the ring. Frames of one level draw layer by layer, so a fill one layer
-- below the portrait is covered by it, and by the 3D model drawn in the portrait's layer.
local function runUnderPortrait(art)
    local spec = art.spec
    local frame = _G[spec.frame]
    -- The game draws the small frames' portraits lower than that.
    local portrait = art.parts.portrait
    if spec.raisePortrait then portrait:SetDrawLayer("ARTWORK") end
    for _, name in ipairs({spec.health, spec.power or spec.frame .. "ManaBar"}) do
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

-- Each glow has textures of its own, so two can show at once. They only add light, so which of
-- the two is drawn first does not matter.
local GLOWS = {
    combat = {lines = "lineGlow", ring = "ringGlow"},
    target = {lines = "targetLines", ring = "targetRing"},
    targetBoost = {lines = "boostLines", ring = "boostRing"}, -- a second pass, to make the target stand out
}
local function glowTextures(spec, parts, names)
    if parts[names.ring] then return end
    local lines = reserve(parts.top, "BACKGROUND", MAX_CELLS)
    for _, texture in ipairs(lines) do texture:SetBlendMode("ADD") end
    local ring = parts.top:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(ASSETS .. spec.ring .. "Glow")
    ring:SetTexCoord(0, spec.ringUV, 0, spec.ringUV)
    ring:SetBlendMode("ADD")
    ring:Hide()
    parts[names.lines], parts[names.ring] = lines, ring
end

local Art = {}
Art.__index = Art

-- Creates the textures. Returns false, leaving the stock art alone, if the frame is not
-- there yet or the new files cannot be loaded (added while the game was running).
function Art:Install()
    if self.parts then return true end
    if self.unavailable then return false end
    local spec = self.spec
    local r = spec.regions(spec)
    local frame, back, border = r.frame, r.back, r.border
    if not (frame and r.health and r.portrait and back and border and r.under and r.over) then return false end
    local probe = frame:CreateTexture(nil, "BACKGROUND")
    probe:SetTexture(ASSETS .. spec.ring)
    probe:Hide()
    if not probe:GetTexture() then
        self.unavailable = true
        return false
    end
    -- The engine draws all frames of one level together, one draw layer at a time, and
    -- sorts each layer by texture file. Only a frame level or a draw layer decides what is
    -- on top; the order textures are made or shown in does not. So the ring and glows sit
    -- on a frame one level above the borders.
    local top = CreateFrame("Frame", nil, r.over)
    top:SetAllPoints(r.over)
    local made = {back = back, border = border, health = r.health, portrait = r.portrait, over = r.over, top = top}
    made.shadow = reserve(r.under, "BACKGROUND", MAX_CELLS)
    made.lines = reserve(r.over, "OVERLAY", MAX_CELLS)
    -- From the bottom: border glow, ring, ring glow. The player's name and icons share
    -- this level: the name's text is drawn over BACKGROUND, the icons are higher up.
    made.ring = top:CreateTexture(nil, "BORDER")
    made.ring:SetTexture(ASSETS .. spec.ring)
    made.ring:SetTexCoord(0, spec.ringUV, 0, spec.ringUV)
    glowTextures(spec, made, GLOWS.combat)
    made.dragon = adoptDragon(spec)
    self.parts = made
    return true
end

function Art:Draw()
    local spec, parts, m = self.spec, self.parts, self.current
    local health = parts.health
    -- Hidden rather than made transparent: the combat tint sets their alpha again.
    parts.back:Hide()
    parts.border:Hide()
    local deco = _G[spec.deco or ""]
    if deco then deco:SetAlpha(0) end
    local background = _G[spec.background or ""]
    if background then background:Hide() end
    if spec.underPortrait then
        runUnderPortrait(self)
        dressFills(self)
    end
    -- After the bars have their levels.
    local level = parts.over:GetFrameLevel() + 1
    parts.top:SetFrameLevel(level)
    -- The target's name, icons and dragon, and the threat percentage, stay above the ring.
    for _, name in ipairs({spec.textFrame or "", spec.frame .. "NumericalThreat"}) do
        local holder = _G[name]
        if holder and holder:GetFrameLevel() <= level then holder:SetFrameLevel(level + 1) end
    end
    place(spec, parts.shadow, shadowCells(spec, m), health, ASSETS .. spec.box.shadow)
    place(spec, parts.lines, lineCells(spec, m), health, ASSETS .. spec.box.lines)
    placeRing(spec, parts.portrait, parts.ring, m)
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

-- The textures of a glow ("combat" unless named) at the current size, hidden; the caller
-- colours and shows them. The second value changes whenever the size does.
function Art:GlowPieces(kind)
    if not self:Active() then return end
    kind = kind or "combat"
    self.glows = self.glows or {}
    local glow = self.glows[kind]
    if not glow or glow.revision ~= self.revision then
        local spec, parts, names = self.spec, self.parts, GLOWS[kind]
        glowTextures(spec, parts, names)
        local lines, ring = parts[names.lines], parts[names.ring]
        place(spec, lines, lineCells(spec, self.current), parts.health, ASSETS .. spec.box.glow)
        placeRing(spec, parts.portrait, ring, self.current)
        local pieces = {ring}
        for i = 1, lines.used do pieces[#pieces + 1] = lines[i] end
        for _, texture in ipairs(pieces) do texture:Hide() end
        glow = {revision = self.revision, pieces = pieces}
        self.glows[kind] = glow
    end
    return glow.pieces, glow.revision
end

local lib = LibStub and LibStub("AceAddon-3.0", true)
local dragonflight = lib and lib:GetAddon("DragonflightUI", true)
local unitframe = dragonflight and dragonflight:GetModule("Unitframe", true)

local list = {
    PLAYER, mirrored("TargetFrame", "ChangeTargetFrame"), mirrored("FocusFrame", "ChangeFocusFrame"),
    -- The target of target's power shows on a bar the addon adds.
    targetOf("TargetFrameToT", "ChangeToT", {power = "DragonflightUIToTManaBar"}),
    targetOf("FocusFrameToT", "ChangeFocusToT",
        {drop = 1.25, ringDy = -.27, dressHealth = true, dressPower = "focustarget"}),
    small("PetFrame", "PetFrameHealthBar", "PetPortrait", "DragonflightUIPetFrame", "ChangePetFrame",
        {portraitRadius = 18.5, portraitGap = .5, dressPower = "pet"}),
}
for i = 1, 4 do list[#list + 1] = party(i) end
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
