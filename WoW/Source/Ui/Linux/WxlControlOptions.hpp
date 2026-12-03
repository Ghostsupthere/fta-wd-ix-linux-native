#ifndef WOW_SOURCE_UI_LINUX_WXLCONTROLOPTIONS_HPP
#define WOW_SOURCE_UI_LINUX_WXLCONTROLOPTIONS_HPP

// The outline and facing-marker options behind WarcraftXL_Get/SetOption, and their text form in
// WTF/WXL/Control.ini. Kept apart from the Lua bindings so it can be tested on its own.

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>

namespace wxl::control {

// The order of the fields is the renderer's (WxlUnitOutline/gpu/Control.hpp: normal, boss, tail, elite), because
// the struct is copied to it byte for byte; WxlControlBridge.cpp checks every field. Field layout mirrors wxl::gpu::control::Settings byte-for-byte in spirit
// (same names/defaults/ranges as Control.hpp/Control.cpp), minus the ABI
// envelope fields (abiSize/apiVersion/activeRenderProfile/savedRenderProfile)
// that only mattered for the DLL<->proxy boundary this port doesn't have.
struct Settings {
    // Off until chosen, as when the launcher's "Target outline" box (off by default) switched all of it.
    int32_t outlineEnabled = 0;
    int32_t facingMode = 0;  // 0=off, 1=ground, 2=overlay
    int32_t showTarget = 1;
    int32_t showMouseover = 1;

    int32_t normalEnabled = 1;
    int32_t normalShape = 0;
    int32_t normalCount = 1;
    float normalTipDistance = 3.00f;
    float normalSpacing = 0.50f;
    float normalScale = 1.00f;
    float normalWidth = 1.00f;
    float normalLength = 1.00f;
    float normalOpacity = 0.56f;
    float normalMaxModelFactor = 1.50f;
    float normalDistanceModelWeight = 0.50f;
    float normalSizeModelWeight = 0.75f;

    int32_t bossEnabled = 1;
    int32_t bossShape = 0;
    int32_t bossCount = 2;
    float bossTipDistance = 8.50f;
    float bossSpacing = 1.20f;
    float bossScale = 2.40f;
    float bossWidth = 1.00f;
    float bossLength = 1.00f;
    float bossOpacity = 0.56f;
    float bossMaxModelFactor = 1.70f;
    float bossDistanceModelWeight = 0.70f;
    float bossSizeModelWeight = 0.75f;

    int32_t tailEnabled = 0;
    float tailDistanceMultiplier = 1.50f;
    float tailScaleMultiplier = 1.20f;
    float tailWidth = 1.00f;
    float tailLength = 1.00f;
    float tailOpacity = 0.50f;

