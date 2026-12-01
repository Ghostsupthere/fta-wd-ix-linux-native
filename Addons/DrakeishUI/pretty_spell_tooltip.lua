-- FTA addition: the "pretty" tooltip for spells, drawn with the shared pieces in pretty_tooltip.lua.
-- Shows the spell icon, bold name and rank in a shaded arcane-blue header, cast/cost/range details and
-- description below a star divider, and the Spell ID while Alt is held.
local _, addon = ...
local S, pretty = addon.Settings, addon.PrettyTooltip
if not (pretty and pretty.states) then return end

local kit = pretty.kit
local plain, height, texture = kit.plain, kit.height, kit.texture
local SPELL_COLOR = { .38, .66, .98 }
local TITLE_COLOR = { 1, 1, 1 }
local RANK_COLOR = { .71, .68, .62 }
local GREY = { .6, .62, .66 }

S:Register({ id = "tooltip.prettySpells", name = "Pretty spell tooltips", category = "Tooltips",
    group = "Style", type = "toggle", default = true, keywords = "spell ability icon rank frame pretty",
    desc = "The same metal frame for spells with the spell icon, shaded header and star divider. Hold Alt for the spell ID.",
    apply = function() pretty.Refresh() end })

local function build(frame, st)
    if not st.spellArt then
        st.spellArt = {
            icon = texture(frame, "ARTWORK"),
            iconOutline = kit.newOutline(frame),
            divider = kit.newDivider(frame),
            spellID = kit.fontString(frame),
        }
    end
    return st.spellArt
end

local function hideArt(art)
    art.icon:Hide()
    for _, t in ipairs(art.iconOutline) do t:Hide() end
    kit.hideDivider(art.divider)
    art.spellID:Hide()
end

local function capture(frame, st)
    local name, rank, id = frame:GetSpell()
    if not (name or id) then return end
    local icon
    if GetSpellInfo then
        local _, _, tex = GetSpellInfo(id or name)
        icon = tex
    end
    st.info = { name = name, rank = rank, id = id, icon = icon }
end

