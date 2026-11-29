-- The minimap ring: centred on the map at every rotation, with the old art as a fallback.
-- modules/minimap.lua is only present in the full addon tree.
local M = ...
local probe = io.open(M.directory .. "/modules/minimap.lua")
if not probe then print("Minimap ring skipped (no modules/minimap.lua)"); return end
probe:close()

for _, name in ipairs({ "MinimapCluster", "Minimap", "MiniMapWorldMapButton", "MinimapZoneTextButton",
    "MinimapZoneText", "MinimapBorderTop", "MinimapZoomIn", "MinimapZoomOut", "GameTimeFrame",
    "MiniMapTrackingButton", "MiniMapTracking", "MinimapBorder", "MinimapNorthTag", "ChatFrame1",
    "MinimalChatAnchor" }) do
    CreateFrame("Frame", name, UIParent)
end
function GetCVar() return M.rotate end
function GetPlayerFacing() return M.facing end

local methods = getmetatable(UIParent).__index
local function build()
    local addon = M.addon()
    addon.config = {}
    M.load(addon, "modules/minimap.lua")
    local host = DrakeishUI_MinimapBorder
    for _, item in ipairs(M.frames) do
        if item.kind == "Texture" and item.parent == host then return host, item end
    end
    error("no ring texture")
end
local function near(a, b) return math.abs(a - b) < 1e-9 end
local function checkPlace(host, size, raise)
    assert(near(host:GetWidth(), size * math.sqrt(2)) and near(host:GetHeight(), host:GetWidth()))
    local p = host.point
    assert(p[1] == "CENTER" and p[2] == Minimap and p[3] == "CENTER" and p[4] == 0 and p[5] == raise)
end

local host, ring = build()
assert(ring:GetTexture():match("\\MinimapRing$") and ring.anchor == host)
checkPlace(host, 165, 0)
-- Turning keeps the middle of the art in the middle of the host.
for _, facing in ipairs({ 0, 1, 2.5, 4 }) do
    M.rotate, M.facing = "1", facing
    M.tick(.1)
    local x, y = 0, 0
    for i = 1, 8, 2 do x, y = x + ring.coords[i] / 4, y + ring.coords[i + 1] / 4 end
    assert(near(x, .5) and near(y, .5), "ring turns off centre")
end

-- A turning ring samples past the art's edges, which repeat: they must be fully clear.
local file = assert(io.open(M.directory .. "/assets/MinimapRing.tga", "rb"))
local data = file:read("*a")
file:close()
local function word(at) return data:byte(at) + 256 * data:byte(at + 1) end
local size = word(13)
assert(data:byte(3) == 2 and data:byte(17) == 32 and size == 512 and word(15) == size)
local function alpha(x, y) return data:byte(18 + (y * size + x) * 4 + 4) end
for i = 0, size - 1 do
    assert(alpha(i, 0) == 0 and alpha(i, size - 1) == 0 and alpha(0, i) == 0 and alpha(size - 1, i) == 0,
        "art touches the texture edge")
end

-- The new file cannot be loaded (added while the game was running): the old art and size.
local setTexture = methods.SetTexture
function methods:SetTexture(path, ...)
    if tostring(path):match("MinimapRing$") then return end
    return setTexture(self, path, ...)
end
local first = #M.frames
DrakeishUI_MinimapBorder = nil
local old, oldRing = build()
methods.SetTexture = setTexture
assert(oldRing:GetTexture():match("uiminimapborder%.blp$"))
checkPlace(old, 160, 1)
print("Minimap ring: centred while turning, clear edges and old art fallback passed")
