-- Settings and stock container hooks for the optional modules in modules/dragon (from the Windows copy).
-- Loads after settings_profiles.lua, which the module files themselves load before.
local _, addon = ...
local S, newItems = addon.Settings, addon.NewItems
newItems:AttachContainers(function() return true end)
hooksecurefunc("ContainerFrame_Update", function(frame)
    if frame and frame.size then newItems:UpdateContainer(frame) end
end)
if ContainerFrameItemButton_OnEnter then
    hooksecurefunc("ContainerFrameItemButton_OnEnter", function(button) newItems:OnSlotEnter(button) end)
end
for index=1,NUM_CONTAINER_FRAMES do
    local frame=_G["ContainerFrame"..index]
    if frame then frame:HookScript("OnHide", function(self) newItems:OnContainerHide(self) end) end
end

local function section(module, category, group, refresh)
    local options = {}
    local function apply()
        local db = addon:GetModuleConfig(module)
        for _,option in ipairs(options) do
            local value = S:Get(option.id)
            if value ~= nil then db[option.key] = value end
        end
        if refresh then refresh(db) end
    end
    return function(key, name, kind, spec)
        local option = spec or {}
        option.id, option.key = "dragon."..module.."."..key, key
        option.name, option.type, option.default = name, kind or "toggle", addon:GetModuleDefault(module,key)
        option.category, option.group, option.apply, option.protected = category, group, apply, true
        if option.choices then
            local valid = {}
            for _,choice in ipairs(option.choices) do valid[choice.value]=true end
            option.validate = function(value) if valid[value] then return value end end
        end
        options[#options+1] = option
        S:Register(option)
    end
end

section("equipmentcompare","Tooltips","Equipment",addon.RefreshEquipmentCompareSystem)("enabled","Compare equipped items")
section("itemownership","Tooltips","Inventory",addon.RefreshItemOwnershipSystem)("enabled","Item counts across characters")
local money = section("altmoney","Bags","Character gold",function(db)
    if db.enabled then addon.ApplyAltMoneySystem() else addon.RestoreAltMoneySystem() end
end)
money("enabled","Show character gold in money tooltips")
money("show_all_realms","Include other realms")
section("minimapping","Minimap","Group pings")("enabled","Show the player who pinged")
local invite=section("autoaccept","General","Group invitations",addon.RefreshAutoAcceptCaches)
invite("friends","Accept party invitations from friends")
invite("guild","Accept party invitations from guild members")
local hp=section("hp_low_alert","Unit Frames","Low health warning",addon.RefreshHpLowAlertSystem)
hp("enabled","Warn at low health")
hp("threshold","Health threshold (%)","slider",{min=5,max=80,step=1})
hp("flashEnabled","Flash the screen edges")
hp("soundEnabled","Play the warning sound")
hp("useClassColor","Use my class color")
hp("flashOpacity","Flash opacity","slider",{min=.05,max=1,step=.05})
local items=section("newitems","Bags","New items",function() newItems:Refresh() end)
items("new_items","Highlight newly acquired items")
items("new_clear_on_close","Clear highlights when a bag closes")
items("new_ignore_junk","Skip poor-quality items")
items("new_glow_style","Highlight style","dropdown",{choices={{value="border",name="Border"},{value="starburst",name="Starburst"}}})
local camera=section("camera","General","Camera",addon.RefreshCamera)
camera("max_distance","Extend maximum camera distance")
camera("factor","Maximum camera distance factor","slider",{min=1,max=3.4,step=.1})
section("keypress","Action Bars","Action keys",function() if IsLoggedIn() then addon.RefreshKeyPress() end end)("enabled","Activate actions on key press")
-- These skins change stock frame layout. Reloading the UI reconstructs the underlying frames.
section("mail","General","Panel appearance",function(db)
    if db.enabled then addon.ApplyMailSystem() end
end)("enabled","Modern mailbox (reload to restore)")
section("questdialog","General","Panel appearance",function(db)
    if db.enabled then addon.ApplyQuestDialogSystem() end
end)("enabled","Modern quest and gossip dialogs (reload to restore)")
section("taxiframe","General","Panel appearance",function(db)
    if db.enabled then addon.ApplyTaxiFrameSystem() end
end)("enabled","Modern flight map (reload to restore)")

local resource=section("personalresource","Unit Frames","Personal resource display",addon.RefreshPersonalResourceSystem)
resource("enabled","Show personal health and power bars")
resource("visibility","Visibility","dropdown",{choices={{value="always",name="Always"},{value="combat",name="In combat"}}})
resource("class_color","Use class color for health")
resource("bar_text","Show health and power values")
resource("hide_alt_power","Hide alternate power")
resource("bar_width","Bar width (%)","slider",{min=50,max=150,step=5})
resource("health_height","Health height","slider",{min=10,max=30,step=1})
resource("power_height","Power height","slider",{min=10,max=30,step=1})
section("swingtimer","Action Bars","Weapon swings",addon.RefreshSwingTimerSystem)("enabled","Show weapon swing timers")

local farm=section("farm","Minimap","Gathering",function() addon.Layout:RefreshBars() end)
farm("enabled","Enlarge minimap for gathering")
farm("scale","Gathering map scale","slider",{min=1,max=2,step=.1})
section("gcd","Cast Bar","Global cooldown",addon.RefreshGlobalCooldown)("enabled","Show global cooldown bar")
