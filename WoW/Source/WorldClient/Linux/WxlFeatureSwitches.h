#ifndef WOW_SOURCE_WORLDCLIENT_LINUX_WXLFEATURESWITCHES_H
#define WOW_SOURCE_WORLDCLIENT_LINUX_WXLFEATURESWITCHES_H

// Startup switches of the visual features whose settings live in game; see
// Engine/Source/ModernAssets/WxlFeatureSwitches.hpp.

#if defined(WOWDECOMP_LINUX)

// "Safe graphics" (WXL_SAFE_GRAPHICS in WarcraftXL.cfg), the troubleshooting switch.
bool WxlSafeGraphics();
// Whether a feature may load: not under Safe graphics, and not forced off by an environment variable of its
// old profile key. The profile file's old value is not consulted; it is only carried over once.
bool WxlFeatureAllowed(const char* oldKey);
// Whether the launcher's old choice for `area` still has to be carried into the in-game settings.
bool WxlCarryOverPending(const char* area);
void WxlCarryOverDone(const char* area);
// Puts the profile's "off" choices that are read straight from the environment into it. Call first in main().
void WxlApplyProfileEnvironment();
void WxlRegisterFeatureSwitchLua();

#endif  // WOWDECOMP_LINUX

#endif
