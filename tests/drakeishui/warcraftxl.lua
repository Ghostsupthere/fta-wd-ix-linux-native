-- The WarcraftXL section against the real WarcraftXL Control add-on beside the menu, on a stand-in client.
-- Skipped where that add-on (part of the game folder, not of this repository) is not installed.
local M = ...
local X = M.directory .. "/../WarcraftXLControl"
if not io.open(X .. "/WarcraftXLControl.toc") then print("WarcraftXL section: skipped, add-on not installed") return end
local control = io.open("WoW/Source/Ui/Linux/WxlControlOptions.hpp"):read("*a")
local defs, values, ranges = {}, {}, {}
for name, field, low, high in control:gmatch('WXL_OPT_%u+%("([%w%.]+)", (%w+), ([%d%.]+), ([%d%.]+)%)') do
  local init = assert(control:match("%f[%w]"..field.." = ([%d%.]+)"), field)
  defs[name], values[name], ranges[name] = tonumber(init), tonumber(init), {tonumber(low), tonumber(high)}
end
local saves = 0
local env = {}
for key, initial in io.open("Engine/Source/ModernAssets/WxlGrass/EnvironmentOptions.hpp"):read("*a"):gmatch('{"([%w%.]+)", [%-%d%.]+, [%-%d%.]+, ([%-%d%.]+), %a+}') do env[key] = tonumber(initial) end
function WarcraftXL_EnvironmentAvailable() return true end
function WarcraftXL_GetEnvironmentOption(key) return env[key] end
function WarcraftXL_GetEnvironmentOptionDefault(key) return env[key] end
function WarcraftXL_SetEnvironmentOption(key, value) env[key] = value; return true end
function WarcraftXL_SaveEnvironmentOptions() return true end
function WarcraftXL_GetEnvironmentStatus() return "grass ready", "lights ready", "not run" end
function WarcraftXL_IsAvailable() return true end
function WarcraftXL_GetVersion() return 2 end
function WarcraftXL_GetOption(k) return values[k] end
function WarcraftXL_GetOptionDefault(k) return defs[k] end
function WarcraftXL_SetOption(k, v) if not ranges[k] then return false end values[k]=math.max(ranges[k][1],math.min(ranges[k][2],v)); return true, values[k] end
function WarcraftXL_SaveOptions() saves=saves+1; return true end
local safe=true
function WarcraftXL_IsSafeGraphics() return safe end
function WarcraftXL_IsVisualEnvironmentOn() return false end
function WarcraftXL_ResetOptions() return true end
local noop=function() end
local probe=CreateFrame("Frame"); local meta=getmetatable(probe).__index
setmetatable(meta,{__index=function(_,k) if type(k)=="string" and k:match("^[A-Z]") and (k:match("^Set") or k:match("^Enable") or k:match("^Register") or k:match("^Clear") or k:match("^Start") or k:match("^Stop")) then return noop end end})
for _,k in ipairs({"GetBackdrop","GetDisabledTexture","LockHighlight","SetHitRectInsets","SetNormalTexture","SetPushedTexture","SetHighlightTexture","SetDisabledTexture","SetCheckedTexture","SetDisabledCheckedTexture"}) do meta[k]=meta[k] or noop end
GetSpellInfo=function() end
GetAuctionItemSubClasses=function() end
FauxScrollFrame_Update=function() end; FauxScrollFrame_GetOffset=function() return 0 end; FauxScrollFrame_SetOffset=function() end
meta.GetNormalTexture=noop; meta.GetPushedTexture=noop; meta.GetHighlightTexture=noop; meta.GetCheckedTexture=noop; meta.GetDisabledCheckedTexture=noop; meta.GetThumbTexture=noop
meta.GetVerticalScrollRange=function() return 0 end; meta.GetVerticalScroll=function() return 0 end
meta.GetPoint=function(self) if self.point then return unpack(self.point) end end
meta.HookScript=meta.HookScript
GetZoneText=function() return "x" end; GetRealZoneText=GetZoneText; RegisterAddonMessagePrefix=noop; SendAddonMessage=noop
GetNumQuestLogEntries=function() return 0 end; GetQuestLogSelection=function() return 0 end; GetNumQuestWatches=function() return 0 end
IsLoggedIn=function() return true end; UnitIsDeadOrGhost=function() return false end; PlaySound=noop; GetQuestLogTitle=noop
function HideUIPanel(f) f:Hide() end
GameMenuFrame=CreateFrame("Frame","GameMenuFrame",UIParent); GameMenuFrame:SetHeight(200)
GameMenuButtonLogout=CreateFrame("Button","GameMenuButtonLogout",GameMenuFrame); GameMenuButtonLogout:SetSize(144,21); GameMenuButtonLogout:SetPoint("TOP",GameMenuFrame,"TOP",0,-100)
local loadFailures={}
for line in io.lines(X.."/WarcraftXLControl.toc") do line=line:gsub("\r","") if line:match("%.lua$") then
  local ok,e=pcall(function() assert(loadfile(X.."/"..line))("WarcraftXLControl",{}) end); if not ok then print("LOAD",line,e) end end end
