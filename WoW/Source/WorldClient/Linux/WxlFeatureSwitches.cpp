#include "WoW/Source/WorldClient/Linux/WxlFeatureSwitches.h"

#if defined(WOWDECOMP_LINUX)

#include "Engine/Source/FrameScript/FrameScript.h"
#include "Engine/Source/ModernAssets/WxlFeatureSwitches.hpp"
#include "Engine/Source/lua-5.1/src/lauxlib.h"
#include "Engine/Source/lua-5.1/src/lua.h"
#include "WoW/Source/WorldClient/Linux/WxlVisualEnvironment.h"

#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <string>

namespace {

std::filesystem::path StatePath() {
    std::error_code error;
    const auto executable = std::filesystem::canonical("/proc/self/exe", error);
    return (error ? std::filesystem::current_path() : executable.parent_path()) / "WTF/WXL/Switches.ini";
}

std::string ReadState() {
    std::ifstream in(StatePath(), std::ios::binary);
    std::stringstream buffer;
    if (in) buffer << in.rdbuf();
    return buffer.str();
}

int32_t Script_IsSafeGraphics(lua_State* L) {
    lua_pushboolean(L, WxlSafeGraphics() ? 1 : 0);
    return 1;
}

int32_t Script_IsVisualEnvironmentOn(lua_State* L) {
    lua_pushboolean(L, WxlProfileEnabled("WXL_VISUAL_ENVIRONMENT", true) ? 1 : 0);
    return 1;
}

// WarcraftXL_GetOldLauncherChoice("markers" | "quests"): what the removed launcher box was set to.
int32_t Script_OldLauncherChoice(lua_State* L) {
    const char* name = lua_isstring(L, 1) ? lua_tolstring(L, 1, nullptr) : "";
    if (!std::strcmp(name, "markers")) lua_pushboolean(L, WxlProfileEnabled("WXL_UNIT_OVERLAYS", false) ? 1 : 0);
    else if (!std::strcmp(name, "quests")) lua_pushboolean(L, WxlProfileEnabled("WXL_QUEST_RENDERING", false) ? 1 : 0);
    else lua_pushnil(L);
    return 1;
}

}  // namespace

bool WxlSafeGraphics() { return WxlProfileEnabled("WXL_SAFE_GRAPHICS", false); }

bool WxlFeatureAllowed(const char* oldKey) {
    if (WxlSafeGraphics()) return false;
    const char* forced = std::getenv(oldKey);
    return !(forced && (*forced == '0' || *forced == 'n' || *forced == 'N' || *forced == 'f' || *forced == 'F'));
}

bool WxlCarryOverPending(const char* area) { return !wxl::switches::Carried(ReadState(), area); }

void WxlCarryOverDone(const char* area) {
    const std::string text = wxl::switches::Mark(ReadState(), area);
    const auto path = StatePath();
    std::error_code error;
    std::filesystem::create_directories(path.parent_path(), error);
    const std::filesystem::path temporary = path.string() + ".tmp";
    {
        std::ofstream out(temporary, std::ios::binary | std::ios::trunc);
        out.write(text.data(), static_cast<std::streamsize>(text.size()));
        out.flush();
        if (!out) { std::filesystem::remove(temporary, error); return; }
    }
    std::filesystem::rename(temporary, path, error);
}

void WxlApplyProfileEnvironment() {
    // These are read with getenv deep in the engine, which never saw the profile file.
    for (const char* key : {"WXL_PARTICLE_THREADS", "WXL_PARTICLE_BUILD_THREADS", "WXL_MODERN_ASSETS"})
        if (!WxlProfileEnabled(key, true)) setenv(key, "0", 1);
}

void WxlRegisterFeatureSwitchLua() {
    FrameScript_RegisterFunction("WarcraftXL_IsSafeGraphics", &Script_IsSafeGraphics);
    FrameScript_RegisterFunction("WarcraftXL_IsVisualEnvironmentOn", &Script_IsVisualEnvironmentOn);
    FrameScript_RegisterFunction("WarcraftXL_GetOldLauncherChoice", &Script_OldLauncherChoice);
}

#endif  // WOWDECOMP_LINUX
