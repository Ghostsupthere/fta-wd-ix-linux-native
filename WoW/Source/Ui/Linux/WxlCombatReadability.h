#ifndef WOW_SOURCE_UI_LINUX_WXLCOMBATREADABILITY_H
#define WOW_SOURCE_UI_LINUX_WXLCOMBATREADABILITY_H

// Native port of WarcraftXL's wxl-combat-readability: the WarcraftXL_ReadabilityAvailable /
// Get / Set / Reset Lua bridge the control add-on uses for its optional frontal guide. It only
// stores the settings; the unit-outline renderer (WxlUnitOutline) reads and draws them.

#if defined(WOWDECOMP_LINUX)

#include "Engine/Source/ModernAssets/WxlCombatReadability/ReadabilitySettings.hpp"

void WxlRegisterCombatReadabilityLua();
wxl::readability::Settings WxlReadabilitySnapshot();

#endif  // WOWDECOMP_LINUX

#endif
