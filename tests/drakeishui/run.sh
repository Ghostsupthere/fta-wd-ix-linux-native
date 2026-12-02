#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
directory="$(realpath "${1:-tools/drakeishui}")"
for test in cooldowns settings batch round2 portraits portraits_legacy interface party_events tooltip unit_bars stock_bars frame_art combat_glow player_art target_art small_art party_art minimap_ring element_scale nameplates shipped_defaults pretty_tooltip profiles bagster todo_polish raid_frames settings_split unit_text_all dragon_modules visuals warcraftxl; do
    lua5.1 - "$directory" "$test" <<'LUA'
local mock = dofile("tests/drakeishui/mock.lua")
mock.directory = arg[1]
assert(loadfile("tests/drakeishui/" .. arg[2] .. ".lua"))(mock)
LUA
done
