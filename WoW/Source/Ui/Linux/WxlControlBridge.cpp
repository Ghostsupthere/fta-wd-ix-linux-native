#include "WoW/Source/Ui/Linux/WxlControlBridge.h"

#if defined(WOWDECOMP_LINUX)

#include <cstddef>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <string>

#include "Engine/Source/FrameScript/FrameScript.h"
#include "WoW/Source/Ui/Linux/WxlControlOptions.hpp"
#include "WoW/Source/WorldClient/Linux/WxlFeatureSwitches.h"
#include "WoW/Source/WorldClient/Linux/WxlGrassMotion.h"
#include "WoW/Source/WorldClient/Linux/WxlUnitOutline/gpu/Control.hpp"
#include "WoW/Source/WorldClient/Linux/WxlVisualEnvironment.h"
#include "Engine/Source/lua-5.1/src/lauxlib.h"
#include "Engine/Source/lua-5.1/src/lua.h"

namespace {

// Matches wxl::gpu::control::kApiVersion (= 2) from the real WarcraftXL
// control ABI, so bridgeVersion round-trips a plausible number. Nothing on
// the Lua side currently gates on a minimum version.
constexpr double kApiVersion = 2.0;

using namespace wxl::control;

Settings g_settings;
std::filesystem::path g_iniPath;

bool Save();

// Read once, before the interface can ask for a value.
void Load() {
    if (!g_iniPath.empty()) return;
    std::error_code error;
    const auto executable = std::filesystem::canonical("/proc/self/exe", error);
    g_iniPath = (error ? std::filesystem::current_path() : executable.parent_path()) / "WTF/WXL/Control.ini";
    std::ifstream in(g_iniPath, std::ios::binary);
    std::stringstream buffer;
    if (in) buffer << in.rdbuf();
    if (!WxlCarryOverPending("control")) {
        Parse(buffer.str(), g_settings);
        return;
    }
    g_settings = CarryOver(buffer.str(), WxlProfileEnabled("WXL_UNIT_OVERLAYS", false));
    if (Save()) WxlCarryOverDone("control");
}

bool Save() {
    if (g_iniPath.empty()) return false;
    std::error_code error;
    std::filesystem::create_directories(g_iniPath.parent_path(), error);
    const std::filesystem::path temporary = g_iniPath.string() + ".tmp";
    {
        std::ofstream out(temporary, std::ios::binary | std::ios::trunc);
        const std::string text = Format(g_settings);
        out.write(text.data(), static_cast<std::streamsize>(text.size()));
        out.flush();
        if (!out) { std::filesystem::remove(temporary, error); return false; }
    }
    std::filesystem::rename(temporary, g_iniPath, error);
    if (error) { std::filesystem::remove(temporary, error); return false; }
    return true;
}

int32_t Script_WarcraftXL_IsAvailable(lua_State* L) {
    lua_pushboolean(L, 1);
    return 1;
}

int32_t Script_WarcraftXL_GetVersion(lua_State* L) {
    lua_pushnumber(L, kApiVersion);
    return 1;
}

int32_t Script_WarcraftXL_GetOption(lua_State* L) {
    if (!lua_isstring(L, 1)) {
        lua_pushnil(L);
        return 1;
    }

    const Option* option = FindOption(lua_tolstring(L, 1, nullptr));

    if (!option) {
        lua_pushnil(L);
        return 1;
    }

    lua_pushnumber(L, ReadOptionValue(g_settings, *option));
    return 1;
}

int32_t Script_WarcraftXL_SetOption(lua_State* L) {
    if (!lua_isstring(L, 1) || !lua_isnumber(L, 2)) {
        lua_pushboolean(L, 0);
        lua_pushnil(L);
        return 2;
    }

    const Option* option = FindOption(lua_tolstring(L, 1, nullptr));

    if (!option) {
        lua_pushboolean(L, 0);
        lua_pushnil(L);
        return 2;
    }

    WriteOptionValue(g_settings, *option, lua_tonumber(L, 2));
    lua_pushboolean(L, 1);
    lua_pushnumber(L, ReadOptionValue(g_settings, *option));
    return 2;
}

int32_t Script_WarcraftXL_SaveOptions(lua_State* L) {
    lua_pushboolean(L, Save() ? 1 : 0);
    return 1;
}

int32_t Script_WarcraftXL_GetOptionDefault(lua_State* L) {
    const Option* option = lua_isstring(L, 1) ? FindOption(lua_tolstring(L, 1, nullptr)) : nullptr;
    if (!option) {
        lua_pushnil(L);
        return 1;
    }
    lua_pushnumber(L, ReadOptionValue(Settings{}, *option));
    return 1;
}

int32_t Script_WarcraftXL_ResetOptions(lua_State* L) {
    g_settings = Settings{};
    lua_pushboolean(L, 1);
    return 1;
}

// Grass sway control for problem zones (the addon decides; the renderer only gets a boolean).
int32_t Script_WarcraftXL_SetHellfireGrassSwayDisabled(lua_State* L) {
    if (!lua_isnumber(L, 1)) {
        lua_pushboolean(L, 0);
        return 1;
    }

    WxlGrassSetSwayDisabled(lua_tonumber(L, 1) != 0.0);
    lua_pushboolean(L, 1);
    return 1;
}

int32_t Script_WarcraftXL_GetHellfireGrassSwayDisabled(lua_State* L) {
    lua_pushboolean(L, WxlGrassSwayDisabled() ? 1 : 0);
    return 1;
}

}  // namespace

