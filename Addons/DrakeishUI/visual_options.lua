-- The client's own settings in the FTA Settings window: world visuals, plus the few that belong with other
-- sections. The values belong to the game (saved in WTF\WXL\Environment.ini), so nothing is stored in a profile.
local _, addon = ...
local S = addon.Settings
if not (S and WarcraftXL_GetEnvironmentOption and WarcraftXL_SetEnvironmentOption) then return end

local CUSTOM = "atmosphere.preview"
local function read(key) return WarcraftXL_GetEnvironmentOption(key) or 0 end

-- Written to disk a moment after the last change.
local saveIn
local saver = CreateFrame("Frame")
saver:Hide()
saver:SetScript("OnUpdate", function(self, elapsed)
    saveIn = saveIn - elapsed
    if saveIn > 0 then return end
    self:Hide()
    if WarcraftXL_SaveEnvironmentOptions then WarcraftXL_SaveEnvironmentOptions() end
end)
local function write(key, value)
    if not WarcraftXL_SetEnvironmentOption(key, value) then return end
    saveIn = 1
    saver:Show()
    if WXL_RefreshAreaNames then WXL_RefreshAreaNames() end
end

-- A client without an option (an older build) does not get its control.
local function known(key)
    return WarcraftXL_GetEnvironmentOptionDefault and WarcraftXL_GetEnvironmentOptionDefault(key) ~= nil
end

local page, group, home
local parents = {}
-- gated: the setting needs the "custom world visuals" switch.
local function add(id, key, name, kind, spec, parent, gated)
    if not known(key) then return end
    if parent then parents[key] = parent end
    local default = WarcraftXL_GetEnvironmentOptionDefault(key)
    local option = spec or {}
    option.id, option.name, option.type = id, name, kind
    option.category, option.page, option.group, option.home = "Visuals", page, group, home
    option.keywords = (home and "" or "visuals graphics ") .. key
    if kind == "toggle" then
        option.default = default ~= 0
        option.localGet = function() return read(key) ~= 0 end
        option.localSet = function(value)
            if value == nil then value = default ~= 0 end
            write(key, value and 1 or 0)
        end
    else
        option.default = default
        -- Rounded to the step, without the long fractions the shared slider check leaves on ranges below zero.
        local low, high, step = option.min, option.max, option.step
        option.validate = function(value)
            if type(value) ~= "number" or value ~= value then return nil end
            value = tonumber(("%.4f"):format(math.floor(value / step + .5) * step))
            return math.max(low, math.min(high, value))
        end
        option.localGet = function() return read(key) end
        option.localSet = function(value)
            if value == nil then value = default end
            write(key, value)
        end
    end
    if gated or parent then
        option.disabled = function()
            if gated and read(CUSTOM) == 0 then return true end
            local above = parents[key]
            while above do
                if read(above) == 0 then return true end
                above = parents[above]
            end
            return false
        end
    end
    S:Register(option)
end
local function toggle(key, name, parent, desc)
    add("visuals." .. key, key, name, "toggle", { desc = desc }, parent, true)
end
local function slider(key, name, low, high, step, parent, desc)
    add("visuals." .. key, key, name, "slider", { min = low, max = high, step = step, desc = desc }, parent, true)
end
-- Settings that work with or without the switch.
local function always(key, name, parent, desc)
    add("visuals." .. key, key, name, "toggle", { desc = desc }, parent, false)
end
local function alwaysSlider(key, name, low, high, step, parent, desc)
    add("visuals." .. key, key, name, "slider", { min = low, max = high, step = step, desc = desc }, parent, false)
end
-- The one switch, shown at the top of each page it controls.
local function master(slug)
    group = "Custom world visuals"
    add("visuals.custom." .. slug, CUSTOM, "Use custom world visuals", "toggle",
        { desc = "On: the greyed-out settings on these pages take effect. Off: fog, water, lighting and effects follow your launcher settings.",
          shared = true })
end

