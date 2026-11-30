local _, addon = ...
local S = addon.Settings
local groups = {
    { "player", "Player", "Unit Frames", true },
    { "party", "Party", "Party and Raid" }, { "raid", "Full raid cells", "Party and Raid", true },
    { "raidThin", "Thin raid cells", "Party and Raid", true }, { "pet", "Pet", "Unit Frames" },
    { "target", "Target", "Unit Frames" }, { "targettarget", "Target of target", "Unit Frames" },
    { "focus", "Focus", "Unit Frames" }, { "focustarget", "Focus target", "Unit Frames", true },
    { "boss", "Boss", "Unit Frames" }, { "arena", "Arena", "Unit Frames" },
}
local entries, byFrame = {}, {}
local keys = {"health","power","format","short","separator","font","size","outline",
              "align","valAnchor","valX","valY","healthColor","powerColor","hideFull","hideZero","hideDead","hideOffline",
              "nameMode","nameFont","nameSize","nameOutline","nameAnchor","nameX","nameY"}
local get, render
local enabled
local function refresh()
    enabled = S:Get("unit.enabled")
    for _, entry in ipairs(entries) do
        entry.style = nil
        render(entry)
    end
    -- Party names are cut to fit the frame: measure them again with the new text.
    if DrakeishUI_RefreshPartyFrames and not InCombatLockdown() then DrakeishUI_RefreshPartyFrames() end
end
local function choices(...)
    local args, result = {...}, {}
    for i=1,#args,2 do result[#result+1] = {value=args[i], name=args[i+1]} end
    return result
end
local function register(id, name, category, group, kind, default, extra)
    local option = extra or {}
    option.id, option.name, option.category, option.group = id, name, category, group
    option.type, option.default, option.apply = kind, default, refresh
    option.keywords = "health mana power energy text " .. group
    if option.choices then
        local valid = {}
        for _, choice in ipairs(option.choices) do valid[choice.value] = true end
        option.validate = function(value) if valid[value] then return value end end
    end
    S:Register(option)
end
register("unit.enabled", "Custom unit values", "Unit Frames", "Unit values", "toggle", true)
local fontList = addon.FontChoices and addon.FontChoices({ { value = "inherit", name = "Inherit" } }) or
    choices("inherit","Inherit", "client","Client default","expressway","Expressway")
local anchorList = choices("TOPLEFT","Top left","TOP","Top","TOPRIGHT","Top right",
    "LEFT","Left","CENTER","Center","RIGHT","Right",
    "BOTTOMLEFT","Bottom left","BOTTOM","Bottom","BOTTOMRIGHT","Bottom right")
local nameAnchorList = choices("legacy","Existing position","TOPLEFT","Top left","TOP","Top","TOPRIGHT","Top right",
    "LEFT","Left","CENTER","Center","RIGHT","Right",
    "BOTTOMLEFT","Bottom left","BOTTOM","Bottom","BOTTOMRIGHT","Bottom right")

