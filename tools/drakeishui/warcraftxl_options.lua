-- The WarcraftXL Control window's settings, as the WarcraftXL section of FTA Settings. The values and the work
-- of applying them stay with that add-on; nothing is stored in a profile. Its Environment tab is not repeated
-- here: those lighting and grass settings are under Visuals.
local _, addon = ...
local S = addon.Settings
if not S then return end

local SECTION = "WarcraftXL"
local WXL

-- Marker and outline values live in the client. Written to disk a moment after the last change.
local saveIn
local saver = CreateFrame("Frame")
saver:Hide()
saver:SetScript("OnUpdate", function(self, elapsed)
    saveIn = saveIn - elapsed
    if saveIn > 0 then return end
    self:Hide()
    WXL.SaveOptions(false)
end)
local function saveSoon()
    saveIn = 1
    saver:Show()
end

local page, tab, group
local function register(id, name, kind, spec)
    local option = spec or {}
    option.id, option.name, option.type = id, name, kind
    option.category, option.group, option.home = SECTION, group, { SECTION, page, tab }
    option.keywords = "warcraftxl " .. id
    if option.min and not option.validate then
        local low, high, step = option.min, option.max, option.step
        option.validate = function(value)
            if type(value) ~= "number" or value ~= value then return nil end
            if step >= 1 then value = math.floor(value / step + .5) * step end
            return math.max(low, math.min(high, tonumber(("%.4f"):format(value))))
        end
    end
    S:Register(option)
