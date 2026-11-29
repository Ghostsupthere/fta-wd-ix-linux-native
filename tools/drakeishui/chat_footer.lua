local _, addon = ...
local S = addon.Settings
local anchor, host = MinimalChatAnchor, UnifiedInfoFrame
if not anchor or not host then return end
local originalWidth, originalScale = host:GetWidth(), host:GetScale()
local originals, originalDrivers = {}, {}
for _, region in ipairs({host:GetRegions()}) do originals[region]=region:GetAlpha() end
for _, child in ipairs({host:GetChildren()}) do originalDrivers[child]=child:IsShown() end

local entries = {
    {"none","None"},{"zone","Zone"},{"time","Time"},{"itemLevel","Item Level"},{"durability","Durability"},
    {"gold","Gold"},{"bags","Bag space"},{"system","Latency and FPS"},{"memory","Memory"},
    {"coordinates","Coordinates"},{"coordsFPS","Coordinates and FPS"},{"xp","XP or reputation"},{"spec","Specialization"},
}
local function choices(values)
    local result = {}
    for _, row in ipairs(values) do result[#result+1]={value=row[1],name=row[2]} end
    return result
end
local names={}
for _, item in ipairs(entries) do names[item[1]]=item[2] end
local cfg, slots, savedCoordinates = {}, {}, nil
local labeledNow=true
local refresh
local function apply() refresh() end
local function option(key,label,kind,default,extra,group)
    local o=extra or {}
    o.id,o.name,o.type,o.default="footer."..key,label,kind,default
    o.category,o.group,o.apply,o.keywords="Chat",group or "Chat footer",apply,"chat footer data text "..label
    if o.choices then
        local valid={}
        for _, choice in ipairs(o.choices) do valid[choice.value]=true end
        o.validate=function(value) if valid[value] then return value end end
    end
    S:Register(o)
    cfg[key]=default
end
option("enabled","Enable configurable chat footer","toggle",true)
option("count","Footer slot count","slider",3,{min=2,max=3,step=1})
option("style","Footer text style","dropdown","labeled",{choices=choices({
    {"labeled","Labels and values"},{"compact","Compact"}
})})
option("zoneColor","Use zone PvP color with labels","toggle",true)
option("time","Footer clock format","dropdown","server24",{choices=choices({
    {"server24","Server 24-hour"},{"server12","Server 12-hour"},{"local24","Local 24-hour"},{"local12","Local 12-hour"}})})
option("opacity","Footer background opacity","slider",.85,{min=0,max=1,step=.01,desc="Opacity of the chat footer backdrop, border and shadow."})
local footerFonts = addon.FontChoices and addon.FontChoices({ { value = "inherit", name = "Inherit" } }) or
    choices({{"client","Client default"},{"inherit","Inherit"},{"expressway","Expressway"},{"calibri","Calibri"}})
local defaultSlots={"zone","time","coordsFPS"}
for i=1,3 do
    local group="Footer slot "..i
    local prefix=i.."."
    option(prefix.."entry","Readout","dropdown",defaultSlots[i],{choices=choices(entries)},group)
    option(prefix.."font","Readout font","font","client",{choices=footerFonts},group)
    option(prefix.."size","Readout font size","slider",11,{min=8,max=20,step=1},group)
    option(prefix.."color","Readout color","colour",{1,.85,0},nil,group)
    option(prefix.."action","On click","dropdown","auto",{choices=choices({
        {"auto","Readout default"},{"none","None"},{"character","Open Character"},{"bags","Open bags"},
        {"map","Open map"},{"talents","Open talents"}})},group)
    option(prefix.."tooltip","Show tooltip","toggle",true,nil,group)
end

local function clock()
    local h,m
    -- The WarcraftXL visual time option pins the client's game clock (GetGameTime) to a fixed hour, so a server
    -- clock would read the same time forever; show the computer's clock in that case.
    local pinned=WarcraftXL_GetVisualTime and WarcraftXL_GetVisualTime()
    if cfg.time:match("^local") or pinned then h,m=tonumber(date("%H")),tonumber(date("%M"))
    else h,m=GetGameTime() end
    if cfg.time:match("12$") then return ("%d:%02d %s"):format((h-1)%12+1,m,h<12 and "AM" or "PM") end
    return ("%02d:%02d"):format(h,m)
end
local function coordinates()
    if not (WorldMapFrame and WorldMapFrame:IsShown()) and SetMapToCurrentZone and GetPlayerMapPosition then
        SetMapToCurrentZone()
        local x,y=GetPlayerMapPosition("player")
        savedCoordinates=(x and y and (x>0 or y>0)) and ("%.1f, %.1f"):format(x*100,y*100) or nil
    end
    return savedCoordinates or "--"
end
local readers={
    zone=function() return GetRealZoneText() end,
    time=clock,
    itemLevel=function()
        local value=addon.GetAverageItemLevel and addon.GetAverageItemLevel("player")
        if value and value>0 then return ("iLvl %.1f"):format(value) end
        return "iLvl --"
    end,
    durability=function()
        local lowest
        for i=1,18 do
            local value,maximum=GetInventoryItemDurability(i)
            if maximum and maximum>0 then lowest=math.min(lowest or 1,value/maximum) end
        end
        return lowest and ("Dur %.0f%%"):format(lowest*100) or "Dur --"
    end,
    gold=function() return ("%dg"):format(math.floor(GetMoney()/10000)) end,
    bags=function()
        local used,total=0,0
        for i=0,NUM_BAG_SLOTS or 4 do
            used=used+(GetContainerNumFreeSlots(i) or 0)
            total=total+(GetContainerNumSlots(i) or 0)
        end
        return ("%d/%d free"):format(used,total)
    end,
    system=function() local _,_,lag=GetNetStats(); return ("%d ms / %.0f FPS"):format(lag or 0,GetFramerate()) end,
    memory=function()
        if not UpdateAddOnMemoryUsage or not GetAddOnMemoryUsage then return "Memory --" end
        UpdateAddOnMemoryUsage()
        local total=0
        for i=1,GetNumAddOns() do total=total+GetAddOnMemoryUsage(i) end
        return ("%.1f MB"):format(total/1024)
    end,
    coordinates=coordinates,
    coordsFPS=function()
        local format=labeledNow and "%.1f" or "%.0f FPS"
        return coordinates(), format:format(GetFramerate())
    end,
    xp=function()
        local faction,_,low,high,value=GetWatchedFactionInfo()
        if faction and high>low then return ("Rep %.0f%%"):format((value-low)*100/(high-low)) end
        local max=UnitXPMax("player")
        return max>0 and ("XP %.0f%%"):format(UnitXP("player")*100/max) or "XP --"
    end,
    spec=function()
        local best, points=nil,-1
        for i=1,GetNumTalentTabs() do
            local name,_,spent=GetTalentTabInfo(i)
            if spent and spent>points then best,points=name,spent end
        end
        return points>0 and best or "Unassigned"
    end,
}
local preferred={itemLevel="character",durability="character",bags="bags",coordinates="map",coordsFPS="map",zone="map",spec="talents"}
local labels={zone="Zone:",time="Time:",coordinates="Coords:",coordsFPS="Coords:"}
local zoneColors={
    friendly={.1,1,.1}, hostile={1,.1,.1}, contested={1,.7,0}, sanctuary={.4,.8,.94},
    arena={1,.1,.1}, combat={1,.1,.1}, neutral={1,1,1},
}
local function click(slot)
    if InCombatLockdown() then return end
    local action=slot.action=="auto" and preferred[slot.entry] or slot.action
    if action=="character" and ToggleCharacter then ToggleCharacter("PaperDollFrame")
    elseif action=="map" and ToggleWorldMap then ToggleWorldMap()
    elseif action=="bags" and OpenAllBags then OpenAllBags()
    elseif action=="talents" and ToggleTalentFrame then ToggleTalentFrame() end
end
local function makeSlot()
    local slot=CreateFrame("Button",nil,host)
    slot:SetHeight(19)
    slot.label=slot:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    slot.fs=slot:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    slot.extraLabel=slot:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    slot.extra=slot:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    slot:SetScript("OnClick",click)
    slot:SetScript("OnEnter",function(self)
        if not self.tooltip or not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText(names[self.entry])
        GameTooltip:AddLine(self.value or "",1,1,1)
        GameTooltip:Show()
    end)
    slot:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    slot:Hide()
    return slot
end

local function placeText(text, slot, value, x)
    if not value then text:Hide(); return x end
    text:SetText(value)
    text:ClearAllPoints()
    text:SetPoint("LEFT",slot,"LEFT",x,0)
    text:Show()
    return x+math.ceil(text:GetStringWidth())
end

-- Fills one slot's texts and returns its width, or nil when the readout has nothing to show.
local function fill(slot, labeled)
    local reader=readers[slot.entry]
    if not reader then return end
    labeledNow=labeled
    local value, extra=reader()
    if not value or value=="" then return end
    slot.value=extra and (value.."  "..extra) or value
    local x=placeText(slot.label,slot,labeled and labels[slot.entry] or nil,2)
    x=placeText(slot.fs,slot,value,x)
    local color=slot.color
    if labeled and cfg.zoneColor and slot.entry=="zone" then
        local zoneType=GetZonePVPInfo and GetZonePVPInfo() or "neutral"
        color=zoneColors[zoneType:lower()] or zoneColors.neutral
    end
    slot.fs:SetTextColor(unpack(color))
    if extra then
        x=placeText(slot.extraLabel,slot,labeled and "FPS:" or nil,x+6)
        x=placeText(slot.extra,slot,extra,x)
    else
        slot.extraLabel:Hide()
        slot.extra:Hide()
    end
    return x+2
end

-- Rounded backdrop, subtle shadow, and vertical slot dividers matching the DrakeishUI chrome.
local footerPanel, footerBg, footerShadow
local dividers = {}
local function ensureFooterChrome()
    if footerPanel or footerBg then return end
    if addon.CreateRoundedPanel then
        footerPanel = addon.CreateRoundedPanel(host, 5, 0, 0)
    else
        local pixel = "Interface\\Buttons\\WHITE8X8"
        footerBg = CreateFrame("Frame", nil, host)
        footerBg:SetFrameLevel(math.max(0, host:GetFrameLevel() - 1))
        footerBg:SetAllPoints(host)
        footerBg:SetBackdrop({ bgFile = pixel, edgeFile = pixel, edgeSize = 1 })
        footerShadow = CreateFrame("Frame", nil, host)
        footerShadow:SetFrameLevel(math.max(0, footerBg:GetFrameLevel() - 1))
        footerShadow:SetPoint("TOPLEFT", footerBg, "TOPLEFT", 0, 1)
        footerShadow:SetPoint("BOTTOMRIGHT", footerBg, "BOTTOMRIGHT", 0, -2)
        footerShadow:SetBackdrop({ bgFile = pixel })
    end
    for i = 1, 2 do
        local line = host:CreateTexture(nil, "OVERLAY")
        line:SetTexture(0.88, 0.74, 0.32, 0.95)
        line:SetWidth(1)
        line:Hide()
        local shade = host:CreateTexture(nil, "OVERLAY")
        shade:SetTexture(0, 0, 0, 0.85)
        shade:SetWidth(1)
        shade:Hide()
        dividers[i] = { line = line, shade = shade }
    end
end

local function updateFooterBackdrop()
    ensureFooterChrome()
    local alpha = tonumber(cfg.opacity)
    if alpha == nil then alpha = 0.85 end
    if footerPanel then
        footerPanel:SetFillColor(0.05, 0.045, 0.04, alpha)
        footerPanel:SetBorderColor(0.45, 0.38, 0.26, alpha > 0 and math.min(1, alpha + 0.12) or 0)
        footerPanel:SetShadowAlpha(alpha * 0.48)
    else
        footerBg:SetBackdropColor(0.05, 0.045, 0.04, alpha)
        footerBg:SetBackdropBorderColor(0.45, 0.38, 0.26, alpha > 0 and math.min(1, alpha + 0.12) or 0)
        footerShadow:SetBackdropColor(0, 0, 0, alpha * 0.48)
    end
end

-- Slots sit side by side centered in the footer bar. When the labelled text is wider than the chat panel the labels
-- are dropped; a slot is never hidden for lack of room (it runs past the panel instead).
local function render()
    if not cfg.enabled or not host:IsVisible() then return end
    updateFooterBackdrop()
    if footerPanel then footerPanel:Show() else footerBg:Show(); footerShadow:Show() end
    local width = host:GetWidth()
    if not width or width <= 0 then width = math.max(1, anchor:GetWidth() - 6) end
    local labeled=cfg.style=="labeled"
    local sizes={}
    local DIV_GAP = 10
    local contentWidth = 0
    for pass=1,2 do
        local total=0
        local shownCount=0
        for i,slot in ipairs(slots) do
            sizes[i]=i<=cfg.count and fill(slot,labeled) or nil
            if sizes[i] then
                if shownCount > 0 then total = total + DIV_GAP end
                total=total+sizes[i]
                shownCount=shownCount+1
            end
        end
        contentWidth = total
        if total + 8 <= width or not labeled then break end
        labeled=false
    end
    for _, div in ipairs(dividers) do div.line:Hide(); div.shade:Hide() end
    local offset = math.max(4, math.floor((width - contentWidth) / 2))
    local divIdx = 0
    local prevShown = false
    for i,slot in ipairs(slots) do
        if sizes[i] then
            if prevShown then
                divIdx = divIdx + 1
                local div = dividers[divIdx]
                if div then
                    local x = offset + math.floor(DIV_GAP / 2)
                    div.line:ClearAllPoints()
                    div.line:SetPoint("TOPLEFT", host, "TOPLEFT", x, -3)
                    div.line:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", x, 3)
                    div.line:Show()
                    div.shade:ClearAllPoints()
                    div.shade:SetPoint("TOPLEFT", host, "TOPLEFT", x + 1, -3)
                    div.shade:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", x + 1, 3)
                    div.shade:Show()
                end
                offset = offset + DIV_GAP
            end
            slot:ClearAllPoints()
            slot:SetPoint("LEFT",host,"LEFT",offset,0)
            slot:SetWidth(sizes[i])
            slot:Show()
            offset=offset+sizes[i]
            prevShown = true
        else slot:Hide() end
    end
end

local elapsed=0
local ticker=CreateFrame("Frame",nil,host)
ticker:Hide()
ticker:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed>=1 then elapsed=0;render() end
end)
local oldPosition=DrakeishUI_PositionChatInfo
DrakeishUI_PositionChatInfo=function()
    if cfg.enabled then
        host:SetScale(anchor:GetScale())
        host:SetHeight(20)
        host:SetWidth(math.max(1, anchor:GetWidth() - 6))
        host:ClearAllPoints()
        host:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 3, 1)
        host:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", -3, 1)
        render()
    elseif oldPosition then
        oldPosition()
    end