page = "Picture"
group = "Bloom"
always("image.bloom", "Enhanced bloom", nil, "Adds glow around bright areas. Replaces the standard full-screen glow while in the world.")
alwaysSlider("image.bloomStrength", "Bloom intensity", 0, 1, .05, "image.bloom")
alwaysSlider("image.bloomThreshold", "Bloom threshold", 0, 1, .05, "image.bloom", "How bright an area must be to glow. Lower values glow more.")
group = "Sharpness and edges"
always("image.sharpen", "Sharpening", nil, "Restores fine detail in the world.")
alwaysSlider("image.sharpenStrength", "Sharpening strength", 0, 1, .05, "image.sharpen")
always("image.smaa", "SMAA anti-aliasing", nil, "Smooths jagged edges in the world.")
group = "Colour"
always("image.color", "Colour adjustments", nil, "Adjusts the colour of the world, not the interface.")
alwaysSlider("image.temperature", "Temperature (cool to warm)", -1, 1, .05, "image.color")
alwaysSlider("image.tint", "Tint (green to magenta)", -1, 1, .05, "image.color")
alwaysSlider("image.contrast", "Contrast", -1, 1, .05, "image.color")
alwaysSlider("image.vibrance", "Vibrance", -1, 1, .05, "image.color", "Changes saturation most in muted colours.")
alwaysSlider("image.vignette", "Vignette", 0, 1, .05, "image.color", "Darkens the corners of the view.")

page = "Sky and Atmosphere"
master("sky")
group = "Fog"
toggle("atmosphere.fog", "Depth fog")
slider("atmosphere.density", "Fog density", 0, 2, .05, "atmosphere.fog", "Scales atmospheric fog without changing view distance.")
toggle("atmosphere.regions", "Zone-specific fog", "atmosphere.fog")
toggle("atmosphere.transparentFog", "Fog transparent models", "atmosphere.fog")
toggle("atmosphere.mist", "Ground mist", "atmosphere.fog")
slider("atmosphere.mistStrength", "Ground mist strength", 0, 2, .05, "atmosphere.mist")
toggle("atmosphere.drift", "Moving fog detail", "atmosphere.fog")
slider("atmosphere.variation", "Fog variation", 0, 2, .05, "atmosphere.drift")
slider("atmosphere.wind", "Fog movement (yards/sec)", 0, 12, .25, "atmosphere.drift")
slider("atmosphere.patchSize", "Fog detail size (yards)", 10, 120, 5, "atmosphere.drift")
toggle("atmosphere.weatherDrift", "Weather-driven fog movement", "atmosphere.drift")
group = "Light shafts"
toggle("atmosphere.shafts", "Sun and moon shafts")
slider("atmosphere.shaftStrength", "Shaft strength", 0, 2, .05, "atmosphere.shafts")
toggle("atmosphere.shaftEdges", "Refine shaft edges", "atmosphere.shafts")
group = "Night"
toggle("atmosphere.night", "Outdoor night darkening")
slider("atmosphere.nightDarkness", "Night darkening", 0, 1, .05, "atmosphere.night")
toggle("atmosphere.glow", "Night light halos", nil, "Adds a soft glow around bright scene pixels after dark.")
slider("atmosphere.glowStrength", "Halo strength", 0, 2, .05, "atmosphere.glow")
group = "Shadows"
toggle("atmosphere.cloudShadows", "Cloud shadows")
toggle("atmosphere.terrainShadows", "Terrain shadows", nil, "Shades nearby ground behind hills when the sun is low.")

