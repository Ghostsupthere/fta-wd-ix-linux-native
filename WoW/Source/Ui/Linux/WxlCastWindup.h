#ifndef WOW_SOURCE_UI_LINUX_WXLCASTWINDUP_H
#define WOW_SOURCE_UI_LINUX_WXLCASTWINDUP_H

// Cast wind-up timing. The precast animation of a spell normally plays at its authored speed, so a 3 s cast with
// a 1 s wind-up clip finishes the clip early and holds the last pose. With the CVar wxlCastWindupScale above 0 the
// clip is stretched toward the cast time, between half and double speed. 0 keeps the authored speed.
//   /console wxlCastWindupScale 0      original behaviour
//   /console wxlCastWindupScale 1      follow the cast bar (default)
// Ported from the Windows source of 2026-11-30 (ClientPreferences.cpp CastWindupSpeed).

#include <algorithm>
#include <cstdint>

// Playback speed for a clip of clipMs when the cast takes castMs. Invalid or indefinite cast times keep 1.
inline float WxlCastWindupFit(uint32_t clipMs, int32_t castMs, float strength) {
    if (!clipMs || castMs <= 0 || castMs == INT32_MAX) return 1.0f;
    const float s = std::clamp(strength, 0.0f, 1.0f);
    const float fitted = std::clamp(static_cast<float>(clipMs) / static_cast<float>(castMs), 0.5f, 2.0f);
    return 1.0f + s * (fitted - 1.0f);
}

#if defined(WOWDECOMP_LINUX)
void WxlCastWindupRegisterCVar();
float WxlCastWindupSpeed(uint32_t clipMs, int32_t castMs, uint32_t spellId);
#endif

#endif
