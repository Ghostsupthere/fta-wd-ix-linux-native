// g++ -std=c++17 -fsanitize=address,undefined -I. tests/wxl_control_options_test.cpp -o /tmp/control && /tmp/control
#include "WoW/Source/Ui/Linux/WxlControlOptions.hpp"
#include "WoW/Source/WorldClient/Linux/WxlUnitOutline/gpu/Control.hpp"
#include <cassert>
#include <cstdio>
#include <cstring>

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
    // Nothing is drawn until chosen.
    assert(defaults.outlineEnabled == 0 && defaults.facingMode == 0);

    // Carrying over the launcher's old box: off keeps everything off even if the file says on; on keeps the
    // former on defaults where there is no file, and the file wins where there is one.
    const Settings boxOff = CarryOver("outline.enabled=1\nfacing.mode=2\nelite.opacity=0.8\n", false);
    assert(boxOff.outlineEnabled == 0 && boxOff.facingMode == 0 && boxOff.eliteOpacity == 0.8f);
    const Settings fresh = CarryOver("", true);
    assert(fresh.outlineEnabled == 1 && fresh.facingMode == 1);
    const Settings chosen = CarryOver("outline.enabled=0\nfacing.mode=2\n", true);
    assert(chosen.outlineEnabled == 0 && chosen.facingMode == 2);
    // The renderer gets these bytes after a 16-byte envelope: elite, boss and tail values must arrive as such.
    Settings sent;
    assert(Parse("elite.shape=3\nelite.opacity=0.7\nboss.shape=2\nboss.count=3\ntail.enabled=1\ntail.opacity=0.9\n", sent) == 6);
    wxl::gpu::control::Settings drawn;
    std::memcpy(reinterpret_cast<unsigned char*>(&drawn) + 16, &sent, sizeof(sent));
    assert(drawn.eliteShape == 3 && drawn.eliteOpacity == 0.7f && drawn.eliteEnabled == 1);
    assert(drawn.bossShape == 2 && drawn.bossCount == 3 && drawn.tailEnabled == 1 && drawn.tailOpacity == 0.9f);
    std::puts("control options: round trip, damaged input and ranges passed");
}
