// g++ -std=c++20 -I. tests/wxl_ribbon_material_test.cpp -o /tmp/ribbon && /tmp/ribbon
#include "Engine/Source/Services/RibbonMaterial.h"
#include <cassert>
#include <cstdio>

int main() {
    using namespace ribbon_material;
    assert(Resolve("Spells\\Fixture.m2", 3, 1) == Mode::SharedPrimary);
    assert(Resolve("Spells\\Fixture.m2", 3, 3) == Mode::Authored && Resolve("Spells\\Fixture.m2", 2, 1) == Mode::Authored);
    assert(Resolve("Spells\\Fixture.m2", 1, 1) == Mode::Authored);
    // The two named effects are one pass whatever their materials, in either slash style, case and extension.
    assert(Resolve("Spells\\FromTheAshes\\ExportedCosmetics\\RejuvenationImpact.m2", 3, 3) == Mode::FixedPrimary);
    assert(Resolve("spells/fromtheashes/magecosmetics/surgealtprecastorb.mdx", 3, 1) == Mode::FixedPrimary);
    assert(Resolve("spells/fromtheashes/magecosmetics/surgealtprecastorb.m2", 2, 2) == Mode::Authored);
    assert(Resolve("spells/fromtheashes/magecosmetics/surgealtprecastorb2.m2", 3, 3) == Mode::Authored);
    assert(Resolve("spells/fromtheashes/magecosmetics/surgealtprecastorb.blp", 3, 3) == Mode::Authored);
    assert(Passes(Mode::SharedPrimary, 3, true) == 1 && Passes(Mode::FixedPrimary, 3, true) == 1);
    assert(Passes(Mode::SharedPrimary, 3, false) == 3 && Passes(Mode::Authored, 3, true) == 3);
    assert(Passes(Mode::SharedPrimary, 0, true) == 0);
    assert(Slot(0, 3) == 0 && Slot(2, 3) == 2 && Slot(1, 1) == 0 && Slot(2, 2) == 0 && Slot(0, 0) == 0);
    std::puts("ribbon materials: layouts, the two named effects, pass count and material slots passed");
}
