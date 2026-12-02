-- Spell 61304 is the global cooldown queried by DragonUI. Move UI owns the anchor.
local _,addon=...
local anchor,bar
local function update(self)
    local remaining=self.ends-GetTime()
    if remaining<=0 then self:Hide() else self:SetValue(remaining) end
end
local function cooldown()
    local start,duration
    if C_Spell and C_Spell.GetSpellCooldown then
        local info=C_Spell.GetSpellCooldown(61304)
        if info then start,duration=info.startTime,info.duration end
    else start,duration=GetSpellCooldown(61304) end
    if not start or not duration or duration<=0 or start+duration<=GetTime() then bar:Hide();return end
    bar.ends=start+duration
    bar:SetMinMaxValues(0,duration)
    bar:Show()
    update(bar)
end
function addon.RefreshGlobalCooldown()
    local enabled=addon:IsModuleEnabled("gcd")
    if not enabled then
        if bar then bar:UnregisterAllEvents();bar:Hide() end
        return
    end
    if not bar then
        anchor=addon.DragonHUD.CreateAnchor(200,5,"GCD")
        anchor:SetPoint("CENTER",UIParent,"CENTER",0,-145)
        bar=CreateFrame("StatusBar","DrakeishUIGlobalCooldown",anchor)
        bar:SetAllPoints(anchor)
        bar:EnableMouse(false)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetStatusBarColor(1,.78,.22)
        bar.back=bar:CreateTexture(nil,"BACKGROUND")
        bar.back:SetAllPoints(bar)
        bar.back:SetTexture(0,0,0,.55)
        bar:SetScript("OnEvent",cooldown)
        bar:SetScript("OnUpdate",update)
    end
    bar:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    bar:RegisterEvent("PLAYER_ENTERING_WORLD")
    cooldown()
end