page = "Lighting"
master("lighting")
group = "Lamps and torches"
always("lights.enabled", "Dynamic lights")
toggle("world.staticLamps", "Static lamps", "lights.enabled", "Lights nearby lamps, torches and braziers.")
slider("world.staticLampStrength", "Static lamp strength", 0, 2, .05, "world.staticLamps")
slider("world.staticLampRange", "Static lamp distance (yards)", 50, 400, 1, "world.staticLamps")
group = "Surface lights"
always("lights.models", "Light characters and buildings", "lights.enabled")
alwaysSlider("lights.brightness", "Light brightness", 0, 2, .05, "lights.enabled", "Scales the lamps and torches without changing sun, moon or ambient light.")
alwaysSlider("lights.radius", "Light radius (yards)", 4, 32, 1, "lights.enabled")
alwaysSlider("lights.range", "Visible light distance (yards)", 32, 256, 8, "lights.enabled", "Lower values reduce lighting work.")
alwaysSlider("lights.perCell", "Nearby light limit", 2, 16, 1, "lights.enabled", "Lower values favor performance in dense cities.")
alwaysSlider("lights.flicker", "Flame flicker", 0, .5, .01, "lights.enabled")
alwaysSlider("lights.flickerSpeed", "Flicker speed", .1, 3, .1, "lights.enabled")
always("lights.occlusion", "Walls block supported lights", "lights.enabled")
always("lights.indoorIsolation", "Keep indoor lights indoors", "lights.enabled")
group = "Lights in fog"
toggle("atmosphere.nativeLights", "Native lights in fog", "atmosphere.fog", "Needs depth fog, on the Sky and Atmosphere page.")
slider("atmosphere.lightStrength", "Native light strength", 0, 2, .05, "atmosphere.nativeLights")
toggle("atmosphere.lantern", "Player lantern in fog", "atmosphere.fog", "Needs depth fog, on the Sky and Atmosphere page.")
slider("atmosphere.lanternStrength", "Lantern strength", 0, 2, .05, "atmosphere.lantern")
group = "Spells and corpses"
toggle("atmosphere.spellLights", "Spell effect lights (experimental)")
slider("atmosphere.spellLightStrength", "Spell light brightness", 1, 5, .1, "atmosphere.spellLights")
slider("atmosphere.spellLightRange", "Spell light distance (yards)", 2, 16, .5, "atmosphere.spellLights")
toggle("atmosphere.corpseLights", "Lootable corpse lights")
group = "Character rim light"
toggle("world.characterRim", "Character rim light", nil, "Adds a directional edge light to your character and equipment.")
slider("world.rimStrength", "Rim strength", 0, 1, .05, "world.characterRim")
slider("world.rimWidth", "Rim taper", 1, 8, .25, "world.characterRim")
slider("world.rimTint", "Rim tint (warm to cool)", 0, 1, .05, "world.characterRim")

page = "Water and Terrain"
master("water")
group = "Water"
toggle("water.modern", "Modern water")
slider("water.quality", "Water quality", 1, 3, 1, "water.modern")
toggle("water.waves", "Water waves", "water.modern")
slider("water.waveStrength", "Wave strength", 0, 2, .05, "water.waves")
toggle("water.ripples", "Movement ripples", "water.modern")
slider("water.rippleStrength", "Ripple strength", 0, 2, .05, "water.ripples")
toggle("water.rainRings", "Rain rings", "water.modern")
toggle("water.lampGlints", "Lamp reflections", "water.modern")
slider("water.foam", "Shore foam", 0, 2, .05, "water.modern")
slider("water.reflections", "Water reflections", 0, 2, .05, "water.modern")
slider("water.clarity", "Water clarity", 0, 2, .05, "water.modern")
group = "Ground"
toggle("atmosphere.wetSurfaces", "Rain-wet surfaces")
toggle("world.cosmeticFootprints", "Colorful footsteps")
slider("world.footprintStrength", "Footstep brightness", 0, 1, .05, "world.cosmeticFootprints")
group = "Grass"
always("grass.instanced", "Instanced ground clutter")
alwaysSlider("grass.windStrength", "Grass wind strength", 0, 2, .05)
alwaysSlider("grass.windSpeed", "Grass wind speed", 0, 2, .05)
always("grass.interaction", "Grass parts around you")

page = "Effects"
master("effects")
group = "Particles"
toggle("world.softParticles", "Soft particles", nil, "Fades mist, smoke and spell effects where they meet solid surfaces.")
slider("world.softParticleDistance", "Intersection fade distance", .1, 3, .1, "world.softParticles")
group = "Weapon effects"
toggle("world.weaponEffects", "Reduce weapon effects")
slider("world.weaponEffectIntensity", "Weapon effect intensity", 0, 1, .05, "world.weaponEffects")

page = "Performance"
group = "Limits"
alwaysSlider("grass.memoryMB", "Grass cache (MB)", 16, 128, 16, nil, "More cache can reduce rebuilding while moving, and uses more memory.")
alwaysSlider("grass.buildMs", "Grass rebuild budget (ms)", .5, 4, .5, nil, "How many new grass groups begin rebuilding in one frame.")
alwaysSlider("lights.raysPerFrame", "Light obstruction work", 64, 2048, 64, nil, "Lower values spread the checks over more frames.")

