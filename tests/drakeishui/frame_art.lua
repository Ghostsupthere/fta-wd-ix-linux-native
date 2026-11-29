-- The grid that lets frame art follow resized bars.
local M = ...
local addon = M.addon()
M.load(addon, "settings_profiles.lua")
M.load(addon, "unit_bar_sizes.lua")
local B = addon.UnitBarSizes

local function near(a, b) return math.abs(a - b) < 1e-6 end
local function copy(value)
    local result = {}
    for key, item in pairs(value) do result[key] = item end
    return result
end

-- Player (portrait left) and target (portrait right) as the addon lays them out.
local frames = {
    player = {
        art = { left = -67, right = 131, top = 25.5, bottom = -45.5, u0 = .2, u1 = .8, v0 = .1, v1 = .9 },
        m = { side = "left", cut = 3, gap = 2.5, pstart = 0, base = { hw = 125, hh = 20, pw = 125, ph = 8 } },
    },
    target = {
        art = { left = -125, right = 131, top = 24.5, bottom = -103.5, u0 = 0, u1 = 1, v0 = 0, v1 = 1 },
        -- The power bar runs 7.5 further under the portrait.
        m = { side = "right", cut = 3, gap = 2, pstart = -7.5, base = { hw = 125, hh = 20, pw = 132, ph = 9 } },
    },
    -- Mirrored texture coordinates, as the stock boss art uses.
    flipped = {
        art = { left = -67, right = 131, top = 25.5, bottom = -45.5, u0 = 1, u1 = .09375, v0 = 0, v1 = .78125 },
        m = { side = "left", cut = 3, gap = 2, pstart = 0, base = { hw = 119, hh = 12 } },
    },
}

local function slice(case, now)
    local m = copy(case.m)
    m.now = now or m.base
    return B:SliceCells(case.art, m), m
end

local function screen(m, cell)
    if m.side == "right" then return -cell.d1, -cell.d0 end
    return cell.d0, cell.d1
end

local function overlapping(cells)
    for i = 1, #cells do
        for j = i + 1, #cells do
            local a, b = cells[i], cells[j]
            if math.min(a.d1, b.d1) - math.max(a.d0, b.d0) > 1e-6
                and math.min(a.y0, b.y0) - math.max(a.y1, b.y1) > 1e-6 then return true end
        end
    end
    return false
end

local function area(cells)
    local total = 0
    for _, c in ipairs(cells) do total = total + (c.d1 - c.d0) * (c.y0 - c.y1) end
    return total
end

for name, case in pairs(frames) do
    local art = case.art
    -- At stock size every cell shows exactly the art that was there, with nothing missing.
    local cells, m = slice(case)
    assert(#cells > 0 and not overlapping(cells), name)
    for _, c in ipairs(cells) do
        local left, right = screen(m, c)
        local function u(x) return art.u0 + (art.u1 - art.u0) * (x - art.left) / (art.right - art.left) end
        local function v(y) return art.v0 + (art.v1 - art.v0) * (art.top - y) / (art.top - art.bottom) end
        assert(near(c.u0, u(left)) and near(c.u1, u(right)), name .. " horizontal texture mapping")
        assert(near(c.v0, v(c.y0)) and near(c.v1, v(c.y1)), name .. " vertical texture mapping")
    end
    local far = m.side == "right" and -art.left or art.right
    assert(near(area(cells), (far - m.cut) * (art.top - art.bottom)), name .. " does not cover the art")

    -- Longer and taller bars: still no gaps, with the far corners keeping their size.
    local now = { hw = m.base.hw + 80, hh = m.base.hh + 12,
        pw = m.base.pw and m.base.pw + 80, ph = m.base.ph and m.base.ph + 5 }
    local grown = slice(case, now)
    assert(not overlapping(grown), name)
    local extraH = 12 + (now.ph and 5 or 0)
    local longest = math.max(now.hw, now.pw and m.pstart + now.pw or 0)
    local farGrown = 0
    local top, bottom = -1e9, 1e9
    for _, c in ipairs(grown) do
        farGrown, top, bottom = math.max(farGrown, c.d1), math.max(top, c.y0), math.min(bottom, c.y1)
    end
    local baseFar = math.max(m.base.hw, m.base.pw and m.pstart + m.base.pw or 0)
    assert(farGrown >= longest and farGrown <= far + longest - baseFar + 1, name .. " far edge")
    assert(near(top, art.top) and near(bottom, art.bottom - extraH), name .. " height")
    local function endCap(list)
        for _, c in ipairs(list) do
            if near(c.y0, art.top) and near(c.d1, list == grown and far + 80 or far) then return c.d1 - c.d0 end
        end
    end
    assert(near(endCap(grown), endCap(cells)), name .. " end cap stretched")

    -- Very small bars and unequal lengths must not produce inverted cells.
    for _, tiny in ipairs({ { hw = 32, hh = 6, pw = 24, ph = 3 }, { hw = 300, hh = 60, pw = 24, ph = 40 },
        { hw = 32, hh = 6, pw = 360, ph = 3 } }) do
        local shape = { hw = tiny.hw, hh = tiny.hh, pw = m.base.pw and tiny.pw, ph = m.base.ph and tiny.ph }
        for _, c in ipairs((slice(case, shape))) do
            assert(c.d1 > c.d0 and c.y0 > c.y1, name .. " inverted cell")
        end
    end
end
-- Bars that end in different places: the longer one closes with the art's bottom corner on
-- the middle border, and nothing of its side hangs down past that border.
do
    local case = frames.player
    local art, base = case.art, case.m.base
    local function v(y) return art.v0 + (art.v1 - art.v0) * (art.top - y) / (art.top - art.bottom) end
    local foot = -(base.hh + case.m.gap + base.ph) - 1.5
    for _, shape in ipairs({ { hw = 205, hh = 20, pw = 125, ph = 8 }, { hw = 125, hh = 20, pw = 205, ph = 8 },
        { hw = 200, hh = 40, pw = 90, ph = 20 }, { hw = 90, hh = 8, pw = 200, ph = 4 } }) do
        local m = copy(case.m)
        m.mid, m.foot, m.now = 1, 1.5, shape
        local cells = B:SliceCells(art, m)
        local mid = -(shape.hh + 1)
        local healthLonger = shape.hw > shape.pw
        local short, long = math.min(shape.hw, shape.pw), math.max(shape.hw, shape.pw)
        local corner, side
        for _, c in ipairs(cells) do
            assert(c.d1 > c.d0 and c.y0 > c.y1, "inverted step cell")
            if c.d0 >= short + 1.5 - 1e-6 then
                if healthLonger then assert(c.y1 >= mid - 6 - 1e-6, "health side hangs below the middle border")
                else assert(c.y0 <= mid + 6 + 1e-6, "power side rises above the middle border") end
            end
            -- The art's bottom border line must land on the middle border out to the long end.
            local lineSource = v(foot)
            local low, high = math.min(c.v0, c.v1), math.max(c.v0, c.v1)
            if lineSource > low and lineSource < high then
                local y = c.y0 - (c.y0 - c.y1) * (lineSource - c.v0) / (c.v1 - c.v0)
                if near(y, mid) and c.d1 > long then corner = c end
            end
            if near(c.d0, short - 4) and (healthLonger and near(c.y0, mid) or near(c.y1, mid)) then side = c end
        end
        assert(corner, "longer bar has no corner on the middle border")
        assert((corner.v0 > corner.v1) == not healthLonger, "corner is the wrong way up")
        assert(side, "shorter bar's side does not meet the middle border")
    end
end
print("Frame art grid: stock identity, stretching, end caps, mirrored art and extreme sizes passed")
