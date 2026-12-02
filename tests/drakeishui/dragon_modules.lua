-- The optional modules in modules/dragon: all load in the real order, start off, and the settings reach them.
local M = ...
local addon = M.addon()
addon._dir = [[Interface\AddOns\DrakeishUI\assets\]]
DrakeishUI_BagDB = nil
local order = { "equipmentcompare", "itemownership", "altmoney", "hp_low_alert", "minimap_ping", "autoaccept",
    "camera", "bags_newitems", "taxiframe", "mail", "questdialog", "keypress", "hud",
    "LibSwingTimer-1.0/LibSwingTimer-1.0", "personalresource", "swingtimer", "gcd" }
-- Every file must be listed in modules.xml in this order, nothing else from dragon\.
local xml = assert(io.open(M.directory .. "/modules/modules.xml")):read("*a")
local listed = {}
for file in xml:gmatch('<Script file="dragon\\([^"]+)"') do listed[#listed + 1] = (file:gsub("%.lua$", ""):gsub("\\", "/")) end
assert(table.concat(listed, ",") == table.concat(order, ","), "modules.xml dragon list: " .. table.concat(listed, ","))
assert(M.directory and io.open(M.directory .. "/modules/dragon/options.lua") == nil, "options.lua must not ship as a module")

-- stand-ins
_G.ContainerIDToInventoryID = _G.ContainerIDToInventoryID or function() end
-- Stock constants and functions the files read while loading.
NUM_BAG_SLOTS, NUM_BANKBAGSLOTS, NUM_BANKGENERIC_SLOTS = 4, 7, 28
BACKPACK_CONTAINER, BANK_CONTAINER, KEYRING_CONTAINER = 0, -1, -2
function IsLoggedIn() return true end
function ContainerIDToInventoryID(bag) return bag + 19 end
strmatch, strfind, strsub, strlen, strlower, strupper, strrep, strbyte, strchar = string.match, string.find,
    string.sub, string.len, string.lower, string.upper, string.rep, string.byte, string.char
tinsert, tremove, getn, floor, ceil, abs, min, max = table.insert, table.remove, table.getn or function(t) return #t end,
    math.floor, math.ceil, math.abs, math.min, math.max
_G.GetSpellInfo = _G.GetSpellInfo or function() end
-- Stock things the files hook while loading.
NUM_CONTAINER_FRAMES = 13
for _, name in ipairs({ "ContainerFrame_Update", "ContainerFrameItemButton_OnEnter" }) do _G[name] = _G[name] or function() end end
for i = 1, NUM_CONTAINER_FRAMES do CreateFrame("Frame", "ContainerFrame" .. i, UIParent) end

addon.Fonts = { PRIMARY = "Fonts\\FRIZQT__.TTF" }
addon.Layout = { entries = {}, DB = function() return {} end, SetEditing = function() end,
    RefreshBars = function() end, RefreshBags = function() end }
assert(loadfile(M.directory .. "/libs/LibStub/LibStub.lua"))()
assert(loadfile(M.directory .. "/modules/DragonflightUI/Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua"))()
M.load(addon, "utils/events.lua")
M.load(addon, "modules/native_bridge.lua")
-- Activate-on-key-press is on by default, so its binding calls run at login.
for _, name in ipairs({ "SetOverrideBinding", "SetOverrideBindingSpell", "SetOverrideBindingClick",
    "SetOverrideBindingItem", "SetOverrideBindingMacro", "ClearOverrideBindings" }) do
    _G[name] = _G[name] or function() end
end
GetBindingAction = GetBindingAction or function() return "" end
GetBindingKey = GetBindingKey or function() end
M.load(addon, "settings_profiles.lua")
for _, file in ipairs(order) do
    local ok, err = pcall(M.load, addon, "modules/dragon/" .. file .. ".lua")
    assert(ok, file .. ": " .. tostring(err))
end
local ok, err = pcall(M.load, addon, "dragon_options.lua")
assert(ok, "dragon_options.lua: " .. tostring(err))

M.event("ADDON_LOADED", "DrakeishUI")
M.event("PLAYER_LOGIN")
M.event("PLAYER_ENTERING_WORLD")

local S = addon.Settings
local modules = { "equipmentcompare", "itemownership", "altmoney", "hp_low_alert", "minimapping", "autoaccept",
    "camera", "newitems", "taxiframe", "mail", "questdialog", "keypress", "gcd", "farm", "personalresource", "swingtimer" }
for _, name in ipairs(modules) do
    local config = addon:GetModuleConfig(name)
    assert(type(config) == "table", name .. ": no config")
    -- Activate-on-key-press is the one module that starts on.
    assert(name == "keypress" or name == "taxiframe" or (config.enabled ~= true and config.new_items ~= true and config.max_distance ~= true),
        name .. " starts on")
end
assert(addon:GetModuleConfig("autoaccept").friends == false and addon:GetModuleConfig("autoaccept").guild == false)
assert(addon:GetModuleConfig("swingtimer").mainhand.width == 307)

local count = 0
for _, option in ipairs(S.options) do if option.id:find("^dragon%.") then count = count + 1 end end
assert(count == 35, "dragon options registered: " .. count)
assert(S:Get("dragon.swingtimer.enabled") == false and S:Get("dragon.mail.enabled") == false)
assert(S:Get("dragon.keypress.enabled") == true and S:Get("dragon.taxiframe.enabled") == true)

-- Ticking a box reaches the module's saved settings.
assert(S:Set("dragon.hp_low_alert.threshold", 45) and addon:GetModuleConfig("hp_low_alert").threshold == 45)
assert(S:Set("dragon.altmoney.show_all_realms", true) and addon:GetModuleConfig("altmoney").show_all_realms == true)
assert(S:Set("dragon.newitems.new_glow_style", "starburst") and addon:GetModuleConfig("newitems").new_glow_style == "starburst")
assert(not S:Set("dragon.newitems.new_glow_style", "nonsense") or addon:GetModuleConfig("newitems").new_glow_style ~= "nonsense")
print("Dragon modules: 17 files load in order, start off (key press and flight map on), 35 settings reach their modules passed")