end
if anchor.HookScript then
    anchor:HookScript("OnSizeChanged", function()
        if cfg.enabled then DrakeishUI_PositionChatInfo() end
    end)
    anchor:HookScript("OnShow", function()
        if cfg.enabled then DrakeishUI_PositionChatInfo() end
    end)
end
refresh=function()
    for key in pairs(cfg) do cfg[key]=S:Get("footer."..key) end
    for region, alpha in pairs(originals) do region:SetAlpha(cfg.enabled and 0 or alpha) end
    for child, shown in pairs(originalDrivers) do if cfg.enabled or not shown then child:Hide() else child:Show() end end
    if not cfg.enabled then
        for _, slot in ipairs(slots) do slot:Hide() end
        for _, div in ipairs(dividers) do div.line:Hide(); div.shade:Hide() end
        if footerPanel then footerPanel:Hide() end
        if footerBg then footerBg:Hide() end
        if footerShadow then footerShadow:Hide() end
        ticker:Hide()
        host:SetScale(originalScale);host:SetWidth(originalWidth)
        if oldPosition then oldPosition() end
        return
    end
    for i=1,3 do
        local slot=slots[i] or makeSlot()
        slots[i]=slot
        local prefix=i.."."
        slot.entry,slot.action,slot.tooltip=cfg[prefix.."entry"],cfg[prefix.."action"],cfg[prefix.."tooltip"]
        slot.color=cfg[prefix.."color"]
        local fontKey=cfg[prefix.."font"]
        local font = addon.ResolveFontPath and addon.ResolveFontPath(fontKey, "Fonts\\FRIZQT__.TTF") or
                   (fontKey=="expressway" and addon._dir.."expressway.ttf" or
                    fontKey=="calibri" and addon._dir.."Calibri1.ttf" or "Fonts\\FRIZQT__.TTF")
        for _, text in ipairs({slot.label,slot.fs,slot.extraLabel,slot.extra}) do
            if fontKey=="inherit" and addon.Appearance then addon.Appearance:ApplyFont(text,"chat",font,cfg[prefix.."size"],"")
            else text:SetFont(font,cfg[prefix.."size"],"") end
            text:SetShadowOffset(1,-1)
            text:SetShadowColor(0,0,0,.7)
        end
        slot.label:SetTextColor(1,1,1)
        slot.extraLabel:SetTextColor(1,1,1)
        slot.extra:SetTextColor(unpack(slot.color))
    end
    DrakeishUI_PositionChatInfo()
    ticker:Show()
end
addon.RefreshChatFooter=function() if S:IsReady() then refresh() end end
host:HookScript("OnShow",render)