    int32_t eliteEnabled = 1;
    int32_t eliteShape = 0;
    int32_t eliteCount = 1;
    float eliteTipDistance = 4.50f;
    float eliteSpacing = 0.75f;
    float eliteScale = 1.35f;
    float eliteWidth = 1.10f;
    float eliteLength = 1.00f;
    float eliteOpacity = 0.56f;
    float eliteMaxModelFactor = 1.60f;
    float eliteDistanceModelWeight = 0.60f;
    float eliteSizeModelWeight = 0.75f;
};

enum class ValueType { Integer, Float };

struct Option {
    const char* name;
    size_t offset;
    ValueType type;
    double minimum;
    double maximum;
};

#define WXL_OPT_INT(name, field, minimum, maximum) \
    Option{name, offsetof(Settings, field), ValueType::Integer, minimum, maximum}
#define WXL_OPT_FLOAT(name, field, minimum, maximum) \
    Option{name, offsetof(Settings, field), ValueType::Float, minimum, maximum}

constexpr std::array<Option, 46> kOptions = {{
    WXL_OPT_INT("outline.enabled", outlineEnabled, 0.0, 1.0),
    WXL_OPT_INT("facing.mode", facingMode, 0.0, 2.0),
    WXL_OPT_INT("facing.showTarget", showTarget, 0.0, 1.0),
    WXL_OPT_INT("facing.showMouseover", showMouseover, 0.0, 1.0),

    WXL_OPT_INT("normal.enabled", normalEnabled, 0.0, 1.0),
    WXL_OPT_INT("normal.shape", normalShape, 0.0, 3.0),
    WXL_OPT_INT("normal.count", normalCount, 1.0, 3.0),
    WXL_OPT_FLOAT("normal.distance", normalTipDistance, 0.25, 20.0),
    WXL_OPT_FLOAT("normal.spacing", normalSpacing, 0.10, 5.0),
    WXL_OPT_FLOAT("normal.scale", normalScale, 0.25, 6.0),
    WXL_OPT_FLOAT("normal.width", normalWidth, 0.35, 3.0),
    WXL_OPT_FLOAT("normal.length", normalLength, 0.35, 3.0),
    WXL_OPT_FLOAT("normal.opacity", normalOpacity, 0.05, 1.0),
    WXL_OPT_FLOAT("normal.maxModelFactor", normalMaxModelFactor, 1.0, 4.0),
    WXL_OPT_FLOAT("normal.distanceModelWeight", normalDistanceModelWeight, 0.0, 2.0),
    WXL_OPT_FLOAT("normal.sizeModelWeight", normalSizeModelWeight, 0.0, 2.0),

    WXL_OPT_INT("elite.enabled", eliteEnabled, 0.0, 1.0),
    WXL_OPT_INT("elite.shape", eliteShape, 0.0, 3.0),
    WXL_OPT_INT("elite.count", eliteCount, 1.0, 3.0),
    WXL_OPT_FLOAT("elite.distance", eliteTipDistance, 0.25, 30.0),
    WXL_OPT_FLOAT("elite.spacing", eliteSpacing, 0.10, 5.0),
    WXL_OPT_FLOAT("elite.scale", eliteScale, 0.25, 7.0),
    WXL_OPT_FLOAT("elite.width", eliteWidth, 0.35, 3.0),
    WXL_OPT_FLOAT("elite.length", eliteLength, 0.35, 3.0),
    WXL_OPT_FLOAT("elite.opacity", eliteOpacity, 0.05, 1.0),
    WXL_OPT_FLOAT("elite.maxModelFactor", eliteMaxModelFactor, 1.0, 5.0),
    WXL_OPT_FLOAT("elite.distanceModelWeight", eliteDistanceModelWeight, 0.0, 2.0),
    WXL_OPT_FLOAT("elite.sizeModelWeight", eliteSizeModelWeight, 0.0, 2.0),

    WXL_OPT_INT("boss.enabled", bossEnabled, 0.0, 1.0),
    WXL_OPT_INT("boss.shape", bossShape, 0.0, 3.0),
    WXL_OPT_INT("boss.count", bossCount, 1.0, 3.0),
    WXL_OPT_FLOAT("boss.distance", bossTipDistance, 0.50, 40.0),
    WXL_OPT_FLOAT("boss.spacing", bossSpacing, 0.10, 5.0),
    WXL_OPT_FLOAT("boss.scale", bossScale, 0.25, 8.0),
    WXL_OPT_FLOAT("boss.width", bossWidth, 0.35, 3.0),
    WXL_OPT_FLOAT("boss.length", bossLength, 0.35, 3.0),
    WXL_OPT_FLOAT("boss.opacity", bossOpacity, 0.05, 1.0),
    WXL_OPT_FLOAT("boss.maxModelFactor", bossMaxModelFactor, 1.0, 6.0),
    WXL_OPT_FLOAT("boss.distanceModelWeight", bossDistanceModelWeight, 0.0, 2.0),
    WXL_OPT_FLOAT("boss.sizeModelWeight", bossSizeModelWeight, 0.0, 2.0),

    WXL_OPT_INT("tail.enabled", tailEnabled, 0.0, 1.0),
    WXL_OPT_FLOAT("tail.distanceMultiplier", tailDistanceMultiplier, 1.0, 4.0),
    WXL_OPT_FLOAT("tail.scaleMultiplier", tailScaleMultiplier, 0.25, 4.0),
    WXL_OPT_FLOAT("tail.width", tailWidth, 0.35, 3.0),
    WXL_OPT_FLOAT("tail.length", tailLength, 0.35, 3.0),
    WXL_OPT_FLOAT("tail.opacity", tailOpacity, 0.05, 1.0),
}};

#undef WXL_OPT_FLOAT
#undef WXL_OPT_INT

inline const Option* FindOption(const char* name) {
    if (!name || !*name) {
        return nullptr;
    }

    for (const Option& option : kOptions) {
        if (std::strcmp(option.name, name) == 0) {
            return &option;
        }
    }

    return nullptr;
}

inline double ReadOptionValue(const Settings& settings, const Option& option) {
    const auto* bytes = reinterpret_cast<const unsigned char*>(&settings);

    if (option.type == ValueType::Float) {
        return static_cast<double>(*reinterpret_cast<const float*>(bytes + option.offset));
    }

    return static_cast<double>(*reinterpret_cast<const int32_t*>(bytes + option.offset));
}

inline void WriteOptionValue(Settings& settings, const Option& option, double value) {
    auto* bytes = reinterpret_cast<unsigned char*>(&settings);

    if (option.type == ValueType::Float) {
        *reinterpret_cast<float*>(bytes + option.offset) =
            static_cast<float>(std::clamp(value, option.minimum, option.maximum));
        return;
    }

    long rounded = std::lround(value);
    *reinterpret_cast<int32_t*>(bytes + option.offset) =
        static_cast<int32_t>(std::clamp<double>(static_cast<double>(rounded), option.minimum, option.maximum));
}

// One "name=value" line per option under [Control].
inline std::string Format(const Settings& settings) {
    std::string text = "[Control]\n";
    for (const Option& option : kOptions) {
        char line[96];
        std::snprintf(line, sizeof(line), "%s=%.9g\n", option.name, ReadOptionValue(settings, option));
        text += line;
    }
    return text;
}

// Applies the lines it understands and returns how many; unknown names and malformed or non-finite values
// are skipped, and values are held to each option's range.
inline size_t Parse(const std::string& text, Settings& settings) {
    size_t applied = 0, at = 0;
    while (at < text.size()) {
        size_t end = text.find('\n', at);
        if (end == std::string::npos) end = text.size();
        std::string line = text.substr(at, end - at);
        at = end + 1;
        if (!line.empty() && line.back() == '\r') line.pop_back();
        const size_t split = line.find('=');
        if (split == std::string::npos) continue;
        const Option* option = FindOption(line.substr(0, split).c_str());
        if (!option) continue;
        const char* number = line.c_str() + split + 1;
        char* stop = nullptr;
        const double value = std::strtod(number, &stop);
        if (stop == number || *stop != '\0' || !std::isfinite(value)) continue;
        WriteOptionValue(settings, *option, value);
        ++applied;
    }
    return applied;
}

// The settings to start from when the launcher's old "Target outline" choice is carried over: with the box
// off nothing was drawn, whatever the file says; with it on, the file wins over the former on defaults.
inline Settings CarryOver(const std::string& text, bool launcherWasOn) {
    Settings settings;
    if (launcherWasOn) { settings.outlineEnabled = 1; settings.facingMode = 1; }
    Parse(text, settings);
    if (!launcherWasOn) { settings.outlineEnabled = 0; settings.facingMode = 0; }
    return settings;
}

}  // namespace wxl::control

#endif