for _, group in ipairs(groups) do
    local id, title, category, legacy = unpack(group)
    local prefix = "unit." .. id .. "."
    local function option(key, name, kind, default, extra)
        register(prefix..key, name, category, title, kind, default, extra)
    end
    local modes = choices("always","Always", "hover","Mouse-over", "never","Never", "legacy","Existing behavior")
    option("health", "Health text", "dropdown", legacy and "legacy" or "always", {choices=modes})
    option("power", "Power text", "dropdown", legacy and "legacy" or "always", {choices=modes})
    option("format", "Value format", "dropdown", "current", {choices=choices("current","Current","max","Current / max",
        "percent","Percent","both","Current + percent","deficit","Deficit")})
    option("short", "Compact numbers", "toggle", true)
    option("separator", "Value separator", "text", " / ", {maxLength=8})
    option("font", "Value font", "font", "inherit", {choices=fontList})
    option("size", "Value font size", "slider", legacy and 9 or 11, {min=8,max=24,step=1})
    option("outline", "Value outline", "dropdown", "OUTLINE", {choices=choices("","None","OUTLINE","Outline","THICKOUTLINE","Thick outline")})
    option("align", "Value alignment", "dropdown", "CENTER", {choices=choices("LEFT","Left","CENTER","Center","RIGHT","Right")})
    option("valAnchor", "Value anchor point", "dropdown", "CENTER", {choices=anchorList})
    option("valX", "Value horizontal offset", "slider", 0, {min=-80,max=80,step=1})
    option("valY", "Value vertical offset", "slider", 0, {min=-40,max=40,step=1})
    option("healthColor", "Health class color", "toggle", false)
    option("powerColor", "Color power by resource", "toggle", false)
    option("hideFull", "Hide at full", "toggle", false)
    option("hideZero", "Hide at zero", "toggle", false)
    option("hideDead", "Hide when dead", "toggle", false)
    option("hideOffline", "Hide when offline", "toggle", false)
    option("nameMode", "Name visibility", "dropdown", "legacy", {choices=modes})
    option("nameFont", "Name font", "font", "inherit", {choices=fontList})
    option("nameSize", "Name font size (0 keeps current)", "slider", 0, {min=0,max=24,step=1,validate=function(n)
        if type(n)~="number" or n~=n or math.abs(n)==math.huge then return end
        if n==0 then return 0 end
        return math.floor(math.max(8,math.min(24,n))+.5)
    end})
    option("nameOutline", "Name outline", "dropdown", "legacy", {choices=choices("legacy","Existing outline","","None","OUTLINE","Outline","THICKOUTLINE","Thick outline")})
    option("nameAnchor", "Name anchor point", "dropdown", "legacy", {choices=nameAnchorList})
    option("nameX", "Name horizontal offset", "slider", 0, {min=-80,max=80,step=1})
    option("nameY", "Name vertical offset", "slider", 0, {min=-40,max=40,step=1})
end

local function short(value)
    local abs = math.abs(value)
    if abs >= 1000000 then return ("%.1fm"):format(value/1000000) end
    if abs >= 1000 then return ("%.1fk"):format(value/1000) end
    return tostring(value)
end

local function valueText(current, maximum, style)
    local format = style.format
    local number = style.short and short or tostring
    local percent = math.floor(current/maximum*100+.5)
    if format == "max" then return number(current)..style.separator..number(maximum) end
    if format == "percent" then return percent.."%" end
    if format == "both" then return number(current)..style.separator..percent.."%" end
    if format == "deficit" then return number(current-maximum) end
    return number(current)
end

local function styleFor(entry)
    local group = entry.group
    if group == "raid" and DrakeishUI_GetRaidFrameStyle and DrakeishUI_GetRaidFrameStyle() == 2 then group = "raidThin" end
    if entry.style and entry.style.group == group then return entry.style end
    local style = { group = group }
    local prefix = "unit."..group.."."
    for _, key in ipairs(keys) do
        style[key] = S:Get(prefix..key)
    end
    entry.style = style
    return style
end

local function stock(entry, key, suppress)
    local fonts = entry[key.."Stock"] or {}
    for _, font in ipairs(fonts) do
        local alpha = entry.alpha[font]
        if suppress and alpha == nil then
            entry.alpha[font] = font:GetAlpha()
            font:SetAlpha(0)
        elseif not suppress and alpha ~= nil then
            font:SetAlpha(alpha)
            entry.alpha[font] = nil
        end
    end
end

-- A unit's own value setting once it differs from its default; until then "Unit frame text" decides.
local function chosen(style, key)
    local option = S.byID["unit." .. style.group .. "." .. key]
    if option and style[key] ~= option.default then return style[key] end
end

local function valueRegion(entry, key, bar)
    local fs = entry[key.."Text"]
    if fs then
        if fs.drakeishBar ~= bar then
            local overlay = fs:GetParent()
            overlay:ClearAllPoints()
            overlay:SetAllPoints(bar)
            fs.drakeishBar = bar
            entry[key.."Look"] = nil
        end
        return fs
    end
    local overlay = CreateFrame("Frame", nil, entry.frame)
    overlay:EnableMouse(false)
    overlay:SetAllPoints(bar)
    overlay:SetFrameLevel(math.max(bar:GetFrameLevel(), entry.frame:GetFrameLevel())+8)
    fs = overlay:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(false) end
    fs.drakeishBar = bar
    entry[key.."Text"] = fs
    return fs
