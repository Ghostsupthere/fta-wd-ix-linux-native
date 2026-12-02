# DrakeishUI changes from the Linux client

`Addons/DrakeishUI` is DrakeishUI as the Linux client currently runs it.

## What is in the folder

- Every Lua, XML, TOC and text file, including the new modules.
- Only the textures and fonts that the addon bundle's copy does not have (43 files).

The other 1,119 textures and fonts are byte-identical to the bundle's copy, so they are not stored here. **This folder is not a complete addon on its own.** Copy it over a DrakeishUI folder from the bundle.

The old bag files `linux_compat_bags.lua`, `modules/native_bags.lua`, `modules/native_inventory.lua` and `modules/native_inventory_sort.lua` were removed when Bagster replaced them. The TOC and XML files no longer load them, so any copies left in your folder can be deleted.

The bundle also has `modules/bottombarstoggle.lua` and `modules/sidebars.lua`. No XML or TOC file loads either one, so they are not stored here. Copying this folder over yours leaves them alone.

## Seeing what changed

The folder was added in two commits:

1. **`DrakeishUI: base copy from the required-addon bundle (text files)`**: the bundle's versions, unchanged.
2. **`DrakeishUI: Linux client changes`**: our changes. `git show` on this commit gives the full diff.

The base is the bundle copy we received on 2026-11-25. If your files have changed since then, merge the second commit instead of copying over them. One way, from the root of this repo:

```sh
git format-patch -1 b4cc5fc --stdout -- Addons/DrakeishUI > drakeishui-linux.patch
```

Then, inside your own DrakeishUI git checkout:

```sh
git apply -p3 --3way drakeishui-linux.patch
```

If `--3way` cannot find the base files in your checkout, use `git apply -p3 --reject` and resolve the `.rej` files.

## Main additions

- **FTA Settings**, the settings window (`/drakeish`): profiles, export and import, a command for each option, and one place per setting, chosen by what it changes (`route()` in `settings_window.lua`). With the Linux client it also holds the client's visual settings (`visual_options.lua`) and the `WarcraftXLControl` add-on's settings (`warcraftxl_options.lua`).
- **Optional modules** (`modules/dragon`, settings in `dragon_options.lua`): swing timers, personal bars, low health warning, global cooldown bar and others, most off by default.
- **Action bars and layout:** cooldown numbers, end cap fit, keybind mode, element sizes and scale sliders.
- **Unit frames:** health and power text, bar sizes, portrait choices, and a yellow glow on your target in the party and raid frames.
- **Redrawn frame art** (`unit_frame_art.lua`): all the unit frames (player, target, focus, party, pet, target of target and focus target) and the minimap ring use higher-resolution art that follows the bar sizes. The generators are in `tools/drakeishui-art`. If the new files cannot be loaded, the old art is used. The new textures are in `assets`, and a new texture file is only found after a full game restart. Sharper 3D portraits also need the Linux client engine in this repo.
- **Bags:** Bagster's bag, bank and guild bank windows (`modules/bagster`, `modules/bagsort.lua`) replace the game's own. `modules/bagster_native.lua` connects them to the settings window.
- **Chat, footer, fonts and tooltips** options.
- **Nameplates** (`modules/Kui_Nameplates`, options in `nameplate_options.lua`, opened with `/knp`): a "Drakeish" bar texture matching the cast bar, separate name and health fonts, full-length names, a height offset and a debuff row. The debuff row uses the Linux client's `C_NamePlate` API and `nameplate1` to `nameplate64` unit tokens. It does nothing if `C_NamePlate` is missing.
- **Fixes:** the target aura `SetPoint` loop error, and the out-of-range overlay on resized action buttons.

Some features depend on the Linux client engine in this repo and may behave differently on other clients.

## Starting settings

`shipped_defaults.lua` holds the starting look. Edit that one file to change it.

| Table | Applies to |
|---|---|
| `nameplates` | Everyone. These replace Kui Nameplates' built-in defaults. |
| `settings` | New players only. Replaces the default of a settings window option; resetting the option returns to this value. |
| `layout` | New players only. Copied into a character with no saved layout: chat size, message positions, bar and minimap sizes. |
| `frames` | New players only. Frame positions and scales for those characters, and for **Reset Positions**. |

**A new player** is an account with no saved DrakeishUI settings the first time this version runs. The result is remembered in `DrakeishUI_Config.newPlayer`. Everyone else keeps their own settings and the stock defaults, apart from the nameplates.

**If you already use DrakeishUI** you count as a returning player. To get the full starting look, enter this in game:

```
/run DrakeishUI_Config.newPlayer = true; ReloadUI()
```

Then:

- Options you have not changed use the starting values.
- Characters with no saved layout start with the shipped layout.
- On a character with a saved layout, **Reset Positions** applies the shipped frame positions and scales. It does not change bar sizes.

Setting the value to `false` and reloading restores the stock defaults. Layouts that were already saved stay saved.

Other notes:

- Resetting a settings page returns sizes and element scales to their stock values, not to the `layout` table.
- Positions are distances from a screen edge or the centre, so their spacing holds on other screen shapes. They were set on an ultrawide screen at UI scale 0.83. The game's UI scale is a video setting, and the addon does not change it.
- A choice the client does not support falls back: 3D party portraits become 2D without the Linux client's engine support.

## Tests

The tests need `lua5.1` and a complete addon folder (the bundle's copy with this folder copied over it). From the repo root:

```sh
bash tests/drakeishui/run.sh /path/to/DrakeishUI
```

They use a mock of the game API, so they do not replace an in-game check.

## Notes

- `SelectivePackageManifest.json` lists the size and SHA-256 of the complete addon's files. Git line-ending conversion is turned off for this folder so those values stay correct.
- Some files in `tools/drakeishui` are also in this folder. They are currently identical. This folder shows how they fit into the whole addon.