void WxlRegisterControlBridgeLua() {
    Load();
    FrameScript_RegisterFunction("WarcraftXL_GetOptionDefault", &Script_WarcraftXL_GetOptionDefault);
    FrameScript_RegisterFunction("WarcraftXL_IsAvailable", &Script_WarcraftXL_IsAvailable);
    FrameScript_RegisterFunction("WarcraftXL_GetVersion", &Script_WarcraftXL_GetVersion);
    FrameScript_RegisterFunction("WarcraftXL_GetOption", &Script_WarcraftXL_GetOption);
    FrameScript_RegisterFunction("WarcraftXL_SetOption", &Script_WarcraftXL_SetOption);
    FrameScript_RegisterFunction("WarcraftXL_SaveOptions", &Script_WarcraftXL_SaveOptions);
    FrameScript_RegisterFunction("WarcraftXL_ResetOptions", &Script_WarcraftXL_ResetOptions);
    FrameScript_RegisterFunction("WarcraftXL_SetHellfireGrassSwayDisabled", &Script_WarcraftXL_SetHellfireGrassSwayDisabled);
    FrameScript_RegisterFunction("WarcraftXL_GetHellfireGrassSwayDisabled", &Script_WarcraftXL_GetHellfireGrassSwayDisabled);
}


// The settings snapshot the unit-outline renderer reads, in the supplied 200-byte wxl::gpu::control::Settings
// layout: a 16-byte envelope (size, API version, two retired profile fields) then the option fields above.
static_assert(sizeof(Settings) + 16 == 200, "control settings no longer match the supplied ABI size");
// Equal size is not enough: a field out of place hands the renderer another field's bytes.
#define WXL_SAME_PLACE(field) \
    static_assert(offsetof(Settings, field) + 16 == offsetof(wxl::gpu::control::Settings, field), #field " moved")
WXL_SAME_PLACE(outlineEnabled);
WXL_SAME_PLACE(facingMode);
WXL_SAME_PLACE(showTarget);
WXL_SAME_PLACE(showMouseover);
WXL_SAME_PLACE(normalEnabled);
WXL_SAME_PLACE(normalShape);
WXL_SAME_PLACE(normalCount);
WXL_SAME_PLACE(normalTipDistance);
WXL_SAME_PLACE(normalSpacing);
WXL_SAME_PLACE(normalScale);
WXL_SAME_PLACE(normalWidth);
WXL_SAME_PLACE(normalLength);
WXL_SAME_PLACE(normalOpacity);
WXL_SAME_PLACE(normalMaxModelFactor);
WXL_SAME_PLACE(normalDistanceModelWeight);
WXL_SAME_PLACE(normalSizeModelWeight);
WXL_SAME_PLACE(bossEnabled);
WXL_SAME_PLACE(bossShape);
WXL_SAME_PLACE(bossCount);
WXL_SAME_PLACE(bossTipDistance);
WXL_SAME_PLACE(bossSpacing);
WXL_SAME_PLACE(bossScale);
WXL_SAME_PLACE(bossWidth);
WXL_SAME_PLACE(bossLength);
WXL_SAME_PLACE(bossOpacity);
WXL_SAME_PLACE(bossMaxModelFactor);
WXL_SAME_PLACE(bossDistanceModelWeight);
WXL_SAME_PLACE(bossSizeModelWeight);
WXL_SAME_PLACE(tailEnabled);
WXL_SAME_PLACE(tailDistanceMultiplier);
WXL_SAME_PLACE(tailScaleMultiplier);
WXL_SAME_PLACE(tailWidth);
WXL_SAME_PLACE(tailLength);
WXL_SAME_PLACE(tailOpacity);
WXL_SAME_PLACE(eliteEnabled);
WXL_SAME_PLACE(eliteShape);
WXL_SAME_PLACE(eliteCount);
WXL_SAME_PLACE(eliteTipDistance);
WXL_SAME_PLACE(eliteSpacing);
WXL_SAME_PLACE(eliteScale);
WXL_SAME_PLACE(eliteWidth);
WXL_SAME_PLACE(eliteLength);
WXL_SAME_PLACE(eliteOpacity);
WXL_SAME_PLACE(eliteMaxModelFactor);
WXL_SAME_PLACE(eliteDistanceModelWeight);
WXL_SAME_PLACE(eliteSizeModelWeight);
#undef WXL_SAME_PLACE
bool WxlGetControlSettings(void* out, size_t size) {
    if (!out || size != sizeof(Settings) + 16) {
        return false;
    }
    const uint32_t envelope[4] = {static_cast<uint32_t>(size), static_cast<uint32_t>(kApiVersion), 0, 0};
    unsigned char* bytes = static_cast<unsigned char*>(out);
    std::memcpy(bytes, envelope, sizeof(envelope));
    std::memcpy(bytes + sizeof(envelope), &g_settings, sizeof(Settings));
    return true;
}

#endif  // WOWDECOMP_LINUX
