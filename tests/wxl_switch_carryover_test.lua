-- luajit tests/wxl_switch_carryover_test.lua   (or lua5.1)
local SCRIPT = "WoW/Source/Ui/Linux/WxlSwitchCarryOver.lua"
local choice, applied, guide
local function run(db, markers, quests)
    WarcraftXLControlDB = db
    applied, guide = 0, nil
    WarcraftXL_GetOldLauncherChoice = function(name) if name == "markers" then return markers end return quests end
    WarcraftXLControl = { Tracker = { ApplyNativeSettings = function() applied = applied + 1 end },
        SetFrontalGuideSetting = function(path, value) guide = { path, value } end }
    dofile(SCRIPT)
    return WarcraftXLControlDB
end

-- Both boxes off (the shipped profile): a new account gets quest navigation off.
local db = run(nil, false, false)
assert(db.tracker.enabled == false and db.launcherSwitches == 1 and applied == 1)

-- An account whose add-on said "on" while the box was off is turned off, and its other settings stay.
db = run({ tracker = { enabled = true, markerAlpha = 90 }, frontalGuide = { enabled = true, range = 12 } }, false, false)
assert(db.tracker.enabled == false and db.tracker.markerAlpha == 90)
assert(db.frontalGuide.enabled == false and db.frontalGuide.range == 12 and guide[1] == "enabled" and guide[2] == false)

-- Boxes on: nothing changes.
db = run({ tracker = { enabled = true }, frontalGuide = { enabled = true } }, true, true)
assert(db.tracker.enabled == true and db.frontalGuide.enabled == true and applied == 0 and guide == nil)

-- Only once: what the player turns on afterwards stays on.
db = run({ launcherSwitches = 1, tracker = { enabled = true } }, false, false)
assert(db.tracker.enabled == true and applied == 0)

-- Without the add-on nothing is written, so it is still carried over once the add-on is enabled.
WarcraftXLControl, WarcraftXLControlDB = nil, nil
dofile(SCRIPT)
assert(WarcraftXLControlDB == nil)
print("switch carry-over: quest navigation and frontal guide passed")
