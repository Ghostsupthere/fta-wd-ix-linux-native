local _, addon = ...
local S = addon.Settings
local B = {}
addon.UnitBarSizes = B

local fields = {
    {"healthWidth", "Health width", 32, 360}, {"healthHeight", "Health height", 6, 60},
    {"powerWidth", "Power width", 24, 360}, {"powerHeight", "Power height", 3, 40},
}

local function sized(group, key, fallback)
    local saved = S:Get("unit." .. group .. "." .. key)
    if saved and saved > 0 then return saved end
    return fallback
end

function B:Dimensions(group, width, height, powerWidth, powerHeight)
    return sized(group, "healthWidth", width), sized(group, "healthHeight", height),
        sized(group, "powerWidth", powerWidth), sized(group, "powerHeight", powerHeight)
end

function B:Register(group, category, apply)
    for _, field in ipairs(fields) do
        local key, name, minimum, maximum = unpack(field)
        S:Register({
            id = "unit." .. group .. "." .. key, name = name, category = category, group = "Bar Size",
            type = "slider", default = -1, min = -1, max = maximum, step = 1, protected = true,
            desc = key == "powerWidth" and "-1 uses the existing size. The same number as health lines up the bar ends."
                or "-1 uses the existing size.",
            validate = function(n)
                if type(n) ~= "number" or n ~= n or math.abs(n) == math.huge then return end
                if n == -1 then return -1 end
                return math.max(minimum, math.min(maximum, math.floor(n + .5)))
            end,
            apply = apply,
        })
    end
end

