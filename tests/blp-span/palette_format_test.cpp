// A paletted texture that names a compressed preferred format must be read as 32-bit colour; compressed
// textures keep their format. Build from the repository root:
//   g++ -std=c++20 -I. tests/blp-span/palette_format_test.cpp -o /tmp/palette_format_test && /tmp/palette_format_test
#include "Engine/Source/BLPFile/SourceBounds.h"
#include <cstdio>
#include <vector>

static int Preferred(uint8_t encoding, uint8_t preferred) {
    BLPHeader in{};
    in.m_magic = BLP_MAGIC_BLP2;
    in.m_formatVersion = 1;
    in.m_colorEncoding = encoding;
    in.m_alphaSize = 8;
    in.m_preferredFormat = preferred;
    in.m_width = in.m_height = 4;
    in.m_mipOffsets[0] = sizeof(in);
    in.m_mipSizes[0] = 64;
    std::vector<char> data(sizeof(in) + 64);
    std::memcpy(data.data(), &in, sizeof(in));
    BLPHeader out{};
    return BlpSourceBounds::ReadHeader(data.data(), data.size(), out) ? out.m_preferredFormat : -1;
}

int main() {
    int failures = 0;
    const int cases[][3] = { // encoding, stored, expected
        { COLOR_PAL, 0, 2 }, { COLOR_PAL, 1, 2 }, { COLOR_PAL, 7, 2 }, { COLOR_PAL, 2, 2 }, { COLOR_PAL, 8, 8 },
        { COLOR_PAL, 4, 4 }, { COLOR_DXT, 0, 0 }, { COLOR_DXT, 1, 1 }, { COLOR_DXT, 7, 7 },
    };
    for (const auto& c : cases) {
        const int got = Preferred(c[0], c[1]);
        if (got != c[2]) { std::printf("FAIL encoding %d format %d: got %d, expected %d\n", c[0], c[1], got, c[2]); ++failures; }
    }
    std::printf(failures ? "FAILED\n" : "palette format test passed\n");
    return failures != 0;
}