end
local function row(spec)
    S.pageRows = S.pageRows or {}
    S.pageRows[#S.pageRows + 1] = { category = SECTION, page = page, tab = tab, group = group, option = spec }
end
local function choices(list)
    local result = {}
    for _, item in ipairs(list or {}) do result[#result + 1] = { value = item.value, name = item.label } end
    return result
end

-- A value held by the client's marker and outline renderer.
local function native(key, name, kind, spec, parent)
    if WXL.GetOption(key) == nil then return end
    local option = spec or {}
    local default = WarcraftXL_GetOptionDefault and WarcraftXL_GetOptionDefault(key)
    local function asValue(number)
        if kind == "toggle" then return number ~= 0 end
        return number
    end
    if default == nil then option.noReset = true end
    option.default = asValue(default or WXL.GetOption(key))
    option.localGet = function()
        local value = WXL.GetOption(key)
        if value ~= nil then return asValue(value) end
    end
    option.localSet = function(value)
        if value == nil then value = option.default end
        if kind == "toggle" then value = value and 1 or 0 end
        if WXL.SetOption(key, value, false) then saveSoon() end
    end
    option.disabled = function()
        return not WXL.bridgeAvailable or (parent and WXL.GetOption(parent) == 0) or false
    end
    register("wxl." .. key, name, kind, option)
end

-- A value the add-on keeps itself, read and written through its own functions.
local function kept(id, name, kind, default, get, set, spec)
    local option = spec or {}
    option.default = default
    option.localGet = get
    option.localSet = function(value)
        if value == nil then value = default end
        set(value)
    end
    register("wxl." .. id, name, kind, option)
end

local function safeGraphics(text)
    if not (WarcraftXL_IsSafeGraphics and WarcraftXL_IsSafeGraphics()) then return end
    S.pageRows = S.pageRows or {}
    S.pageRows[#S.pageRows + 1] = { category = SECTION, page = page, group = "Launcher", first = true,
        option = { type = "description", name = "Safe graphics is on in the launcher: " .. text } }
end

local function markers()
    page, tab = "Markers and Outlines", nil
    safeGraphics("markers and outlines are not loaded.")
    group = "Unit outlines and facing markers"
    native("outline.enabled", "Enable unit outlines", "toggle")
    native("facing.mode", "Facing-marker rendering", "dropdown", { choices = choices(WXL.facingModes),
        desc = "Chevrons that show which way a unit faces. Ground markers respect depth; overlay markers stay visible through units." })
    native("facing.showTarget", "Markers on your target", "toggle")
    native("facing.showMouseover", "Markers on mouseover units", "toggle")
    if WXL.SetFrontalGuideSetting then
        group = "Frontal guide"
        local function guide(path, name, kind, default, spec)
            kept("guide." .. path, name, kind, default,
                function() return WXL.GetFrontalGuideSetting(path) end,
                function(value) WXL.SetFrontalGuideSetting(path, value, false) end, spec)
        end
        guide("enabled", "Show frontal guide", "toggle", false,
            { desc = "An orientation cone for your hostile target." })
        local function off() return not WXL.GetFrontalGuideSetting("enabled") end
        guide("range", "Guide range", "slider", 8, { min = 1, max = 40, step = .25, disabled = off })
        guide("angle", "Guide angle", "slider", 90, { min = 15, max = 180, step = 5, disabled = off })
    end
end

local function chevrons()
    page = "Chevrons"
    for _, spec in ipairs({ { "normal", "Normal", 20, 6, 4 }, { "elite", "Elites", 30, 7, 5 }, { "boss", "Bosses", 40, 8, 6 } }) do
        local prefix, farthest, largest, factor = spec[1], spec[3], spec[4], spec[5]
        tab = spec[2]
        local function chevron(key, name, kind, extra)
            native(prefix .. "." .. key, name, kind, extra, key ~= "enabled" and (prefix .. ".enabled") or nil)
        end
        local function slider(key, name, low, high, step, desc)
            chevron(key, name, "slider", { min = low, max = high, step = step, desc = desc })
        end
        group = "Marker"
        chevron("enabled", "Enable these chevrons", "toggle")
        chevron("shape", "Chevron shape", "dropdown", { choices = choices(WXL.chevronShapes) })
        chevron("count", "Chevron count", "dropdown", { choices = {
            { value = 1, name = "Single" }, { value = 2, name = "Double" }, { value = 3, name = "Triple" } } })
        slider("opacity", "Opacity", .05, 1, .05)
        group = "Size and position"
        slider("distance", "Forward distance", prefix == "boss" and .5 or .25, farthest, .25)
        slider("spacing", "Spacing", .1, 5, .1)
        slider("scale", "Overall scale", .25, largest, .05)
        slider("width", "Width", .35, 3, .05)
        slider("length", "Length", .35, 3, .05)
        group = "Large models"
        slider("maxModelFactor", "Maximum model factor", 1, factor, .05, "Limits how much a large model enlarges the marker.")
        slider("distanceModelWeight", "Distance model influence", 0, 2, .05)
        slider("sizeModelWeight", "Size model influence", 0, 2, .05)
    end
    tab, group = "Dragon Tail", "Dragonkin rear marker"
    native("tail.enabled", "Enable Dragonkin rear marker", "toggle")
    local function tail(key, name, low, high)
        native("tail." .. key, name, "slider", { min = low, max = high, step = .05 }, "tail.enabled")
    end
    tail("distanceMultiplier", "Rear distance multiplier", 1, 4)
    tail("scaleMultiplier", "Rear scale multiplier", .25, 4)
    tail("width", "Rear width", .35, 3)
    tail("length", "Rear length", .35, 3)
    tail("opacity", "Rear opacity", .05, 1)
end

local function sky()
    page, tab = "Time, Sky and Weather", nil
    if WXL.SetVisualTimeEnabled then
        group = "Time of day (your screen only)"
        local function unavailable() return not WXL.VisualTimeAvailable() end
        kept("time.enabled", "Override time of day", "toggle", false,
            function() return not not WXL.IsVisualTimeEnabled() end,
            function(value) WXL.SetVisualTimeEnabled(value, false) end, { disabled = unavailable })
        local function stopped() return unavailable() or not WXL.IsVisualTimeEnabled() end
        kept("time.minutes", "Time of day", "slider", 720,
            function() return WXL.GetVisualTimeMinutes() end,
            function(value) WXL.SetVisualTimeMinutes(value, false) end,
            { min = 0, max = 1439, step = 1, disabled = stopped, format = WXL.FormatVisualTime,
              parse = function(text)
                  local hour, minute = text:match("^%s*(%d%d?):(%d%d)%s*$")
                  if hour then return tonumber(hour) * 60 + tonumber(minute) end
                  return tonumber(text)
              end })
        for _, preset in ipairs({ { "Dawn", 6 }, { "Noon", 12 }, { "Sunset", 18 }, { "Midnight", 0 } }) do
            row({ type = "button", name = preset[1] .. " (" .. WXL.FormatVisualTime(preset[2] * 60) .. ")",
                buttonText = "Set " .. preset[1], disabled = unavailable,
                action = function() WXL.SetVisualTime(preset[2], 0); S:Refresh() end })
        end
    end
    if WXL.SetSkyboxId then
        group = "Sky and weather"
        kept("skybox", "Sky", "dropdown", 0, function() return WXL.GetSkyboxId() end,
            function(value) WXL.SetSkyboxId(value, false) end,
            { choices = choices(WXL.skyboxPresets), disabled = function() return not WXL.SkyboxControlAvailable() end })
        local function noWeather() return not WXL.WeatherControlAvailable() end
        kept("weather.mode", "Weather", "dropdown", 0, function() return WXL.GetWeatherMode() end,
            function(value) WXL.SetWeatherMode(value, false) end, { choices = choices(WXL.weatherModes), disabled = noWeather })
        kept("weather.intensity", "Forced weather intensity", "slider", 1, function() return WXL.GetWeatherIntensity() end,
            function(value) WXL.SetWeatherIntensity(value, false) end,
            { min = .1, max = 1, step = .05, disabled = function() return noWeather() or WXL.GetWeatherMode() < 2 end })
    end
    -- Grass motion belongs with the other grass settings.
    if WXL.SetGrassSwayDisabledEverywhere then
        local function sway(id, name, get, set)
            local option = { id = "wxl." .. id, name = name, type = "toggle", default = false, category = SECTION,
                group = "Grass", home = { "Visuals", "Water and Terrain" }, keywords = "grass sway wind",
                disabled = function() return not WXL.GrassSwayControlAvailable() end,
                localGet = function() return not not get() end,
                localSet = function(value) set(value or false, false) end }
            S:Register(option)
        end
        sway("grass.still", "Stop grass swaying everywhere", WXL.IsGrassSwayDisabledEverywhere, WXL.SetGrassSwayDisabledEverywhere)
        sway("grass.stillZones", "Stop sway in Hellfire and Bloodmyst",
            WXL.IsGrassSwayDisabledInProblemZones, WXL.SetGrassSwayDisabledInProblemZones)
    end
end

local function quests()
    local Tracker = WXL.Tracker
    if not Tracker then return end
    local behaviors = {}
    for _, widget in ipairs(WXL.widgets or {}) do
        if widget.key and widget.behavior then behaviors[widget.key] = widget.behavior end
    end
    page, tab = "Quest Navigation", nil
    safeGraphics("quest markers are not loaded.")
    local function setting(key, name, kind, default, spec)
        local behavior = behaviors["tracker." .. key]
        if not behavior then return end
        kept("tracker." .. key, name, kind, default, behavior.get, behavior.set, spec)
    end
    group = "Navigation"
    setting("enabled", "Enable quest navigation", "toggle", false)
    local function off()
        local behavior = behaviors["tracker.enabled"]
        return behavior and not behavior.get() or false
    end
    setting("showMarker", "World objective marker", "toggle", true, { disabled = off })
    setting("showDistance", "Marker distance text", "toggle", true, { disabled = off })
    setting("objectiveRings", "Rings on objective creatures", "toggle", true, { disabled = off })
    setting("corpseNavigation", "Corpse navigation", "toggle", true, { disabled = off })
    setting("autoTrack", "Follow the watched quest", "toggle", true, { disabled = off })
    setting("markerAlpha", "Marker opacity", "slider", 165, { min = 0, max = 255, step = 1, disabled = off })
    setting("ringAlpha", "Objective ring opacity", "slider", 217, { min = 0, max = 255, step = 1, disabled = off })
    if Tracker.SelectRelative then
        group = "Selected quest"
        row({ type = "description", label = function() return "Quest: " .. tostring(Tracker.selectedQuestTitle) end })
        local function turn(name, action)
            row({ type = "button", name = name, buttonText = name, action = function() action(); S:Refresh() end })
        end
        turn("Previous quest", function() Tracker.SelectRelative(-1) end)
        turn("Next quest", function() Tracker.SelectRelative(1) end)
        turn("Refresh now", function() Tracker.QueueRefresh(0) end)
    end
end

local original
local function tools()
    if not WXL.OpenObjectEditor then return end
    page, tab, group = "GM Tools", nil, "Game masters"
    row({ type = "description", name = "The object editor keeps its own window so you can work in the world beside it." })
    row({ type = "button", name = "GameObject editor", buttonText = "Open editor",
        disabled = function() return not (WXL.ObjectEditor and WXL.ObjectEditor.authorized) end,
        action = function() S:Close(); WXL.OpenObjectEditor() end })
end

-- One menu: the add-on's game menu button goes, and /wxl opens this section. Commands that change something
-- directly, such as "/wxl time 18:00", still go to the add-on.
local pages = { [""] = "Markers and Outlines", tracker = "Quest Navigation", track = "Quest Navigation",
    navigation = "Quest Navigation", time = "Time, Sky and Weather", weather = "Time, Sky and Weather",
    skybox = "Time, Sky and Weather" }
local function removeMenuButton()
    local button, logout = WarcraftXL_GameMenuButton, GameMenuButtonLogout
    if not (button and logout) then return end
    local shrunk
    local function remove()
        if not button:IsShown() then return end
        local _, anchoredTo = logout:GetPoint(1)
        if anchoredTo == button then
            local point, relativeTo, relativePoint, x, y = button:GetPoint(1)
            logout:ClearAllPoints()
            logout:SetPoint(point, relativeTo, relativePoint, x or 0, y or 0)
        end
        if not shrunk and GameMenuFrame.WarcraftXLExpanded then
            GameMenuFrame:SetHeight(GameMenuFrame:GetHeight() - button:GetHeight() - 1)
            shrunk = true
        end
        button:Hide()
    end
    remove()
    -- The add-on lays its button out again whenever the menu opens; this runs after it.
    GameMenuFrame:HookScript("OnShow", function() button:Show(); remove() end)
end
local function redirect()
    original = SlashCmdList.WARCRAFTXLCONTROL
    if original then
        SlashCmdList.WARCRAFTXLCONTROL = function(message)
            local command = string.lower((message or ""):match("^%s*(.-)%s*$") or "")
            if pages[command] then S:Open(SECTION, pages[command]) else original(message) end
        end
    end
    removeMenuButton()
end

local hook = CreateFrame("Frame")
hook:RegisterEvent("PLAYER_ENTERING_WORLD")
hook:SetScript("OnEvent", function(self)
    WXL = WarcraftXLControl
    -- Without the add-on or its client half there is nothing to show.
    if not (WXL and WXL.DetectBridge and WXL.DetectBridge()) then return end
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    markers()
    chevrons()
    sky()
    quests()
    tools()
    redirect()
    -- The add-on announces its own changes; follow them while the window is open.
    if WXL.RefreshAll then hooksecurefunc(WXL, "RefreshAll", function() S:Refresh() end) end
end)
