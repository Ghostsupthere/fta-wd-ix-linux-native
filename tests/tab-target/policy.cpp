// Standalone check of the Tab targeting rules. Build and run:
//   g++ -std=c++17 -I. -o /tmp/tab-target-policy tests/tab-target/policy.cpp && /tmp/tab-target-policy
#include <cassert>
#include <cstdio>
#include <initializer_list>
#include "WoW/Source/UIUtil/TabTarget.h"

using namespace TabTarget;

static float Degrees(float value) { return value * TwoPi / 360.0f; }

int main() {
    // The game's own rules: 30 degrees to each side.
    for (float angle : {0.0f, 29.0f, 331.0f, 359.0f}) assert(IsAhead(Degrees(angle), false));
    for (float angle : {31.0f, 59.0f, 90.0f, 180.0f, 329.0f}) assert(!IsAhead(Degrees(angle), false));

    // By distance: 60 degrees to each side.
    for (float angle : {0.0f, 31.0f, 59.0f, 301.0f, 359.0f}) assert(IsAhead(Degrees(angle), true));
    for (float angle : {61.0f, 90.0f, 180.0f, 270.0f, 299.0f}) assert(!IsAhead(Degrees(angle), true));

    assert(MaxRangeSq(true) == 1681.0f);
    assert(MaxRangeSq(false) == 100.0f);

    assert(SortGroup(true, false) == 1 && SortGroup(false, false) == 0);
    assert(SortGroup(true, true) == 0 && SortGroup(false, true) == 0);

    assert(FirstIndex(3, false, true) == 0);
    assert(FirstIndex(3, true, true) == 1);
    assert(FirstIndex(1, true, true) == 0);
    assert(FirstIndex(0, false, true) == 0);
    assert(FirstIndex(3, true, false) == 0);

    std::puts("tab-target policy: ok");
    return 0;
}