end

local function paint(entry, key, style, unit, blocked)
    local separatePower = entry.raid and key == "power" and entry.frame.drakeishPowerBar
    local totPower = key == "power" and entry.frame == TargetFrameToT and DragonflightUIToTManaBar
    local bar = (separatePower or totPower)
    if not bar or not bar:IsShown() then bar = entry[key] end
    if not bar then return end
    local mode = enabled and style[key] or "legacy"
    stock(entry, key, mode ~= "legacy")
    local fs = entry[key.."Text"]
    if blocked or mode == "never" or mode == "legacy" or (mode == "hover" and not entry.hover) or not bar:IsVisible() then
        if fs then fs:Hide() end
        return
    end
    local current, maximum
    if key == "health" then current, maximum = UnitHealth(unit), UnitHealthMax(unit)
    else current, maximum = UnitPower(unit), UnitPowerMax(unit) end
    if not maximum or maximum <= 0 or (style.hideFull and current >= maximum) or (style.hideZero and current == 0) then
        if fs then fs:Hide() end
        return
    end
    fs = valueRegion(entry, key, bar)
    local color
    if key == "health" and style.healthColor then
        local _, class = UnitClass(unit)
        color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    elseif key == "power" and style.powerColor and PowerBarColor then
        local index, token = UnitPowerType(unit)
        color = PowerBarColor[token] or PowerBarColor[index]
    end
    local height, width = bar:GetHeight(), bar:GetWidth()
    local anchor, x, y = style.valAnchor or "CENTER", style.valX or 0, style.valY or 0
    if entry.raid and bar ~= separatePower then
        width = width*.46
        height = height/2
        if style.valAnchor == "CENTER" and (style.valX or 0) == 0 and (style.valY or 0) == 0 then
            anchor, x, y = "RIGHT", -2, key == "health" and height/2 or -height/2
        end
    end
    local size = math.max(5, math.min(style.size, math.floor(height+1)))
    width = math.max(1, width-4)
    local look = entry[key.."Look"]
    local appearance = addon.Appearance
    local font = addon.ResolveFontPath and addon.ResolveFontPath(style.font, STANDARD_TEXT_FONT) or
        (style.font == "expressway" and addon._dir.."expressway.ttf" or STANDARD_TEXT_FONT)
    local revision = appearance and appearance.revision
    if not look or look.style ~= style or look.w ~= width or look.h ~= height or look.rev ~= revision then
        fs:ClearAllPoints()
        fs:SetPoint(anchor, fs:GetParent(), anchor, x, y)
        fs:SetJustifyH(style.align)
        fs:SetHeight(height)
        entry[key.."Look"] = { style=style,w=width,h=height,rev=revision }
        look = entry[key.."Look"]
    end
    local valueChanged=look.current~=current or look.maximum~=maximum
    if valueChanged then
        local value=valueText(current,maximum,style)
        fs:SetWidth(0)
        if appearance and style.font == "inherit" then
            appearance:SetOwn(fs, { size = chosen(style, "size") and size, flags = chosen(style, "outline") })
            size = appearance:ApplyFont(fs,"units",font,size,style.outline,math.floor(height+1))
        else fs:SetFont(font,size,style.outline) end
        fs:SetText(value)
        local measured = fs:GetStringWidth()
        if measured > width then
            local fit = math.max(4,math.floor(size*width/measured))
            local actualFont, _, flags = fs:GetFont()
            fs:SetFont(actualFont or font,fit,flags or style.outline)
        end
        fs:SetWidth(width)
        look.current,look.maximum=current,maximum
    end
    local r,g,b
    if color then r,g,b=color.r,color.g,color.b end
    if look.r~=r or look.g~=g or look.b~=b or look.changed==nil then
        if color then
            if appearance then appearance:ReleaseColor(fs) end
            fs:SetTextColor(r,g,b)
        else
            fs:SetTextColor(1,1,1)
            if appearance then appearance:ApplyColor(fs,"units") end
        end
        look.r,look.g,look.b,look.changed=r,g,b,true
    end
    fs:Show()
