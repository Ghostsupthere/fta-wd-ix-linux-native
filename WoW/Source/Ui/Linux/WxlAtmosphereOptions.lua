-- Lives in the Video options window, as a sub-page under Effects.
if WXLNativeAtmospherePanel or not (VideoOptionsFrame and OptionsFrame_AddCategory) then return end

local panel = CreateFrame("Frame", "WXLNativeAtmospherePanel", VideoOptionsFramePanelContainer)
panel.name = "Visuals & Guidance"
panel.parent = (VideoOptionsEffectsPanel and VideoOptionsEffectsPanel.name) or EFFECTS_LABEL
panel:Hide()

local scroll = CreateFrame("ScrollFrame", "WXLNativeAtmosphereScroll", panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 12, -65)
scroll:SetPoint("BOTTOMRIGHT", -30, 12)
local content = CreateFrame("Frame", "WXLNativeAtmosphereContent", scroll)
content:SetSize(330, 1000)
scroll:SetScrollChild(content)

local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 4, -5)
title:SetText(panel.name)
local status = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
status:SetPoint("RIGHT", content, "RIGHT", -10, 0)
status:SetJustifyH("LEFT")

local controls, before = {}, {}
local syncing, dirty, saveFailed
local saveDue  -- seconds until the settings are written to disk; any change re-arms it
local preview = "atmosphere.preview"
local parents = {
    ["atmosphere.mist"] = "atmosphere.fog",
    ["atmosphere.drift"] = "atmosphere.fog",
    ["atmosphere.nativeLights"] = "atmosphere.fog",
    ["atmosphere.lantern"] = "atmosphere.fog",
    ["water.waves"] = "water.modern",
    ["water.ripples"] = "water.modern",
}
local function Read(key)
    return WarcraftXL_GetEnvironmentOption(key) or 0
end
local function UpdateStatus()
    local supported, state, particles = WXL_AtmosphereStatus()
    if WXL_RefreshAreaNames then WXL_RefreshAreaNames() end
    local lamps = Read("world.staticLamps") ~= 0 and
        (" Static lamps %.0f yd, farthest resident fixture %.0f yd."):format(
            Read("world.staticLampRange"), WXL_StaticLampResidentRange()) or ""
    if Read("world.softParticles") ~= 0 and particles then lamps = lamps .. " " .. particles .. "." end
    status:SetText(saveFailed and "Settings could not be saved." or
        (supported and (state .. ". Changes are saved automatically." .. lamps) or
            "Native world effects are unavailable on this graphics device."))
end
local function Synchronize()
    syncing = true
    for _, entry in ipairs(controls) do
        local value = Read(entry.key)
        local enabled = entry.independent or entry.key == preview or Read(preview) ~= 0
        local parent = entry.parent
        while enabled and parent do
            enabled = Read(parent) ~= 0
            parent = parents[parent]
        end
        if entry.slider then
            entry.frame:SetValue(value)
            entry.value:SetText(string.format(entry.format, value))
        else
            entry.frame:SetChecked(value ~= 0)
        end
        if enabled then entry.frame:Enable() else entry.frame:Disable() end
    end
    syncing = false
    UpdateStatus()
end
local function Change(key, value)
    if syncing then return end
    if WarcraftXL_SetEnvironmentOption(key, value) then
        dirty = true
        saveFailed = false
        saveDue = 1.0
    end
    Synchronize()
end
local flow = 60
local groups, group = {}, nil
local masterSwitch  -- the custom world visuals switch; hidden on tabs it does not control
local function SelectGroup(key)
    if masterSwitch then
        if key == "Picture" or key == "Text" then masterSwitch:Hide() else masterSwitch:Show() end
    end
    for name, row in pairs(groups) do
        if name == key then
            row.frame:Show()
            row.button:Disable()
            content:SetHeight(math.max(row.height or 0, 260))
        else
            row.frame:Hide()
            row.button:Enable()
        end
    end
    scroll:SetVerticalScroll(0)
end
local function Group(key, label, x, y)
    if group then group.height = flow + 52 end
    flow = 95
    local frame = CreateFrame("Frame", "WXLNativeVisuals" .. key .. "Controls", content)
    frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    frame:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)
    local button = CreateFrame("Button", "WXLNativeVisuals" .. key .. "Tab", panel, "UIPanelButtonTemplate")
    button:SetText(label)
    button:SetSize(108, 21)
    button:SetPoint("TOPLEFT", panel, "TOPLEFT", 12 + x * 109, -10 - y * 24)
    button:SetScript("OnClick", function() SelectGroup(key) end)
    group = {frame=frame, button=button}
    groups[key] = group
