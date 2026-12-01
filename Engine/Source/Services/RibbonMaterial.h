#ifndef ENGINE_SOURCE_SERVICES_RIBBONMATERIAL_H
#define ENGINE_SOURCE_SERVICES_RIBBONMATERIAL_H

#include <cstddef>
#include <cstdint>
#include <string_view>

// How a model ribbon's texture layers pair with its materials and passes.
namespace ribbon_material {
    // Authored:      one pass per texture, each with its own material and the texture's own wrapping.
    // SharedPrimary: three textures on one material (the converted layout of a newer ribbon), drawn
    //                once with the first texture and a clamped sampler.
    // FixedPrimary:  two named effects whose three layers have their own materials but are still
    //                drawn once with the first texture.
    enum class Mode : uint8_t { Authored, SharedPrimary, FixedPrimary };

    constexpr char PathChar(char c) {
        if (c == '\\') return '/';
        return c >= 'A' && c <= 'Z' ? static_cast<char>(c - 'A' + 'a') : c;
    }

    // Whether path is the model `stem` (lowercase, forward slashes, no extension) as .m2 or .mdx.
    constexpr bool SameModel(std::string_view path, std::string_view stem) {
        const auto dot = path.find_last_of('.');
        if (dot != stem.size()) return false;
        const auto ext = path.substr(dot + 1);
        if (!(ext.size() == 2 && PathChar(ext[0]) == 'm' && ext[1] == '2') &&
            !(ext.size() == 3 && PathChar(ext[0]) == 'm' && PathChar(ext[1]) == 'd' && PathChar(ext[2]) == 'x'))
            return false;
        for (std::size_t i = 0; i < dot; ++i)
            if (PathChar(path[i]) != stem[i]) return false;
        return true;
    }

    constexpr Mode Resolve(std::string_view model, uint32_t textures, uint32_t materials) {
        if (textures == 3 && (SameModel(model, "spells/fromtheashes/exportedcosmetics/rejuvenationimpact") ||
                              SameModel(model, "spells/fromtheashes/magecosmetics/surgealtprecastorb")))
            return Mode::FixedPrimary;
        return textures == 3 && materials == 1 ? Mode::SharedPrimary : Mode::Authored;
    }

    constexpr uint32_t Passes(Mode mode, uint32_t layers, bool shaders) {
        return shaders && layers && mode != Mode::Authored ? 1u : layers;
    }

    // A ribbon may list fewer materials than textures; layers without their own use the first.
    constexpr uint32_t Slot(uint32_t layer, uint32_t materials) {
        return layer < materials ? layer : 0;
    }
}

#endif
