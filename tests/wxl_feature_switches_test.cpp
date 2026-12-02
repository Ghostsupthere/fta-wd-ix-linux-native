// g++ -std=c++17 -fsanitize=address,undefined -I. tests/wxl_feature_switches_test.cpp -o /tmp/switches && /tmp/switches
#include "Engine/Source/ModernAssets/WxlFeatureSwitches.hpp"
#include <cassert>
#include <cstdio>

int main() {
    using namespace wxl::switches;
    namespace env = wxl::grass::environment;

    assert(!Carried("", "control"));
    const std::string one = Mark("", "control");
    assert(one == "control=1\n" && Carried(one, "control") && !Carried(one, "environment"));
    const std::string both = Mark(one, "environment");
    assert(Carried(both, "control") && Carried(both, "environment"));
    assert(Mark(both, "control") == both);
    assert(Carried("control=1\r\n", "control") && !Carried("control=0\n", "control") && !Carried("xcontrol=1\n", "control"));
    assert(Mark("control=1", "environment") == "control=1\nenvironment=1\n");

    // Both boxes ticked: nothing changes.
    env::Values values;
    assert(!CarryEnvironment(values, true, true));
    assert(values.v[env::kLightsEnabled] == 1 && values.v[env::kGrassWindStrength] == 1 && values.v[env::kGrassInteraction] == 1);

    // Lamp lighting unticked leaves the grass alone, and the other way round.
    assert(CarryEnvironment(values, false, true));
    assert(values.v[env::kLightsEnabled] == 0 && values.v[env::kGrassWindStrength] == 1);
    env::Values grass;
    assert(CarryEnvironment(grass, true, false));
    assert(grass.v[env::kLightsEnabled] == 1 && grass.v[env::kGrassWindStrength] == 0 && grass.v[env::kGrassInteraction] == 0);
    assert(!CarryEnvironment(grass, true, false));
    std::puts("feature switches: carry-over marks and settings passed");
}
