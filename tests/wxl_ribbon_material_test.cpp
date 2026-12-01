// g++ -std=c++20 -I. tests/wxl_ribbon_material_test.cpp -o /tmp/ribbon && /tmp/ribbon
#include "Engine/Source/Services/RibbonMaterial.h"
#include <cassert>
#include <cstdio>

int main() {
    using namespace ribbon_material;
    assert(SharedPrimary(3, 1) && !SharedPrimary(3, 3) && !SharedPrimary(2, 1) && !SharedPrimary(1, 1));
    assert(Passes(true, 3, true) == 1 && Passes(true, 3, false) == 3 && Passes(false, 3, true) == 3);
    assert(Passes(true, 0, true) == 0);
    assert(Slot(0, 3) == 0 && Slot(2, 3) == 2 && Slot(1, 1) == 0 && Slot(2, 2) == 0 && Slot(0, 0) == 0);
    std::puts("ribbon materials: shared layout, pass count and material slots passed");
}