local function read(frame, u)
    local name = frame:GetName()
    local inset = kit.lineIcons(frame, u)
    local model = { lines = {}, meta = {}, body = {}, hidden = {} }
    for index = 1, frame:NumLines() do
        local left, right = _G[name .. "TextLeft" .. index], _G[name .. "TextRight" .. index]
        local line = { left = left, right = right, inset = inset[left] or 0,
            hasRight = right:IsShown() and plain(right) ~= "" }
        line.text = plain(left)
        model.lines[index] = line
        if index == 1 then
            model.title = line
        elseif index > 1 and (line.text == "SpellID:" or line.text:match("^Spell ID:%s*")) then
            -- Another addon's ID row: hidden here, the ID has its own row while Alt is held.
            model.hidden[#model.hidden + 1] = line
        elseif line.text == "" and not line.hasRight then
            model.hidden[#model.hidden + 1] = line
            if #model.body > 0 then model.body[#model.body + 1] = { gap = true } end
        elseif #model.body == 0 and index <= 4 and (line.hasRight or #line.text <= 36) then
            -- Short lines right under the spell name (mana/rage cost, range, cast time, cooldown, requires)
            local r, g, b = left:GetTextColor()
            local isGoldDesc = r > .9 and g > .7 and b < .25 and #line.text > 28
            if isGoldDesc then
                model.body[#model.body + 1] = line
            else
                model.meta[#model.meta + 1] = line
            end
        else
            model.body[#model.body + 1] = line
        end
    end
    return model
end

local function style(frame, st)
    if not st.info then capture(frame, st) end
    local info = st.info
    if not info or frame:NumLines() < 1 then return false end

    local base = kit.prepare(frame, st, "spell")
    local art = build(frame, st)
    hideArt(art)
    local name = frame:GetName()
    local u = kit.metrics(frame)
    local model = read(frame, u)

    kit.boldTitle(st, model.title.left)
    model.title.left:SetTextColor(TITLE_COLOR[1], TITLE_COLOR[2], TITLE_COLOR[3])
    if model.title.hasRight then
        model.title.right:SetTextColor(RANK_COLOR[1], RANK_COLOR[2], RANK_COLOR[3])
    end

    for _, line in ipairs(model.lines) do
        line.left:SetAlpha(1)
        line.right:SetAlpha(1)
        line.left:SetWidth(0)
    end

    local iconSize = info.icon and u(36) or 0
    local iconGap = info.icon and u(10) or 0
    local textOffset = iconSize + iconGap
    local content, gap, wrapLimit = u(220), u(20), u(310)
    local function need(value) content = math.max(content, value) end

    local titleW = textOffset + model.title.left:GetStringWidth()
    if model.title.hasRight then titleW = titleW + gap + model.title.right:GetStringWidth() end
    need(titleW + u(4))

    local function measure(line, extra)
        if line.gap then return end
        local value = (extra or 0) + line.inset + line.left:GetStringWidth()
        if line.hasRight then value = value + gap + line.right:GetStringWidth() end
        if line.hasRight or value <= wrapLimit then need(value) else need(wrapLimit) end
    end
    for _, line in ipairs(model.meta) do measure(line, textOffset) end
    local hasBody = false
    for _, line in ipairs(model.body) do
        measure(line, 0)
        if not line.gap then hasBody = true end
    end

    local showID = info.id and info.id > 0 and IsAltKeyDown()
    if showID then
        local file, size, flags = _G[name .. "TextLeft1"]:GetFont()
        local second = _G[name .. "TextLeft2"]
        if second and second:GetFont() then file, size, flags = second:GetFont() end
        if file then art.spellID:SetFont(file, math.max(8, (size or 12) - 1), flags or "") end
        art.spellID:SetText("Spell ID " .. info.id)
        art.spellID:SetTextColor(GREY[1], GREY[2], GREY[3])
        need(art.spellID:GetStringWidth())
    end

    local pad = u(16)
    local place, hide, row = kit.lineTools(frame, pad, content, u)
    for _, line in ipairs(model.hidden) do hide(line) end

    -- Header: spell icon on left, bold name + rank + cast/cost lines on right.
    local top = u(14)
    if info.icon then
        local edge = u(1)
        art.icon:SetTexture(info.icon)
        art.icon:SetTexCoord(.07, .93, .07, .93)
        art.icon:ClearAllPoints()
        art.icon:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + edge, -(top + edge))
        art.icon:SetWidth(iconSize - 2 * edge)
        art.icon:SetHeight(iconSize - 2 * edge)
        art.icon:Show()
        kit.placeOutline(frame, art.iconOutline, pad, top, iconSize, iconSize, edge,
            SPELL_COLOR[1], SPELL_COLOR[2], SPELL_COLOR[3])
    end

    local textY = top
    place(model.title, pad + textOffset, textY)
    if model.title.hasRight then
        model.title.right:ClearAllPoints()
        model.title.right:SetPoint("TOPRIGHT", frame, "TOPLEFT", pad + content, -textY)
    end
    textY = textY + height(model.title) + u(3)
    for _, line in ipairs(model.meta) do
        place(line, pad + textOffset, textY)
        if line.hasRight then
            line.right:ClearAllPoints()
            line.right:SetPoint("TOPRIGHT", frame, "TOPLEFT", pad + content, -textY)
        end
        textY = textY + height(line) + u(2)
    end

    local y = math.max(top + iconSize, textY)
    local headerBottom = y + u(8)
    y = headerBottom + u(6)
    local start = y

    if hasBody then
        y = kit.drawDivider(frame, art.divider, pad, y, content, u)
        y = kit.bodyRows(model.body, y, row, u)
    end

    if showID then
        y = y + u(5)
        art.spellID:ClearAllPoints()
        art.spellID:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
        art.spellID:Show()
        y = y + art.spellID:GetHeight()
    end

    local headerOnly = y == start
    frame:SetWidth(content + 2 * pad)
    frame:SetHeight(headerOnly and headerBottom + u(3) or y + u(12))
    kit.decorate(frame, base, u, headerBottom, SPELL_COLOR, SPELL_COLOR)
    if headerOnly then base.body:Hide() end
    return true
end

pretty.kinds.spell = {
    option = "tooltip.prettySpells",
    style = style,
    restore = function(_, st)
        if st.spellArt then hideArt(st.spellArt) end
    end,
}

for _, tipName in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
    local frame = _G[tipName]
    if frame and pretty.states[frame] then
        frame:HookScript("OnTooltipSetSpell", function(self)
            local st = pretty.states[self]
            st.kind = "spell"
            capture(self, st)
        end)
    end
end
