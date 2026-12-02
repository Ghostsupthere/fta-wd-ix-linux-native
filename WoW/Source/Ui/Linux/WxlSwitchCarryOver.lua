-- The launcher no longer switches quest drawing or unit markers; carries an account's old choice into the
-- WarcraftXLControl add-on's saved settings once. Runs on entering the world, after add-ons have loaded.
local WXL, db = WarcraftXLControl, nil
if not (WXL and WarcraftXL_GetOldLauncherChoice) then return end
WarcraftXLControlDB = WarcraftXLControlDB or {}
db = WarcraftXLControlDB
if db.launcherSwitches then return end
if WarcraftXL_GetOldLauncherChoice("quests") == false then
    db.tracker = db.tracker or {}
    db.tracker.enabled = false
    if WXL.Tracker and WXL.Tracker.ApplyNativeSettings then WXL.Tracker.ApplyNativeSettings() end
end
if WarcraftXL_GetOldLauncherChoice("markers") == false and db.frontalGuide and db.frontalGuide.enabled then
    db.frontalGuide.enabled = false
    if WXL.SetFrontalGuideSetting then WXL.SetFrontalGuideSetting("enabled", false, false) end
end
db.launcherSwitches = 1