-- A launcher switch that overrides these pages is said so at their top.
local function notice(pageName, text)
    S.pageRows = S.pageRows or {}
    S.pageRows[#S.pageRows + 1] = { category = "Visuals", page = pageName, group = "Launcher", first = true,
        option = { type = "description", name = text } }
end
if WarcraftXL_IsVisualEnvironmentOn and not WarcraftXL_IsVisualEnvironmentOn() then
    for _, name in ipairs({ "Sky and Atmosphere", "Water and Terrain" }) do
        notice(name, "Modern visual environment is off in the launcher: fog and water here may do nothing.")
    end
end
if WarcraftXL_IsSafeGraphics and WarcraftXL_IsSafeGraphics() then
    notice("Lighting", "Safe graphics is on in the launcher: lamp and torch lighting is not loaded.")
    notice("Water and Terrain", "Safe graphics is on in the launcher: grass wind and parting are not loaded.")
end

-- Readings and tools; they are not settings, so they are placed on the page directly.
if WarcraftXL_GetEnvironmentStatus then
    S.pageRows = S.pageRows or {}
    local function row(group, option)
        S.pageRows[#S.pageRows + 1] = { category = "Visuals", page = "Performance", group = group, option = option }
    end
    local function reading(index, prefix)
        row("Readings", { type = "description", label = function()
            local values = { WarcraftXL_GetEnvironmentStatus() }
            return prefix .. (values[index] or "not available")
        end })
    end
    reading(1, "Grass: ")
    reading(2, "Lights: ")
    reading(3, "Placement comparison: ")
    local function tool(name, action)
        row("Tools", { type = "button", name = name, buttonText = "Run", action = function() action(); S:Refresh() end })
    end
    if WarcraftXL_ResetEnvironmentTiming then tool("30-second performance sample", WarcraftXL_ResetEnvironmentTiming) end
    if WarcraftXL_VerifyGrassPlacement then tool("Check grass placement", WarcraftXL_VerifyGrassPlacement) end
    tool("Refresh readings", function() end)
end

-- Client settings that are not world visuals sit with what they change.
page = nil
home = { "Screen Messages", "Area Announcements" }
group = "Area announcements"
always("text.compactAreaNames", "Compact area announcements")
always("text.hideAreaNames", "Hide area announcements")
home = { "Tooltips", "Item Information" }
group = "Game tooltip IDs"
always("text.tooltipCreatureIds", "Creature IDs")
always("text.tooltipItemIds", "Item IDs")
home = { "Add-ons", "Optional Add-ons" }
group = "Loaded at login (reload to apply)"
always("addons.drakeishUI", "Load DrakeishUI", nil, "Turning this off removes this interface at the next reload.")
always("addons.questTracker", "Load FTA Quest Tracker")
always("addons.resilience", "Load FTA Resilience")

-- /visuals opens this section while DrakeishUI is running.
local function open()
    if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
    S:Open("Visuals")
end
-- The client's own page under Video > Effects shows the same settings, so it is taken out of that list. It stays
-- for anyone who turns this interface off.
local function removeVideoPage()
    local video, panel = VideoOptionsFrame, WXLNativeAtmospherePanel
    local list = video and video.categoryList
    if not (list and panel) then return end
    local found
    for i = #list, 1, -1 do
        if list[i] == panel then table.remove(list, i); found = true end
    end
    if not found then return end
    local siblings
    for _, entry in ipairs(list) do
        if entry.parent == panel.parent then siblings = true end
    end
    if not siblings then
        for _, entry in ipairs(list) do
            if entry.name == panel.parent then entry.hasChildren, entry.collapsed = nil, nil end
        end
    end
    if video.categoryFrame and video.categoryFrame.update then video.categoryFrame:update() end
end
local function redirect()
    if SlashCmdList and SlashCmdList.WXLVISUALS then SlashCmdList.WXLVISUALS = open end
    removeVideoPage()
end
local hook = CreateFrame("Frame")
hook:RegisterEvent("PLAYER_ENTERING_WORLD")
hook:SetScript("OnEvent", redirect)
