-- Party frame power bars must follow this client's power events (ticket #14: mana looked frozen between pulls).
-- Only the packaged addon carries the Dragonflight party module, so a source directory skips this check.
local M = ...
local file
for _, path in ipairs({ "modules/DragonflightUI/Modules/partyframes.lua", "modules/dragonflightui/modules/partyframes.lua" }) do
    local handle = io.open(M.directory .. "/" .. path, "rb")
    if handle then file = handle:read("*a"); handle:close(); break end
end
if not file then print("Party frame power events skipped (no party module in this directory)") return end
for _, event in ipairs({ "UNIT_MANA", "UNIT_ENERGY", "UNIT_RAGE", "UNIT_RUNIC_POWER", "UNIT_MAXMANA" }) do
    assert(file:find('"' .. event .. '"', 1, true), "party frames do not register " .. event)
end
assert(file:find("partyUnitEvents[event]", 1, true), "party frames do not refresh on power events")
assert(loadstring(file), "party frame module does not compile")
-- Showing a member's frame must go through UpdatePartyFrame, which keeps it hidden in compact raid mode.
-- A bare Show() at login left blank "Offline" frames beside the raid frames.
local login = file:match('if event == "PLAYER_LOGIN" then(.-)HookPartyFramePositioning%(%)')
local delayed = file:match("local initTimer(.-)function DrakeishUI_RefreshPartyFrames") or file:match("local initTimer(.*)")
local delayedBody = delayed and delayed:match("^(.-)SetPartyFrameScale") or delayed
assert(login and not login:find("frame:Show()", 1, true), "login shows party frames without the raid check")
assert(delayedBody and not delayedBody:find("frame:Show()", 1, true), "delayed start-up shows party frames without the raid check")
print("Party frame power events and raid-mode start-up passed")