end

local function nameRegionFor(entry)
    if entry.nameFS then return entry.nameFS end
    local f = entry.frame
    local n = f and f.GetName and f:GetName()
    local fs = (type(f.name) == "table" and f.name.GetFont and f.name) or
               (type(f.nameText) == "table" and f.nameText.GetFont and f.nameText) or nil
    if not fs and n then
        if n == "PlayerFrame" then fs = _G.PlayerName
        elseif n == "PetFrame" then fs = _G.PetName
        else fs = _G[n .. "TextureFrameName"] or _G[n .. "Name"] end
    end
    if not (type(fs) == "table" and fs.GetFont) then return nil end
    entry.nameFS = fs
    return fs
end

-- Other code anchors names too: bar sizes, raid layouts and the game's own frame updates. We keep what it last
-- asked for, so offsets start from there, and put ours back.
local function placeName(entry)
    local fs, want = entry.nameFS, entry.namePos
    if not want then return end
    entry.placing = true
    fs:ClearAllPoints()
    if want.anchor then
        fs:SetPoint(want.anchor, entry.health or entry.frame, want.anchor, want.x, want.y)
    else
        for _, point in ipairs(entry.nameHome) do
            fs:SetPoint(point[1], point[2] or fs:GetParent(), point[3], (point[4] or 0) + want.x, (point[5] or 0) + want.y)
        end
    end
    entry.placing = nil
end

local function watchName(entry, fs)
    if entry.nameHome then return end
    entry.nameHome = {}
    for i = 1, fs:GetNumPoints() do entry.nameHome[i] = { fs:GetPoint(i) } end
    hooksecurefunc(fs, "ClearAllPoints", function()
        if not entry.placing then entry.nameHome = {} end
    end)
    hooksecurefunc(fs, "SetPoint", function(_, name)
        if entry.placing then return end
        for i = 1, fs:GetNumPoints() do
            local point = { fs:GetPoint(i) }
            if point[1] == tostring(name):upper() then
                local slot = #entry.nameHome + 1
                for n, old in ipairs(entry.nameHome) do
                    if old[1] == point[1] then slot = n end
                end
                entry.nameHome[slot] = point
            end
        end
        placeName(entry)
    end)
end

local function placeNameBy(entry, fs, style)
    local chosenAnchor = style.nameAnchor and style.nameAnchor ~= "legacy" and style.nameAnchor or nil
    local x, y = style.nameX or 0, style.nameY or 0
    local want = enabled and (chosenAnchor or x ~= 0 or y ~= 0)
    if not (want or entry.namePos) or not fs.GetNumPoints then return end
    watchName(entry, fs)
    if want then
        entry.namePos = { anchor = chosenAnchor, x = x, y = y }
        placeName(entry)
    else
        entry.namePos = nil
        entry.placing = true
        fs:ClearAllPoints()
        for _, point in ipairs(entry.nameHome) do fs:SetPoint(unpack(point, 1, 5)) end
        entry.placing = nil
    end
    -- With a chosen anchor the text has to hug the same side of its box.
    local side = want and chosenAnchor and (chosenAnchor:match("LEFT") or chosenAnchor:match("RIGHT") or "CENTER")
    if side and fs.GetJustifyH then
        entry.nameJustify = entry.nameJustify or fs:GetJustifyH()
        fs:SetJustifyH(side)
    elseif entry.nameJustify then
        fs:SetJustifyH(entry.nameJustify)
        entry.nameJustify = nil
    end
end

