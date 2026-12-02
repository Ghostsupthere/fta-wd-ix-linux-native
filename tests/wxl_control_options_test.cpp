// g++ -std=c++17 -fsanitize=address,undefined -I. tests/wxl_control_options_test.cpp -o /tmp/control && /tmp/control
#include "WoW/Source/Ui/Linux/WxlControlOptions.hpp"
#include <cassert>
#include <cstdio>

int main() {
    using namespace wxl::control;
    const Settings defaults;
    Settings changed;
    assert(Parse("[Control]\nfacing.mode=2\r\nelite.opacity=0.8\nboss.count=3\ntail.enabled=1\n", changed) == 4);
    assert(changed.facingMode == 2 && changed.eliteOpacity == 0.8f && changed.bossCount == 3 && changed.tailEnabled == 1);

    // A saved file brings back every option exactly.
    Settings read;
    assert(Parse(Format(changed), read) == kOptions.size());
    for (const Option& option : kOptions) assert(ReadOptionValue(read, option) == ReadOptionValue(changed, option));

    // Damaged lines leave the value alone; out-of-range values are held to the range.
    Settings damaged;
    assert(Parse("normal.scale=nan\nnormal.width=2x\nnormal.length=\nunknown=1\nnormal.opacity\n", damaged) == 0);
    assert(damaged.normalScale == defaults.normalScale && damaged.normalWidth == defaults.normalWidth);
    assert(Parse("normal.scale=900\nfacing.mode=-4\n", damaged) == 2);
    assert(damaged.normalScale == 6.0f && damaged.facingMode == 0);
    std::puts("control options: round trip, damaged input and ranges passed");
}