M.event("ADDON_LOADED","WarcraftXLControl"); M.event("PLAYER_LOGIN")
local addon=M.addon(); addon.Layout={DB=function() return {} end}
M.load(addon,"settings_profiles.lua"); M.load(addon,"visual_options.lua"); M.load(addon,"warcraftxl_options.lua"); M.load(addon,"settings_window.lua")
local S=addon.Settings
M.event("ADDON_LOADED","DrakeishUI"); M.event("PLAYER_ENTERING_WORLD")
local n,ids=0,{}
for _,o in ipairs(S.options) do if o.category=="WarcraftXL" then n=n+1; ids[o.id]=true; local v=S:Get(o.id); assert(v~=nil,o.id) end end
assert(n >= 60, "only " .. n .. " settings")
for _,w in ipairs(WarcraftXLControl.widgets) do
  local k=w.key
  if k and (k:match("^%a+%.%a+") ) then
    local have = ids["wxl."..k] or ids["wxl."..k:gsub("^frontalGuide","guide"):gsub("^visual%.",""):gsub("%.id$","")]
    local sway = { ["visual.grassSway.disableAll"] = "wxl.grass.still", ["visual.grassSway.disableProblemZones"] = "wxl.grass.stillZones" }
    have = have or (sway[k] and S.byID[sway[k]]) or S.byID["visuals." .. k]
    assert(have or k:match("^readability"), "old window control without a match: " .. k)
  end
end
assert(S:Set("wxl.elite.opacity",.8) and math.abs(values["elite.opacity"]-.8)<1e-4)
assert(math.abs(S:Get("wxl.normal.opacity")-.56)<1e-4,"default shown unrounded")
assert(S:Set("wxl.time.enabled",true) and S:Set("wxl.time.minutes",390) and WarcraftXLControl.GetVisualTimeMinutes()==390)
M.tick(2); assert(saves>=1,"not saved")
for _,page in ipairs({"Markers and Outlines","Chevrons","Time, Sky and Weather","Quest Navigation","GM Tools"}) do S:Open("WarcraftXL",page); assert(DrakeishUISettingsWindow:IsVisible()) end
-- Launcher switches that override a page are said so on it, and quest navigation is off until chosen.
assert(S.byID["wxl.tracker.enabled"].default == false, "quest navigation default")
local function shown(text)
  for _,f in ipairs(M.frames) do if f.GetText and f:IsVisible() and tostring(f:GetText()):find(text,1,true) then return true end end
  for _,f in ipairs(M.frames) do local t=f.title; if t and f:IsShown() and t.GetText and tostring(t:GetText()):find(text,1,true) then return true end end
  return false
end
for _,case in ipairs({{"WarcraftXL","Markers and Outlines","markers and outlines are not loaded"},{"WarcraftXL","Quest Navigation","quest markers are not loaded"},
    {"Visuals","Lighting","lamp and torch lighting is not loaded"},{"Visuals","Water and Terrain","grass wind and parting are not loaded"},
    {"Visuals","Sky and Atmosphere","Modern visual environment is off"}}) do
  S:Open(case[1],case[2]); assert(shown(case[3]), case[2])
end
S:Open("WarcraftXL","Time, Sky and Weather"); assert(not shown("Safe graphics is on"), "notice on an unaffected page")
S:Open("Visuals","Water and Terrain"); S:Open("Visuals","Performance")
S:Open("WarcraftXL","Chevrons")
for _,f in ipairs(M.frames) do if f.GetText and f:GetText()=="Reset this page" then f.scripts.OnClick(f) end end
assert(math.abs(values["elite.opacity"]-defs["elite.opacity"])<1e-4,"page reset")
assert(WarcraftXLControl.IsVisualTimeEnabled(),"another page reset")
S:Close(); SlashCmdList.WARCRAFTXLCONTROL("tracker"); assert(DrakeishUISettingsWindow:IsVisible()); S:Close()
SlashCmdList.WARCRAFTXLCONTROL("time 18:00"); assert(WarcraftXLControl.GetVisualTimeMinutes()==1080)
assert(WarcraftXL_GameMenuButton and not WarcraftXL_GameMenuButton:IsShown(),"old menu button still shown")
local _,to=GameMenuButtonLogout:GetPoint(1); assert(to==GameMenuFrame,"logout left hanging"); assert(GameMenuFrame:GetHeight()==200,"height "..GameMenuFrame:GetHeight())
WarcraftXL_GameMenuButton:Show(); GameMenuFrame:Hide(); GameMenuFrame:Show(); assert(not WarcraftXL_GameMenuButton:IsShown() and GameMenuFrame:GetHeight()==200)
print(("WarcraftXL section: %d settings against the real add-on, saving, page reset, /wxl and one game menu button passed"):format(n))
