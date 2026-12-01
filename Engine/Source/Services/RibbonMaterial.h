#ifndef ENGINE_SOURCE_SERVICES_RIBBONMATERIAL_H
#define ENGINE_SOURCE_SERVICES_RIBBONMATERIAL_H

#include <cstdint>

// How a model ribbon's texture layers pair with its materials and passes.
namespace ribbon_material {
    // One material shared by three textures is the converted layout of a newer three-texture ribbon,
    // which is drawn once with its first texture. Anything else is drawn one pass per texture.
    constexpr bool SharedPrimary(uint32_t textures, uint32_t materials) {
        return textures == 3 && materials == 1;
    }

    constexpr uint32_t Passes(bool sharedPrimary, uint32_t layers, bool shaders) {
        return shaders && layers && sharedPrimary ? 1u : layers;
    }

    // A ribbon may list fewer materials than textures; layers without their own use the first.
    constexpr uint32_t Slot(uint32_t layer, uint32_t materials) {
        return layer < materials ? layer : 0;
    }
}

#endif