local function paintName(entry, style)
    local fs = nameRegionFor(entry)
    if not fs then return end
    local own
    if enabled then
        local font = style.nameFont and style.nameFont ~= "inherit" and addon.ResolveFontPath and
            addon.ResolveFontPath(style.nameFont) or nil
        local size = (style.nameSize or 0) > 0 and style.nameSize or nil
        local flags = nil
        if style.nameOutline and style.nameOutline ~= "legacy" then flags = style.nameOutline end
        if font or size or flags then own = { font = font, size = size, flags = flags } end
    end
    local mode = enabled and style.nameMode or "legacy"

    if not entry.nameOrig and (own or mode ~= "legacy") then
        local font, size, flags = fs:GetFont()
        entry.nameOrig = { font = font, size = size, flags = flags, alpha = fs:GetAlpha() }
    end
    local orig = entry.nameOrig
    if orig then
        if mode == "never" or (mode == "hover" and not entry.hover) then
            fs:SetAlpha(0)
        else
            fs:SetAlpha(orig.alpha or 1)
        end
        if own or entry.nameFontApplied then
            if addon.Appearance then
                addon.Appearance:SetOwn(fs, own)
                addon.Appearance:ApplyFont(fs, "units")
            else
                local chosenFont = own or {}
                fs:SetFont(chosenFont.font or orig.font, chosenFont.size or orig.size or 11,
                    chosenFont.flags or orig.flags or "")
            end
            entry.nameFontApplied = own and true or nil
        end
    end

    placeNameBy(entry, fs, style)
end

-- The player and pet frames change places while riding a vehicle.
local function unitOf(entry)
    if entry.frame == PlayerFrame or entry.frame == PetFrame then return entry.frame.unit or entry.unit end
    return entry.unit or entry.frame.unit
end

render = function(entry)
    local unit = unitOf(entry)
    local style = styleFor(entry)
    local blocked = not entry.frame:IsVisible() or not unit or not UnitExists(unit) or
        (style.hideDead and UnitIsDeadOrGhost(unit)) or (style.hideOffline and not UnitIsConnected(unit))
    paint(entry,"health",style,unit,blocked)
    paint(entry,"power",style,unit,blocked)
    paintName(entry,style)
    local name=entry.raid and entry.frame.nameText
    if name then
        local custom=enabled and ((style.health~="legacy" and style.health~="never") or
                                  (style.power~="legacy" and style.power~="never"))
        local layout=custom and "custom" or "existing"
        if entry.nameLayout~=layout or entry.nameGroup~=style.group then
            if custom or entry.nameLayout=="custom" or entry.redoName then
                name:ClearAllPoints()
                if custom then
                    name:SetPoint("TOPLEFT",entry.health,"TOPLEFT",3,-2)
                    name:SetPoint("RIGHT",entry.health,"CENTER",-3,0)
                elseif DrakeishUI_GetRaidFrameStyle and DrakeishUI_GetRaidFrameStyle()==2 then
                    name:SetPoint("LEFT",entry.health,"LEFT",3,0)
                    name:SetPoint("RIGHT",entry.health,"RIGHT",-3,0)
                else
                    name:SetPoint("TOPLEFT",entry.health,"TOPLEFT",3,-2)
                    name:SetPoint("RIGHT",entry.frame.healthText,"LEFT",-2,0)
                end
            end
            entry.nameLayout,entry.nameGroup,entry.redoName=layout,style.group,nil
        end
    end
end

-- The game sends no health or power events for the "target of" units; it only moves their
-- bars. Their text follows the bars.
local followsBars = { targettarget = true, focustarget = true }
local function followBars(entry)
    local function update() if S:IsReady() then render(entry) end end
    for _, bar in ipairs({ entry.health, entry.power }) do bar:HookScript("OnValueChanged", update) end
end

