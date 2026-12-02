#include <cstdio>
#include <cstdint>
#include <climits>
#include "WoW/Source/Ui/Linux/WxlCastWindup.h"
static int fails;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL %s\n", #c); ++fails; } } while (0)
int main() {
    CHECK(WxlCastWindupFit(100, 2000, 1) == 0.5f);
    CHECK(WxlCastWindupFit(3000, 100, 1) == 2.0f);
    CHECK(WxlCastWindupFit(100, 0, 1) == 1.0f);
    CHECK(WxlCastWindupFit(0, 100, 1) == 1.0f);
    CHECK(WxlCastWindupFit(100, INT32_MAX, 1) == 1.0f);
    CHECK(WxlCastWindupFit(100, -5, 1) == 1.0f);
    CHECK(WxlCastWindupFit(1000, 2000, 0.5f) == 0.75f);
    CHECK(WxlCastWindupFit(1000, 2000, 0) == 1.0f);
    CHECK(WxlCastWindupFit(1000, 2000, 7) == 0.5f);  // strength clamps to 1
    CHECK(WxlCastWindupFit(1000, 2000, -3) == 1.0f);
    std::printf(fails ? "FAILED\n" : "ok\n");
    return fails;
}
