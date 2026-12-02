#pragma once
// Markers, quest drawing, surface lights and grass motion used to be switched on and off by profile keys the
// launcher wrote. They now always load and the in-game settings decide. These rules carry a player's earlier
// launcher choice into the in-game settings once, so nothing turns on or off by itself. Pure, so it is covered
// by tests/wxl_feature_switches_test.cpp.
#include "Engine/Source/ModernAssets/WxlGrass/EnvironmentOptions.hpp"

#include <string>
#include <string_view>

namespace wxl::switches {

// WTF/WXL/Switches.ini holds one "<area>=1" line for each area already carried over.
inline bool Carried(std::string_view text, std::string_view area) {
    while (!text.empty()) {
        const size_t end = text.find('\n');
        std::string_view line = wxl::grass::environment::detail::Trim(text.substr(0, end));
        text = end == std::string_view::npos ? std::string_view{} : text.substr(end + 1);
        if (line.size() == area.size() + 2 && line.substr(0, area.size()) == area && line.substr(area.size()) == "=1")
            return true;
    }
    return false;
}

inline std::string Mark(std::string text, std::string_view area) {
    if (Carried(text, area)) return text;
    if (!text.empty() && text.back() != '\n') text += '\n';
    text += area;
    text += "=1\n";
    return text;
}

// Turns off in the in-game settings whatever the launcher had turned off. Returns true if anything changed.
inline bool CarryEnvironment(wxl::grass::environment::Values& values, bool surfaceLights, bool grassMotion) {
    namespace env = wxl::grass::environment;
    bool changed = false;
    const auto off = [&](size_t index) {
        if (values.v[index] != 0.0) { values.v[index] = 0.0; changed = true; }
    };
    if (!surfaceLights) off(env::kLightsEnabled);
    if (!grassMotion) { off(env::kGrassWindStrength); off(env::kGrassInteraction); }
    return changed;
}

}  // namespace wxl::switches