end
local function ControlParent()
    return group and group.frame or content
end
local function Section(label)
    flow = flow + 10
    local y = flow
    flow = flow + 24
    local heading = ControlParent():CreateFontString(nil, "ARTWORK", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 4, -y)
    heading:SetText(label)
end
local function Check(label, key, _, _, parent, help, independent)
    local y = flow
    flow = flow + 26
    local name = panel:GetName() .. "Check" .. (#controls + 1)
    local frame = CreateFrame("CheckButton", name, ControlParent(), "UICheckButtonTemplate")
    frame:SetPoint("TOPLEFT", 2, -y)
    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("LEFT", frame, "RIGHT", 1, 0)
    text:SetText(label)
    frame:SetHitRectInsets(0, -text:GetStringWidth() - 6, 0, 0)
    frame:SetScript("OnClick", function(self) Change(key, self:GetChecked() and 1 or 0) end)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(help or label, 1, 1, 1, 1, true)
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    controls[#controls + 1] = {frame=frame, key=key, parent=parent, independent=independent}
end
local function Slider(label, key, _, _, low, high, step, parent, format, help, independent)
    local y = flow + 16
    flow = flow + 46
    local name = panel:GetName() .. "Slider" .. (#controls + 1)
    local frame = CreateFrame("Slider", name, ControlParent(), "OptionsSliderTemplate")
    frame:SetPoint("TOPLEFT", 8, -y)
    frame:SetWidth(210)
    frame:SetMinMaxValues(low, high)
    frame:SetValueStep(step)
    _G[name .. "Text"]:SetText(label)
    _G[name .. "Low"]:SetText(tostring(low))
    _G[name .. "High"]:SetText(tostring(high))
    local valueText = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    valueText:SetPoint("LEFT", frame, "RIGHT", 5, 0)
    frame:SetScript("OnValueChanged", function(_, value) Change(key, value) end)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(help or label, 1, 1, 1, 1, true)
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    controls[#controls + 1] = {frame=frame, key=key, parent=parent,
        slider=true, value=valueText, format=format or "%.2f", independent=independent}
end

Check("Use custom world visuals", preview, 1, 64, nil,
    "On: the greyed-out settings on these tabs take effect. Off: fog, water, lighting and effects follow your launcher settings.")
masterSwitch = controls[#controls].frame

Group("Picture", "Picture", 0, 0)
Section("Bloom")
Check("Enhanced bloom", "image.bloom", 1, 0, nil,
    "Adds glow around bright areas. Replaces the standard full-screen glow while in the world.", true)
Slider("Bloom intensity", "image.bloomStrength", 1, 0, 0, 1, .05, "image.bloom", nil, nil, true)
Slider("Bloom threshold", "image.bloomThreshold", 1, 0, 0, 1, .05, "image.bloom", nil,
    "How bright an area must be to glow. Lower values glow more.", true)
Section("Sharpness and edges")
Check("Sharpening", "image.sharpen", 1, 0, nil,
    "Restores fine detail in the world with contrast adaptive sharpening.", true)
Slider("Sharpening strength", "image.sharpenStrength", 1, 0, 0, 1, .05, "image.sharpen", nil, nil, true)
Check("SMAA anti-aliasing", "image.smaa", 1, 0, nil,
    "Smooths jagged edges in the world. Names and the interface are not affected.", true)
Section("Colour")
Check("Colour adjustments", "image.color", 1, 0, nil, "Adjusts the colour of the world. The interface is not affected.", true)
Slider("Temperature (cool to warm)", "image.temperature", 1, 0, -1, 1, .05, "image.color", nil, nil, true)
Slider("Tint (green to magenta)", "image.tint", 1, 0, -1, 1, .05, "image.color", nil, nil, true)
Slider("Contrast", "image.contrast", 1, 0, -1, 1, .05, "image.color", nil, nil, true)
Slider("Vibrance", "image.vibrance", 1, 0, -1, 1, .05, "image.color", nil,
    "Changes saturation most in muted colours.", true)
Slider("Vignette", "image.vignette", 1, 0, 0, 1, .05, "image.color", nil, "Darkens the corners of the view.", true)

Group("Sky", "Sky & Fog", 1, 0)
Section("Fog")
Check("Depth fog", "atmosphere.fog", 1, 126)
Slider("Fog density", "atmosphere.density", 1, 177, 0, 2, .05, "atmosphere.fog", nil, "Scales atmospheric fog without changing view distance.")
Check("Zone-specific fog", "atmosphere.regions", 1, 213, "atmosphere.fog",
    "Uses authored fog settings where the current area has a profile.")
Check("Fog transparent models", "atmosphere.transparentFog", 2, 213, "atmosphere.fog")
Check("Ground mist", "atmosphere.mist", 1, 246, "atmosphere.fog")
Slider("Ground mist strength", "atmosphere.mistStrength", 1, 299, 0, 2, .05, "atmosphere.mist")
Check("Moving fog detail", "atmosphere.drift", 2, 246, "atmosphere.fog")
Slider("Fog variation", "atmosphere.variation", 2, 299, 0, 2, .05, "atmosphere.drift")
Slider("Fog movement (yards/sec)", "atmosphere.wind", 1, 349, 0, 12, .25, "atmosphere.drift",
    nil, "Needs variation above 0. A speed of 0 freezes the pattern.")
Slider("Fog detail size (yards)", "atmosphere.patchSize", 2, 349, 10, 120, 5, "atmosphere.drift",
    "%.0f", "Needs variation above 0. Higher values make broader patches.")
Check("Weather-driven fog movement", "atmosphere.weatherDrift", 1, 0, "atmosphere.drift")
Section("Light shafts")
Check("Sun and moon shafts", "atmosphere.shafts", 2, 126)
Slider("Shaft strength", "atmosphere.shaftStrength", 2, 177, 0, 2, .05, "atmosphere.shafts")
Check("Refine shaft edges", "atmosphere.shaftEdges", 1, 0, "atmosphere.shafts")
Section("Night")
Check("Outdoor night darkening", "atmosphere.night", 1, 474)
Slider("Night darkening", "atmosphere.nightDarkness", 1, 526, 0, 1, .05, "atmosphere.night")
Check("Night light halos", "atmosphere.glow", 2, 474, nil, "Adds a soft glow around bright scene pixels after dark.")
Slider("Halo strength", "atmosphere.glowStrength", 2, 526, 0, 2, .05, "atmosphere.glow")
Section("Shadows")
Check("Cloud shadows", "atmosphere.cloudShadows", 1, 0, nil,
    "Moves soft cloud shade across outdoor terrain and buildings and dims nearby fog light.")
Check("Terrain shadows", "atmosphere.terrainShadows", 1, 0, nil,
    "Shades nearby ground behind hills when the sun is low.")

Group("Lighting", "Lighting", 2, 0)
Section("Lamps and torches")
Check("Dynamic lights", "lights.enabled", 1, 0, nil, "Enables the existing surface-light grid.", true)
Check("Static lamps", "world.staticLamps", 1, 0, "lights.enabled",
    "Lights eligible nearby lamps, torches, and braziers. Requires Dynamic lights and the lamp catalog.")
Slider("Static lamp strength", "world.staticLampStrength", 1, 0, 0, 2, .05, "world.staticLamps")
Slider("Static lamp distance (yards)", "world.staticLampRange", 1, 0, 50, 400, 1, "world.staticLamps", "%.0f yd")
Section("Lights in fog")
Check("Native lights in fog", "atmosphere.nativeLights", 1, 559, "atmosphere.fog")
Slider("Native light strength", "atmosphere.lightStrength", 1, 612, 0, 2, .05, "atmosphere.nativeLights")
Check("Player lantern in fog", "atmosphere.lantern", 2, 559, "atmosphere.fog", "Adds a warm, local light to the fog near your character.")
Slider("Lantern strength", "atmosphere.lanternStrength", 2, 612, 0, 2, .05, "atmosphere.lantern")
Section("Spells and corpses")
Check("Spell effect lights (experimental)", "atmosphere.spellLights", 1, 0, nil,
    "Adds up to four small lights from nearby spell effects and projectiles.")
Slider("Spell light brightness", "atmosphere.spellLightStrength", 1, 0, 1, 5, .1, "atmosphere.spellLights", nil,
    "Multiplies the light from spell effects, 1 to 5. Raise it if walls stay dark.")
Slider("Spell light distance (yards)", "atmosphere.spellLightRange", 1, 0, 2, 16, .5, "atmosphere.spellLights", "%.1f",
    "How far each spell light reaches across nearby surfaces.")
Check("Lootable corpse lights", "atmosphere.corpseLights", 1, 0, nil,
    "Adds a faint light near a few nearby lootable corpses.")
Section("Character rim light")
Check("Character rim light", "world.characterRim", 1, 0, nil, "Adds a directional edge light to your character and equipment.")
Slider("Rim strength", "world.rimStrength", 1, 0, 0, 1, .05, "world.characterRim")
Slider("Rim taper", "world.rimWidth", 1, 0, 1, 8, .25, "world.characterRim")
Slider("Rim tint (warm to cool)", "world.rimTint", 1, 0, 0, 1, .05, "world.characterRim")

Group("Water", "Water & Ground", 0, 1)
Section("Water")
Check("Modern water", "water.modern", 1, 695)
Slider("Water quality", "water.quality", 2, 711, 1, 3, 1, "water.modern", "%.0f")
Check("Water waves", "water.waves", 1, 744, "water.modern")
Slider("Wave strength", "water.waveStrength", 1, 798, 0, 2, .05, "water.waves")
Check("Movement ripples", "water.ripples", 2, 744, "water.modern")
Slider("Ripple strength", "water.rippleStrength", 2, 798, 0, 2, .05, "water.ripples")
Check("Rain rings", "water.rainRings", 1, 0, "water.modern")
Check("Lamp reflections", "water.lampGlints", 1, 0, "water.modern",
    "Adds glints from nearby static lamps and the player lantern at night.")
Slider("Shore foam", "water.foam", 1, 849, 0, 2, .05, "water.modern")
Slider("Water reflections", "water.reflections", 2, 849, 0, 2, .05, "water.modern")
Slider("Water clarity", "water.clarity", 1, 900, 0, 2, .05, "water.modern")
Section("Ground")
Check("Rain-wet surfaces", "atmosphere.wetSurfaces", 1, 0, nil,
    "Adds damp terrain and model lighting outdoors during rain.")
Check("Colorful footsteps", "world.cosmeticFootprints", 1, 0, nil,
    "Colors your character's existing footprint decals on surfaces that show footsteps.")
Slider("Footstep brightness", "world.footprintStrength", 1, 0, 0, 1, .05, "world.cosmeticFootprints")
Section("Grass")
Check("Instanced ground clutter", "grass.instanced", 1, 0, nil, nil, true)
Slider("Grass wind strength", "grass.windStrength", 1, 0, 0, 2, .05, nil, nil, nil, true)

Group("Effects", "Effects", 1, 1)
Section("Particles")
Check("Soft particles", "world.softParticles", 1, 0, nil,
    "Fades supported mist, smoke, and spell billboards where they meet solid surfaces.")
Slider("Intersection fade distance", "world.softParticleDistance", 1, 0, .1, 3, .1, "world.softParticles", "%.1f yd")
Section("Weapon effects")
Check("Reduce weapon effects", "world.weaponEffects", 1, 0, nil,
    "Reduces particle emission and trail brightness for equipped weapons in the world.")
Slider("Weapon effect intensity", "world.weaponEffectIntensity", 1, 0, 0, 1, .05, "world.weaponEffects")

Group("Text", "Text & Add-ons", 2, 1)
Section("Area announcements")
Check("Compact area announcements", "text.compactAreaNames", 1, 0, nil,
    "Moves zone and district announcements near the top and halves their font size.", true)
Check("Hide area announcements", "text.hideAreaNames", 1, 0, nil,
    "Hides only zone and district announcements.", true)
Section("Tooltip IDs")
Check("Creature IDs", "text.tooltipCreatureIds", 1, 0, nil,
    "Shows creature IDs when neither IdTip nor ElvUI owns the tooltip.", true)
Check("Item IDs", "text.tooltipItemIds", 1, 0, nil,
    "Shows item IDs when neither IdTip nor ElvUI owns the tooltip.", true)
Section("Optional add-ons")
Check("Load DrakeishUI on login", "addons.drakeishUI", 1, 0, nil,
    "The default interface. Requires the installed DrakeishUI package. While it is on, ElvUI and Tukui stay off; turn it off to use them again. Reload to apply.", true)
Check("Load FTA Quest Tracker on login", "addons.questTracker", 1, 0, nil,
    "Loads the optional tracker without Questie. Uses stock quest data when native APIs are unavailable. Reload to apply.", true)
Check("Load FTA Resilience on login", "addons.resilience", 1, 0, nil,
    "Uses the optional server-provided resilience curve when confirmed. Reload to apply.", true)
group.height = flow + 54

local restore = CreateFrame("Button", "WXLNativeAtmosphereRestore", panel, "UIPanelButtonTemplate")
restore:SetSize(165, 24)
restore:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 7)
scroll:SetPoint("BOTTOMRIGHT", -30, 36)
restore:SetText("Restore visual defaults")
SelectGroup("Picture")
local function Defaults()
    for _, entry in ipairs(controls) do
        WarcraftXL_SetEnvironmentOption(entry.key, WarcraftXL_GetEnvironmentOptionDefault(entry.key))
    end
    dirty = true
    saveDue = 1.0
    Synchronize()
end
restore:SetScript("OnClick", Defaults)

local function Remember()
    for _, entry in ipairs(controls) do before[entry.key] = Read(entry.key) end
end
panel.default = Defaults
panel.refresh = function()
    if not dirty then Remember() end
    Synchronize()
end
panel.okay = function()
    if not dirty then return end
    saveFailed = not WarcraftXL_SaveEnvironmentOptions()
    if not saveFailed then dirty = false; Remember() end
    UpdateStatus()
end
panel.cancel = function()
    saveDue = nil
    if not dirty then return end
    for _, entry in ipairs(controls) do
        if before[entry.key] ~= nil then WarcraftXL_SetEnvironmentOption(entry.key, before[entry.key]) end
    end
    dirty, saveFailed = false, false
    Synchronize()
end

local areaFrames, areaRegions
local function InstallAreaNames()
    if not ZoneTextFrame or not SubZoneTextFrame or not hooksecurefunc then return end
    areaFrames, areaRegions = {ZoneTextFrame, SubZoneTextFrame}, {}
    for _, frame in ipairs(areaFrames) do
        frame:HookScript("OnShow", function(self)
            if Read("text.hideAreaNames") ~= 0 then self:Hide() end
        end)
    end
    for _, name in ipairs({"ZoneTextString", "SubZoneTextString", "PVPInfoTextString", "PVPArenaTextString"}) do
        local region = _G[name]
        if region and region.GetFont and region.SetFont then areaRegions[#areaRegions + 1] = region end
    end
end
local original, compactApplied = {}, false
function WXL_RefreshAreaNames()
    local compact = Read("text.compactAreaNames") ~= 0
    local hide = Read("text.hideAreaNames") ~= 0
    if not areaFrames and (compact or hide) then InstallAreaNames() end
    if not areaFrames then return end
    if compact ~= compactApplied then
        if compact then
            for _, frame in ipairs(areaFrames) do
                local points = {}
                for i = 1, frame:GetNumPoints() do points[i] = {frame:GetPoint(i)} end
                original[frame] = points
                frame:ClearAllPoints()
                frame:SetPoint("TOP", UIParent, "TOP", 0, -64)
            end
            for _, region in ipairs(areaRegions) do
                local font, size, flags = region:GetFont()
                if font and size and size > 0 then
                    original[region] = {font, size, flags}
                    region:SetFont(font, size * .5, flags)
                end
            end
        else
            for _, frame in ipairs(areaFrames) do
                frame:ClearAllPoints()
                for _, point in ipairs(original[frame] or {}) do frame:SetPoint(unpack(point, 1, 5)) end
            end
            for _, region in ipairs(areaRegions) do
                if original[region] then region:SetFont(unpack(original[region])) end
            end
            original = {}
        end
        compactApplied = compact
    end
    if hide then
        for _, frame in ipairs(areaFrames) do if frame:IsShown() then frame:Hide() end end
    end
end

Remember()
WXL_RefreshAreaNames()
-- Save a moment after the last change, so the settings survive a restart even when the window is closed with
-- Escape instead of Okay. This runs on its own frame because the page stops updating once it is hidden.
local saver = CreateFrame("Frame", nil, UIParent)
saver:SetScript("OnUpdate", function(_, elapsed)
    if not saveDue then return end
    saveDue = saveDue - elapsed
    if saveDue > 0 then return end
    saveDue = nil
    saveFailed = not WarcraftXL_SaveEnvironmentOptions()
    if not saveFailed then dirty = false; Remember() end
    UpdateStatus()
end)
OptionsFrame_AddCategory(VideoOptionsFrame, panel)
-- Show the sub-page under Effects without making the player expand the list first.
local function ExpandEffects()
    if VideoOptionsEffectsPanel and VideoOptionsEffectsPanel.name == panel.parent then
        VideoOptionsEffectsPanel.collapsed = false
        panel.hidden = false
        if VideoOptionsFrame.categoryFrame and VideoOptionsFrame.categoryFrame.update then
            VideoOptionsFrame.categoryFrame:update()
        end
    end
end
ExpandEffects()

local function OpenVisuals(previous)
    local video = VideoOptionsFrame
    if previous then
        HideUIPanel(previous)
        ShowUIPanel(video)
        video.lastFrame = previous
    else
        ShowUIPanel(video)
    end
    ExpandEffects()
    OptionsFrame_OpenToCategory(video, panel.name)
end

if SlashCmdList and not SlashCmdList.WXLVISUALS then
    SLASH_WXLVISUALS1 = "/visuals"
    SlashCmdList.WXLVISUALS = function() OpenVisuals() end
end
if GameMenuFrame and GameMenuButtonOptions and GameMenuButtonSoundOptions then
    local button = CreateFrame("Button", "GameMenuButtonWXLVisuals", GameMenuFrame, "GameMenuButtonTemplate")
    button:SetText(panel.name)
    button:SetPoint("TOP", GameMenuButtonOptions, "BOTTOM", 0, -1)
    GameMenuButtonSoundOptions:ClearAllPoints()
    GameMenuButtonSoundOptions:SetPoint("TOP", button, "BOTTOM", 0, -1)
    GameMenuFrame:SetHeight(GameMenuFrame:GetHeight() + button:GetHeight() + 1)
    button:SetScript("OnClick", function()
        PlaySound("igMainMenuOption")
        OpenVisuals(GameMenuFrame)
    end)
end
local function OtherTooltipOwner()
    return IsAddOnLoaded and (IsAddOnLoaded("IdTip") or IsAddOnLoaded("ElvUI"))
end
local function AddTooltipId(tooltip, key, id)
    if not id or id <= 0 or OtherTooltipOwner() or Read(key) == 0 then return end
    local line = "ID: " .. id
    local name = tooltip:GetName()
    if name then
        for i = 1, tooltip:NumLines() do
            local text = _G[name .. "TextLeft" .. i]
            if text and text:GetText() == line then return end
        end
    end
    tooltip:AddLine(line, .55, .8, 1)
end
if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip)
        if Read("text.tooltipCreatureIds") == 0 or OtherTooltipOwner() then return end
        local _, unit = tooltip:GetUnit()
        local guid = unit and UnitGUID(unit)
        local id = guid and guid:match("^0[xX][fF]130") and tonumber(guid:sub(7, 12), 16)
        AddTooltipId(tooltip, "text.tooltipCreatureIds", id)
    end)
    local function ItemId(tooltip)
        if Read("text.tooltipItemIds") == 0 or OtherTooltipOwner() then return end
        local _, link = tooltip:GetItem()
        AddTooltipId(tooltip, "text.tooltipItemIds", link and tonumber(link:match("item:(%d+)")))
    end
    for _, name in ipairs({"GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
                           "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2"}) do
        if _G[name] then _G[name]:HookScript("OnTooltipSetItem", ItemId) end
    end
end

if InterfaceOptions_AddCategory and not WaystoneInterfaceStylePanel then
    local style = CreateFrame("Frame", "WaystoneInterfaceStylePanel", UIParent)
    style.name = "Interface style"
    style:Hide()
    local heading = style:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText(style.name)
    local toggle = CreateFrame("CheckButton", "WaystoneUseModernInterface", style, "InterfaceOptionsCheckButtonTemplate")
    toggle:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", -2, -18)
    _G[toggle:GetName() .. "Text"]:SetText("Use DrakeishUI after interface reload")
    local note = style:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", toggle, "BOTTOMLEFT", 4, -8)
    note:SetWidth(520)
    note:SetJustifyH("LEFT")
    note:SetText("DrakeishUI is the default interface. While it is on, ElvUI and Tukui are not loaded, whatever a character's addon list says. Turn it off, then reload, to use ElvUI or Tukui again.")
    local pending
    local function refresh()
        local value = pending
        if value == nil then value = Read("addons.drakeishUI") end
        toggle:SetChecked(value ~= 0)
    end
    toggle:SetScript("OnClick", function(self) pending = self:GetChecked() and 1 or 0 end)
    style.refresh = refresh
    style.cancel = function() pending = nil; refresh() end
    style.default = function() pending = 1; refresh() end
    style.okay = function()
        if pending ~= nil and WarcraftXL_SetEnvironmentOption("addons.drakeishUI", pending) then
            WarcraftXL_SaveEnvironmentOptions()
        end
        pending = nil
        refresh()
    end
    style:SetScript("OnShow", refresh)
    InterfaceOptions_AddCategory(style)
end

-- Optional DrakeishUI hook for the Linux client's stock bag packer.
-- The slot and button owners remain the stock ContainerFrame implementation.
local stockBagAnchors = updateContainerFrameAnchors
if type(stockBagAnchors) == "function" then
    function updateContainerFrameAnchors()
        if not DrakeishUI_GetBagLayoutOptions or (InCombatLockdown and InCombatLockdown()) then return stockBagAnchors() end
        local names = ContainerFrame1 and ContainerFrame1.bags
        if not names or #names == 0 then return stockBagAnchors() end
        local requested, gap = securecall(DrakeishUI_GetBagLayoutOptions)
        local scale = math.max(.5, math.min(1.5, tonumber(requested) or 1))
        gap = math.max(4, tonumber(gap) or 4)
        local left = BankFrame and BankFrame:IsShown() and math.max(0, (BankFrame:GetRight() or 0) + 8) or 8
        local right = UIParent:GetWidth() - (CONTAINER_OFFSET_X or 8)
        local bottom = (CONTAINER_OFFSET_Y or 68) + 8
        local top = UIParent:GetHeight() - 24
        local placements = {}
        local function fit(s)
            local x, y, columnWidth = right, bottom, 0
            for i, name in ipairs(names) do
                local frame = _G[name]
                if not frame then return false end
                local insets = frame._duiBagInsets or {}
                local r, b = insets.right or 0, insets.bottom or 0
                local w = (frame:GetWidth() + (insets.left or 0) + r) * s
                local h = (frame:GetHeight() + (insets.top or 0) + b) * s
                if h > top - bottom then return false end
                if y + h > top then
                    x, y, columnWidth = x - columnWidth - gap, bottom, 0
                end
                if x - w < left then return false end
                placements[i] = { (x-r*s)/s, (y+b*s)/s }
                y = y + h + gap
                columnWidth = math.max(columnWidth, w)
            end
            return true
        end
        while scale > .1 and not fit(scale) do scale = scale - .01 end
        if not fit(scale) then return stockBagAnchors() end
        for i, name in ipairs(names) do
            local frame = _G[name]
            frame:SetScale(scale)
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", unpack(placements[i]))
        end
    end
end

local function LoadRequestedAddons()
    if not IsAddOnLoaded or not IsAddOnLoadOnDemand or not LoadAddOn then return end
    local function LoadOne(key, name)
        if Read(key) ~= 0 and not IsAddOnLoaded(name) and IsAddOnLoadOnDemand(name) then
            LoadAddOn(name)
        end
    end
    if not IsAddOnLoaded("ElvUI") and not IsAddOnLoaded("Tukui") then
        LoadOne("addons.drakeishUI", "DrakeishUI")
    end
    if not IsAddOnLoaded("Questie-335") and not IsAddOnLoaded("Questie") then
        LoadOne("addons.questTracker", "FTAQuestTracker")
    end
    if not FTA_Resilience then
        LoadOne("addons.resilience", "FTA_Resilience")
    end
end
LoadRequestedAddons()

local areaEvents = CreateFrame("Frame", "WXLNativeAreaNameEvents")
areaEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
areaEvents:RegisterEvent("ADDON_LOADED")
areaEvents:SetScript("OnEvent", WXL_RefreshAreaNames)
local elapsedStatus = 0
panel:SetScript("OnUpdate", function(_, elapsed)
    elapsedStatus = elapsedStatus + elapsed
    if elapsedStatus >= 0.5 then
        elapsedStatus = 0
        UpdateStatus()
    end
end)