-- The backing replaces the baked bar surround, so it carries its own thin metal edge (the baked art had one).
-- bare = true skips the edge (raid cells already have a border).
local EDGE = {.62, .60, .55, 1}
function B:CreateBacking(bar, bare)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    background:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    background:SetTexture(.10, .08, .07, .95)
    if bare then return background end
    local edges = {}
    local function edge(a, b, c, d, horizontal)
        local line = bar:CreateTexture(nil, "OVERLAY")
        line:SetTexture(EDGE[1], EDGE[2], EDGE[3], EDGE[4])
        line:SetPoint(a, background, b)
        line:SetPoint(c, background, d)
        if horizontal then line:SetHeight(1) else line:SetWidth(1) end
        edges[#edges + 1] = line
    end
    edge("BOTTOMLEFT", "TOPLEFT", "BOTTOMRIGHT", "TOPRIGHT", true)
    edge("TOPLEFT", "BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT", true)
    edge("TOPRIGHT", "TOPLEFT", "BOTTOMRIGHT", "BOTTOMLEFT")
    edge("TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT")
    local show, hide = background.Show, background.Hide
    background.Show = function(self) show(self); for _, line in ipairs(edges) do line:Show() end end
    background.Hide = function(self) hide(self); for _, line in ipairs(edges) do line:Hide() end end
    return background
end

-- Unit frames only. The stock art runs the power bar a little further under the portrait
-- than the health bar (2 on party, 7 on target), so the number the player picks is the
-- length that shows: equal numbers line up the far ends. Each slider changes only its bar.
function B:LinkedDimensions(group, width, height, powerWidth, powerHeight)
    local hw, hh, pw, ph = self:Dimensions(group, width, height, powerWidth, powerHeight)
    if powerWidth then
        local saved = S:Get("unit." .. group .. ".powerWidth")
        if saved and saved > 0 then pw = saved + powerWidth - width end
    end
    return hw, hh, pw, ph
end

-- Frame art that follows resized bars.
-- The art is cut into a grid around the two bars. Corners keep their shape and only the
-- straight parts stretch. Everything is measured from the health bar's top corner on the
-- portrait side: "d" grows away from the portrait, y grows upwards.
-- art: left, right, top, bottom (relative to that corner), u0, u1, v0, v1 (texture coords).
-- m: side ("left" or "right" portrait), cut and dcut (where the portrait art ends, before
-- and after resizing), gap, pstart, base and now = {hw, hh, pw, ph} (pw nil without power).
-- mid and foot: how far the middle and bottom borders sit below the health and power bars.
-- When the bars end in different places, the longer one gets its own bevelled corner on
-- the middle border (the art's bottom edge, mirrored if need be) and the shorter one's
-- side runs up to meet it. Later cells are drawn over earlier ones.
local STEP = .75          -- ends closer than this count as level
local REACH = 6           -- how far the drop shadow spreads from a border
local LINE_REACH = 1.5    -- half the width of a border with its outline
function B:SliceCells(art, m)
    local base, now = m.base, m.now
    local power = base.pw and now.pw
    local lo, hi = art.left, art.right
    if m.side == "right" then lo, hi = -art.right, -art.left end

    local ex = math.min(4, base.hw / 2, now.hw / 2, power and base.pw / 2 or 4, power and now.pw / 2 or 4)
    local function insets(a, b, upper, lower)
        local fit = math.min(1, math.min(a, b) / (upper + lower))
        return upper * fit, lower * fit
    end
    local ht, hb = insets(base.hh, now.hh, 4, 3)
    local pt, pb = 0, 0
    if power then pt, pb = insets(base.ph, now.ph, 3, 3) end

    -- Column ends for one row: the far end of the bar that row belongs to.
    local function columns(far, farNew)
        return {
            { m.cut, far - ex, m.dcut or m.cut, farNew - ex },
            { far - ex, hi, farNew - ex, farNew + (hi - far) },
        }
    end
    local healthColumns = columns(base.hw, now.hw)
    local powerColumns, step
    local rows
    if power then
        local far, farNew = m.pstart + base.pw, m.pstart + now.pw
        powerColumns = columns(far, farNew)
        local powerTop, powerTopNew = -(base.hh + m.gap), -(now.hh + m.gap)
        local powerEnd, powerEndNew = powerTop - base.ph, powerTopNew - now.ph
        local joint = { -(base.hh - hb), powerTop - pt, -(now.hh - hb), powerTopNew - pt,
            farNew > now.hw and powerColumns or healthColumns }
        rows = {
            { art.top, -ht, art.top, -ht, healthColumns },
            { -ht, -(base.hh - hb), -ht, -(now.hh - hb), healthColumns },
            joint,
            { powerTop - pt, powerEnd + pb, powerTopNew - pt, powerEndNew + pb, powerColumns },
            { powerEnd + pb, art.bottom, powerEndNew + pb, art.bottom + (powerEndNew - powerEnd), powerColumns },
        }
        if math.abs(farNew - now.hw) >= STEP then
            local mid = m.mid or math.max(0, m.gap / 2)
            local healthLonger = now.hw > farNew
            step = {
                healthLonger = healthLonger,
                shortBase = healthLonger and far or base.hw, shortFar = healthLonger and farNew or now.hw,
                longBase = healthLonger and base.hw or far, longFar = healthLonger and now.hw or farNew,
                mid = -(now.hh + mid), foot = powerEnd - (m.foot or mid),
                top = joint[3], bottom = joint[4], sourceTop = joint[1], sourceBottom = joint[2],
            }
            joint[5] = {}
        end
    else
        rows = {
            { art.top, -ht, art.top, -ht, healthColumns },
            { -ht, -(base.hh - hb), -ht, -(now.hh - hb), healthColumns },
            { -(base.hh - hb), art.bottom, -(now.hh - hb), art.bottom - (now.hh - base.hh), healthColumns },
        }
    end

    local width, height = art.right - art.left, art.top - art.bottom
    local function u(d)
        local x = m.side == "right" and -d or d
        return art.u0 + (art.u1 - art.u0) * (x - art.left) / width
    end
    local function v(y) return art.v0 + (art.v1 - art.v0) * (art.top - y) / height end

    local cells = {}
    -- near..far of the art goes to newNear..newFar. The art at heights from and to is shown
    -- at newTop and newBottom; from below to shows it upside down.
    local function add(near, far, newNear, newFar, from, to, newTop, newBottom)
        if near < lo then newNear, near = newNear + (lo - near), lo end
        if far > hi then newFar, far = newFar - (far - hi), hi end
        if far > near and from ~= to and newFar > newNear and newTop > newBottom then
            local cell = { d0 = newNear, d1 = newFar, y0 = newTop, y1 = newBottom, v0 = v(from), v1 = v(to) }
            if m.side == "right" then cell.u0, cell.u1 = u(far), u(near)
            else cell.u0, cell.u1 = u(near), u(far) end
            cells[#cells + 1] = cell
        end
    end

    -- The longer bar's border between its end and the shorter bar's.
    local function addStep()
        -- The middle border as far as the shorter bar reaches.
        add(m.cut, step.shortBase - ex, m.dcut or m.cut, step.shortFar - ex,
            step.sourceTop, step.sourceBottom, step.top, step.bottom)

        -- inward reaches into the longer bar. Outward, only the line itself may cross
        -- the shorter bar; past it the drop shadow can spread.
        local inward = step.healthLonger and step.top - step.mid or step.mid - step.bottom
        local reach = math.max(LINE_REACH, math.min(REACH, step.foot - art.bottom))
        local clear = step.shortFar + LINE_REACH
        local function edge(near, far, newNear, newFar)
            local function piece(a, b, outward)
                if b <= a then return end
                local function source(d) return near + (far - near) * (d - newNear) / (newFar - newNear) end
                if step.healthLonger then
                    add(source(a), source(b), a, b, step.foot + inward, step.foot - outward,
                        step.mid + inward, step.mid - outward)
                else
                    add(source(a), source(b), a, b, step.foot - outward, step.foot + inward,
                        step.mid + outward, step.mid - inward)
                end
            end
            piece(newNear, math.min(clear, newFar), LINE_REACH)
            piece(math.max(clear, newNear), newFar, reach)
        end
        edge(m.cut, step.longBase - ex, step.shortFar - ex, step.longFar - ex)
        edge(step.longBase - ex, hi, step.longFar - ex, step.longFar + (hi - step.longBase))

        -- The shorter bar's side, from rows of the art that hold only the upright edge.
        add(step.shortBase - ex, hi, step.shortFar - ex, step.shortFar + (hi - step.shortBase),
            -ht, -(base.hh - hb),
            step.healthLonger and step.mid or step.top, step.healthLonger and step.bottom or step.mid)
    end

    for index, row in ipairs(rows) do
        local top, bottom, newTop, newBottom = row[1], row[2], row[3], row[4]
        -- Keep to the art; whatever is trimmed off the source is trimmed off the cell.
        if top > art.top then newTop, top = newTop - (top - art.top), art.top end
        if bottom < art.bottom then newBottom, bottom = newBottom + (art.bottom - bottom), art.bottom end
        for _, column in ipairs(row[5]) do
            if top > bottom then
                add(column[1], column[2], column[3], column[4], top, bottom, newTop, newBottom)
            end
        end
        if step and index == 3 then addStep() end
    end
    return cells
end

-- pool: textures kept between layouts. All cells hang off the health bar's corner.
function B:PlaceCells(pool, cells, parent, layer, path, health, side)
    local corner = side == "right" and "TOPRIGHT" or "TOPLEFT"
    for i, cell in ipairs(cells) do
        local texture = pool[i]
        if not texture then
            texture = parent:CreateTexture(nil, layer)
            pool[i] = texture
        end
        texture:SetTexture(path)
        texture:SetTexCoord(cell.u0, cell.u1, cell.v0, cell.v1)
        texture:ClearAllPoints()
        texture:SetPoint(corner, health, corner, side == "right" and -cell.d0 or cell.d0, cell.y0)
        texture:SetSize(cell.d1 - cell.d0, cell.y0 - cell.y1)
    end
    for i = #cells + 1, #pool do pool[i]:Hide() end
    pool.used = #cells
end

-- Party frames: the art's position relative to the health bar's top left corner at stock size.
local PARTY_ART = { left = -49, right = 101, top = 20.5, bottom = -54.5, u0 = 0, u1 = 1, v0 = 0, v1 = 1 }
local PARTY_RING = 53 -- units from the art's left edge to just past the gold ring
local PARTY_FLASH = {
    left = -47.5, right = 87.5, top = 19.5, bottom = -35.5,
    u0 = .3095703125, u1 = .4208984375, v0 = .3125, v1 = .404296875,
}

-- One layer of party art as a ring piece plus grid cells, cached on the frame.
function B:PartyArt(frame, key, path, art, parent, layer)
    local metrics = frame.drakeishBarMetrics
    local hw, hh, pw, ph, scale = unpack(metrics)
    local store = frame.drakeishArt
    if not store then store = {}; frame.drakeishArt = store end
    local piece = store[key]
    if not piece then
        piece = { ring = parent:CreateTexture(nil, layer), cells = {} }
        store[key] = piece
    end
    local cut = 4
    local share = (cut - art.left) / (art.right - art.left)
    piece.ring:SetTexture(path)
    piece.ring:SetTexCoord(art.u0, art.u0 + (art.u1 - art.u0) * share, art.v0, art.v1)
    piece.ring:ClearAllPoints()
    -- The portrait's centre sits 20 units left of and 8 below the health corner at stock size.
    piece.ring:SetPoint("TOPLEFT", frame.portrait, "CENTER", (art.left + 20) * scale, (art.top + 8) * scale)
    piece.ring:SetSize((cut - art.left) * scale, (art.top - art.bottom) * scale)
    self:PlaceCells(piece.cells, self:SliceCells(art, {
        side = "left", cut = cut, dcut = cut * scale, gap = 2, pstart = -2,
        base = { hw = 85, hh = 11, pw = 87, ph = 7 }, now = { hw = hw, hh = hh, pw = pw, ph = ph },
    }), parent, layer, path, frame.healthBar, "left")
    local list = { piece.ring }
    for i = 1, piece.cells.used do list[#list + 1] = piece.cells[i] end
    return list
end

local function hidePartyArt(frame, key)
    local piece = frame.drakeishArt and frame.drakeishArt[key]
    if not piece then return end
    piece.ring:Hide()
    for _, texture in ipairs(piece.cells) do texture:Hide() end
end

-- The redrawn party art, if the frame art module made it and its files load.
local function partyArt(frame)
    local art = addon.FrameArt and addon.FrameArt[frame:GetName() or ""]
    if art and art:Active() then return art end
end

-- The red threat glow around a party frame. Returns false at stock size with the old art,
-- where the caller's own texture already fits.
function B:PartyFlash(frame, shown)
    frame.drakeishThreat = shown and true or false -- the target highlight eases off beside the red
    local art = partyArt(frame)
    if art then
        for _, texture in ipairs((art:GlowPieces())) do
            if shown then
                texture:SetVertexColor(1, 0, 0)
                texture:SetAlpha(.5)
                texture:Show()
            else
                texture:Hide()
            end
        end
        return true
    end
    if not frame.drakeishCustom then
        hidePartyArt(frame, "flash")
        return false
    end
    if not shown then hidePartyArt(frame, "flash"); return true end
    for _, texture in ipairs(self:PartyArt(frame, "flash",
        "Interface\\Addons\\DrakeishUI\\modules\\DragonflightUI\\Textures\\uiunitframe", PARTY_FLASH,
        frame.overlayFrame, "OVERLAY")) do
        texture:SetBlendMode("ADD")
        texture:SetVertexColor(1, 0, 0, 1)
        texture:SetAlpha(.5)
        texture:Show()
    end
    return true
end

local function refreshGroup()
    if InCombatLockdown() then return end
    if DrakeishUI_RefreshPartyFrames then DrakeishUI_RefreshPartyFrames() end
    if DrakeishUI_UpdateRaidFrames then DrakeishUI_UpdateRaidFrames() end
    if addon.RefreshUnitValues then addon.RefreshUnitValues() end
end

B:Register("party", "Party and Raid", refreshGroup)
S:Register({
    id = "unit.party.portraitScale", name = "Portrait size", category = "Party and Raid",
    group = "Portrait", type = "slider", default = 100, min = 50, max = 200, step = 5, protected = true,
    desc = "Percent of the normal portrait size. The ring around it scales too.",
    keywords = "party portrait scale size bigger smaller",
    validate = function(n)
        if type(n) ~= "number" or n ~= n or math.abs(n) == math.huge then return end
        return math.max(50, math.min(200, math.floor(n / 5 + .5) * 5))
    end,
    apply = refreshGroup,
})
B:Register("raid", "Party and Raid", refreshGroup)
B:Register("raidThin", "Party and Raid", refreshGroup)
for _, group in ipairs({"raid", "raidThin"}) do
    S:Register({
        id = "unit." .. group .. ".powerBar", name = "Show separate power bar", category = "Party and Raid",
        group = "Bar Size", type = "toggle", default = false, protected = true, apply = refreshGroup,
    })
end

function B:ResizeParty(frame)
    if not S:IsReady() then return end
    -- Drawing is allowed in combat; resizing the secure button is not.
    local art = partyArt(frame)
    if InCombatLockdown() then return end
    local hw, hh, pw, ph = self:LinkedDimensions("party", 85, 11, 87, 7)
    local scale = (S:Get("unit.party.portraitScale") or 100) / 100
    local previous = frame.drakeishBarMetrics
    if previous and previous[1] == hw and previous[2] == hh and previous[3] == pw and previous[4] == ph
        and previous[5] == scale then return end
    local custom = hw ~= 85 or hh ~= 11 or pw ~= 87 or ph ~= 7 or scale ~= 1
    if not custom and not previous then return end
    local health, power = frame.healthBar, frame.powerBar
    health:SetSize(hw, hh)
    -- Redrawn art may ask the power bar not to reach as far under the portrait.
    local inset = art and custom and art:PowerInset(hw, hh, pw, ph, scale) or 0
    power:SetSize(pw - inset, ph)
    if art then
        power:ClearAllPoints()
        power:SetPoint("TOPLEFT", health, "BOTTOMLEFT", -2 + inset, -2)
    end

    if custom then
        -- Keep the portrait fixed and let the party's existing row anchors follow the new button bounds.
        -- The portrait scales about its own centre; the bars and name keep their place relative to that centre.
        frame:SetSize(35 + 20 * scale + math.max(hw, pw - 2), math.max(40, 28 + hh + ph, 40 * scale))
        frame.portrait:ClearAllPoints()
        frame.portrait:SetSize(40 * scale, 40 * scale)
        frame.portrait:SetPoint("CENTER", frame, "TOPLEFT", 24, -20 * math.max(1, scale))
        health:ClearAllPoints()
        health:SetPoint("TOPLEFT", frame.portrait, "TOPRIGHT", 0, 8 - 20 * scale)
        frame.name:ClearAllPoints()
        frame.name:SetPoint("TOPLEFT", frame.portrait, "TOPRIGHT", 10, 22 - 20 * scale)
        -- The level stays at the end of the name strip, even when the power bar is longer.
        frame.level:ClearAllPoints()
        frame.level:SetPoint("RIGHT", health, "TOPRIGHT", -5, 9)
        frame.drakeishCustom = true
        -- A glow cut for the old size must not stay up.
        hidePartyArt(frame, "flash")
        frame.drakeishBarMetrics = {hw, hh, pw, ph, scale}
        for _, layer in ipairs(art and {} or {
            {"back", "Interface\\AddOns\\DrakeishUI\\assets\\PartyFramesBackground", frame.background, "BACKGROUND"},
            {"front", "Interface\\AddOns\\DrakeishUI\\assets\\PartyFrames", frame.overlay, "ARTWORK"},
        }) do
            local key, path, source, drawLayer = unpack(layer)
            for _, texture in ipairs(self:PartyArt(frame, key, path, PARTY_ART, source:GetParent(), drawLayer)) do
                texture:Show()
            end
        end
        frame.overlay:Hide()
        frame.background:Hide()
        if art then art:Apply(hw, hh, pw, ph, scale) end
    else
        frame:SetSize(140, 40)
        frame.portrait:ClearAllPoints()
        frame.portrait:SetSize(40, 40)
        frame.portrait:SetPoint("LEFT", frame, "LEFT", 4, 0)
        health:ClearAllPoints()
        health:SetPoint("TOPLEFT", frame.portrait, "TOPRIGHT", 0, -12)
        frame.name:ClearAllPoints()
        frame.name:SetPoint("TOPLEFT", frame.portrait, "TOPRIGHT", 10, 2)
        frame.level:ClearAllPoints()
        frame.level:SetPoint("RIGHT", frame, "RIGHT", -16, 17)
        frame.drakeishCustom = nil
        hidePartyArt(frame, "back")
        hidePartyArt(frame, "front")
        hidePartyArt(frame, "flash")
        if art then art:Apply()
        else
            frame.overlay:Show()
            frame.background:Show()
        end
    end
    frame.drakeishBarMetrics = {hw, hh, pw, ph, scale}
end

function B:RaidMetrics(width, height, thin)
    local group = thin and "raidThin" or "raid"
    local hw, hh, pw, ph = self:Dimensions(group, width, height, width, 6)
    if not S:Get("unit." .. group .. ".powerBar") then return hw, hh, hw, hh end
    return math.max(hw, pw), hh + ph + 2, hw, hh, pw, ph
end

function B:ResizeRaid(frame, width, height, hw, hh, pw, ph)
    if InCombatLockdown() then return end
    local previous = frame.drakeishBarMetrics
    if previous and previous[1] == width and previous[2] == height and previous[3] == hw
        and previous[4] == hh and previous[5] == pw and previous[6] == ph then return end
    frame.drakeishBarMetrics = {width, height, hw, hh, pw, ph}
    frame:SetSize(width, height)
    local power = frame.drakeishPowerBar
    if not pw and not power then return end

    local health = frame.health
    health:ClearAllPoints()
    frame.bg:ClearAllPoints()
    frame.border:ClearAllPoints()
    frame.powerText:ClearAllPoints()
    frame.bg:SetAllPoints(health)
    frame.border:SetAllPoints(health)
    if pw then
        health:SetPoint("TOPLEFT", frame, "TOPLEFT")
        health:SetSize(hw, hh)
        if not power then
            power = CreateFrame("StatusBar", nil, frame)
            power:SetStatusBarTexture("Interface\\AddOns\\DrakeishUI\\assets\\DF-StatusBar")
            power:EnableMouse(false)
            self:CreateBacking(power, true)
            frame.drakeishPowerBar = power
        end
        power:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 0, -2)
        power:SetSize(pw, ph)
        power:Show()
        frame.powerText:SetPoint("RIGHT", power, "RIGHT", -3, 0)
    else
        health:SetAllPoints(frame)
        power:Hide()
        frame.powerText:SetPoint("BOTTOMLEFT", health, "BOTTOMLEFT", 3, 2)
        frame.powerText:SetPoint("BOTTOMRIGHT", health, "BOTTOMRIGHT", -3, 2)
    end
end

function B:UpdateRaidPower(frame, unit, value, maximum)
    local power = frame.drakeishPowerBar
    if not power or not power:IsShown() then return end
    local index, token = UnitPowerType(unit)
    local colour = PowerBarColor and (PowerBarColor[token] or PowerBarColor[index])
    if colour then power:SetStatusBarColor(colour.r, colour.g, colour.b) end
    power:SetMinMaxValues(0, math.max(1, maximum))
    power:SetValue((UnitIsDeadOrGhost(unit) or UnitIsConnected and not UnitIsConnected(unit)) and 0 or value)
end

-- Your target in the party and raid frames -------------------------------------------------------------------
local MARK_R, MARK_G, MARK_B = 1, .82, 0
local RIM, REACH = 2, 4 -- raid cells: the solid edge inside the cell, and the soft light outside it
local OLD_GLOW = "Interface\\Addons\\DrakeishUI\\modules\\DragonflightUI\\Textures\\uiunitframe"

-- The yellow glow around a party frame. With the redrawn art it follows the frame's shape; its textures are
-- its own, so the red threat glow can show at the same time. The glow is drawn twice to stand out, but only once
-- beside the red: any stronger and it would hide it, while one pass mixes with it to orange.
function B:PartyMark(frame, shown)
    local textures, alphas = {}, {}
    local function add(pieces, alpha)
        for _, texture in ipairs(pieces) do
            textures[#textures + 1], alphas[texture] = texture, alpha
        end
    end
    if shown then
        local art = partyArt(frame)
        if art then
            add((art:GlowPieces("target")), 1)
            if not frame.drakeishThreat then add((art:GlowPieces("targetBoost")), .7) end
        elseif frame.drakeishCustom then
            add(self:PartyArt(frame, "target", OLD_GLOW, PARTY_FLASH, frame.overlayFrame, "OVERLAY"), 1)
        elseif frame.overlayFrame then
            local glow = frame.drakeishTargetGlow
            if not glow then
                glow = frame.overlayFrame:CreateTexture(nil, "OVERLAY")
                glow:SetTexture(OLD_GLOW)
                glow:SetTexCoord(PARTY_FLASH.u0, PARTY_FLASH.u1, PARTY_FLASH.v0, PARTY_FLASH.v1)
                glow:SetPoint("CENTER", frame, "CENTER", -6, 0)
                glow:SetSize(135, 55)
                frame.drakeishTargetGlow = glow
            end
            add({ glow }, 1)
        end
    end
    for _, texture in ipairs(frame.drakeishMarked or {}) do
        if not alphas[texture] then texture:Hide() end
    end
    frame.drakeishMarked = textures
    for _, texture in ipairs(textures) do
        texture:SetBlendMode("ADD")
        texture:SetVertexColor(MARK_R, MARK_G, MARK_B)
        texture:SetAlpha(alphas[texture])
        texture:Show()
    end
end

-- The solid edge: the two corners each strip joins, and whether it lies flat.
local RAID_RIM = {
    { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
    { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" },
}
-- The soft light outside: two anchors { own corner, cell corner, x }, whether it lies flat, and whether the cell
-- is at the gradient's start. A gradient runs bottom to top, or left to right.
local RAID_LIGHT = {
    { { "BOTTOMLEFT", "TOPLEFT", -REACH }, { "BOTTOMRIGHT", "TOPRIGHT", REACH }, true, true }, -- above
    { { "TOPLEFT", "BOTTOMLEFT", -REACH }, { "TOPRIGHT", "BOTTOMRIGHT", REACH }, true, false }, -- below
    { { "TOPRIGHT", "TOPLEFT", 0 }, { "BOTTOMRIGHT", "BOTTOMLEFT", 0 }, false, false }, -- left
    { { "TOPLEFT", "TOPRIGHT", 0 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0 }, false, true }, -- right
}

local function raidMark(frame)
    local mark = CreateFrame("Frame", nil, frame)
    mark:SetAllPoints(frame)
    for _, spec in ipairs(RAID_RIM) do
        local texture = mark:CreateTexture(nil, "OVERLAY")
        texture:SetPoint(spec[1], mark, spec[1], 0, 0)
        texture:SetPoint(spec[2], mark, spec[2], 0, 0)
        if spec[3] then texture:SetHeight(RIM) else texture:SetWidth(RIM) end
        texture:SetTexture(MARK_R, MARK_G, MARK_B, 1)
    end
    for _, spec in ipairs(RAID_LIGHT) do
        local one, two, flat, cellFirst = unpack(spec)
        local texture = mark:CreateTexture(nil, "OVERLAY")
        texture:SetPoint(one[1], mark, one[2], one[3], 0)
        texture:SetPoint(two[1], mark, two[2], two[3], 0)
        if flat then texture:SetHeight(REACH) else texture:SetWidth(REACH) end
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetBlendMode("ADD")
        texture:SetGradientAlpha(flat and "VERTICAL" or "HORIZONTAL",
            MARK_R, MARK_G, MARK_B, cellFirst and 1 or 0, MARK_R, MARK_G, MARK_B, cellFirst and 0 or 1)
    end
    return mark
end

-- The compact raid cells are plain rectangles: a yellow edge with a soft glow outside it, on a frame above
-- the cell's own border.
function B:RaidMark(frame, shown)
    local mark = frame.drakeishMark
    if not shown then
        if mark then mark:Hide() end
        return
    end
    if not mark then
        mark = raidMark(frame)
        frame.drakeishMark = mark
    end
    local border = frame.border and frame.border:GetParent() or frame
    mark:SetFrameLevel(border:GetFrameLevel() + 1)
    mark:Show()
end

local function isTarget(frame, unit)
    return unit and frame:IsVisible() and UnitExists("target") and UnitExists(unit) and UnitIsUnit(unit, "target")
        and true or false
end

local function markTargets()
    if not S:IsReady() then return end
    local on = S:Get("unit.targetHighlight")
    for i = 1, 4 do
        local frame = _G["CustomPartyFrame" .. i]
        if frame then B:PartyMark(frame, on and isTarget(frame, "party" .. i)) end
    end
    for i = 1, 41 do
        local frame = _G["DrakeishUI_RaidUnit" .. (i == 41 and "Pet" or i)]
        if frame then B:RaidMark(frame, on and isTarget(frame, frame.unit)) end
    end
end

S:Register({
    id = "unit.targetHighlight", name = "Highlight your target in party and raid frames", category = "Unit Frames",
    group = "Frames", type = "toggle", default = true, apply = markTargets,
    keywords = "target selected yellow glow border party raid highlight",
    desc = "A yellow glow around the party or raid frame of whoever you have targeted.",
})

local targets, since = CreateFrame("Frame"), 0
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PARTY_MEMBERS_CHANGED", "RAID_ROSTER_UPDATE",
    "PLAYER_ENTERING_WORLD" }) do
    targets:RegisterEvent(event)
end
targets:SetScript("OnEvent", markTargets)
-- Frames also appear, change units and change size on their own; look again a few times a second.
targets:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < .1 then return end
    since = 0
    markTargets()
end)