local function adopt(frame, unit, group, health, power, healthStock, powerStock, raid)
    if not frame or not health or byFrame[frame] then return end
    local entry = { frame=frame,unit=unit,group=group,health=health,power=power,raid=raid,
        healthStock=healthStock,powerStock=powerStock,alpha={} }
    entries[#entries+1], byFrame[frame] = entry, entry
    frame:HookScript("OnEnter",function() entry.hover=true; if S:IsReady() then render(entry) end end)
    frame:HookScript("OnLeave",function() entry.hover=false; if S:IsReady() then render(entry) end end)
    frame:HookScript("OnShow",function() if S:IsReady() then render(entry) end end)
    if followsBars[group] then followBars(entry) end
    if S:IsReady() then render(entry) end
end

local function stockFonts(frame, bar, kind)
    local found = {}
    local base = bar and bar:GetName()
    for _, suffix in ipairs({"Text","TextLeft","TextRight"}) do
        local fs = (base and _G[base..suffix]) or frame[kind..suffix] or (bar and bar[suffix])
        if fs then found[#found+1] = fs end
        local name = frame:GetName()
        local extra = name and _G[name.."TextureFrame"..kind..suffix]
        if extra and extra ~= fs then found[#found+1] = extra end
    end
    local custom = frame[frame:GetName()..kind.."Text"]
    if custom then found[#found+1] = custom end
    return found
end

local function named(name, unit, group)
    local f = _G[name]
    if not f or byFrame[f] then return end
    local health = _G[name.."HealthBar"] or f.healthbar or f.healthBar
    local power = _G[name.."ManaBar"] or f.manabar or f.powerBar
    if health then adopt(f,unit,group,health,power,stockFonts(f,health,"HealthBar"),stockFonts(f,power,"ManaBar")) end
end

local function discover()
    named("PlayerFrame","player","player")
    named("TargetFrame","target","target")
    named("TargetFrameToT","targettarget","targettarget")
    named("FocusFrame","focus","focus")
    named("FocusFrameToT","focustarget","focustarget")
    named("PetFrame","pet","pet")
    for i=1,5 do
        named("Boss"..i.."TargetFrame","boss"..i,"boss")
        named("ArenaEnemyFrame"..i,"arena"..i,"arena")
    end
    for i=1,4 do
        local f = _G["CustomPartyFrame"..i]
        if f then adopt(f,"party"..i,"party",f.healthBar,f.powerBar,{f.healthText},{f.powerText}) end
    end
    for i=1,41 do
        local f = _G["DrakeishUI_RaidUnit"..(i==41 and "Pet" or i)]
        if f then adopt(f,nil,i==41 and "pet" or "raid",f.health,f.health,{f.healthText},{f.powerText},true) end
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD","ADDON_LOADED","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED",
    "PARTY_MEMBERS_CHANGED","RAID_ROSTER_UPDATE","UNIT_PET","INSTANCE_ENCOUNTER_ENGAGE_UNIT","ARENA_OPPONENT_UPDATE",
    "UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_MANA","UNIT_RAGE","UNIT_ENERGY","UNIT_FOCUS","UNIT_RUNIC_POWER",
    "UNIT_MAXMANA","UNIT_MAXRAGE","UNIT_MAXENERGY","UNIT_MAXFOCUS","UNIT_MAXRUNIC_POWER",
    "UNIT_DISPLAYPOWER","UNIT_CONNECTION","UNIT_TARGET","PLAYER_FLAGS_CHANGED"}) do pcall(events.RegisterEvent,events,event) end
events:SetScript("OnEvent",function(_,event,unit)
    if not S:IsReady() then return end
    local unitEvent=event:match("^UNIT_")
    if not unitEvent or event=="UNIT_PET" then discover() end
    for _, entry in ipairs(entries) do
        local token = unitOf(entry)
        if not unitEvent or token==unit or event=="UNIT_PET" or
            (event=="UNIT_TARGET" and (unit=="target" and token=="targettarget" or
                unit=="focus" and token=="focustarget")) then render(entry) end
    end
end)
addon.RefreshUnitValues = function() if S:IsReady() then discover(); refresh() end end
if DrakeishUI_UpdateRaidFrames then
    hooksecurefunc("DrakeishUI_UpdateRaidFrames", function()
        if not S:IsReady() then return end
        discover()
        for _, entry in ipairs(entries) do
            if entry.raid then
                if entry.nameLayout=="custom" then entry.nameLayout=nil;entry.redoName=true end
                render(entry)
            end
        end
    end)
end
