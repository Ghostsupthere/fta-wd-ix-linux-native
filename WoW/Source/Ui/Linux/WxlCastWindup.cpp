#include "WoW/Source/Ui/Linux/WxlCastWindup.h"

#if defined(WOWDECOMP_LINUX)

#include "Engine/Source/ConsoleBase/ConsoleVar.h"
#include "Engine/Source/ConsoleBase/Types.h"
#include "Engine/Source/ModernAssets/NativeDiagnostic.h"

namespace {
CVar* g_windupCVar = nullptr;
}

void WxlCastWindupRegisterCVar() {
    g_windupCVar = CVar::Register("wxlCastWindupScale", "Cast wind-up timing strength from 0 to 1", 1, "1", nullptr,
                                  CATEGORY_GRAPHICS, false, nullptr, false);
}

float WxlCastWindupSpeed(uint32_t clipMs, int32_t castMs, uint32_t spellId) {
    const float strength = g_windupCVar ? g_windupCVar->m_floatValue : 0.0f;
    const float speed = WxlCastWindupFit(clipMs, castMs, strength);
    WxlNativeDiagnostic("cast windup spell=%u clip=%u cast=%d strength=%.2f speed=%.4f", spellId, clipMs, castMs,
                        strength, speed);
    return speed;
}

#endif
