// g++ -std=c++20 -I. tests/wxl_full_color_armor_test.cpp -o /tmp/armor && /tmp/armor
#include "WoW/Common/ComponentCore/FullColorArmor.hpp"
#include <cassert>
#include <cstdio>
#include <cstring>
#include <vector>

// A one-level DXT BLP whose every block is the given block.
static std::vector<uint8_t> Blp(unsigned edge, unsigned format, unsigned alphaBits, const uint8_t* block) {
    const unsigned bytes = format == 0 ? 8 : 16, blocks = (edge / 4) * (edge / 4);
    std::vector<uint8_t> file(0x494 + blocks * bytes, 0);
    auto word = [&](unsigned at, uint32_t value) { std::memcpy(file.data() + at, &value, 4); };
    std::memcpy(file.data(), "BLP2", 4);
    word(4, 1);
    file[8] = 2; file[9] = alphaBits; file[10] = format; file[11] = 0;
    word(12, edge); word(16, edge);
    word(0x14, 0x494); word(0x54, blocks * bytes);
    for (unsigned i = 0; i < blocks; ++i) std::memcpy(file.data() + 0x494 + i * bytes, block, bytes);
    return file;
}

static C4Pixel Draw(const std::vector<uint8_t>& file, C4Pixel under) {
    wxl::armor_color::Image image;
    assert(wxl::armor_color::ReadImage(file.data(), file.size(), file.size(), image));
    std::vector<std::vector<C4Pixel>> levels;
    for (unsigned edge = 16; edge; edge /= 2) levels.emplace_back(edge * edge, under);
    std::vector<C4Pixel*> mips;
    for (auto& level : levels) mips.push_back(level.data());
    assert(wxl::armor_color::Compose(image, file.data(), mips.data(), 16, 8, 8, 8, 8));
    // Outside the rectangle stays, and every level of the rectangle is written.
    assert(levels[0][0].m_r == under.m_r && levels[1][0].m_r == under.m_r);
    for (unsigned level = 1; level < 4; ++level) {
        const unsigned edge = 16 >> level, at = 8 >> level;
        assert(std::memcmp(&levels[level][at * edge + at], &levels[0][8 * 16 + 8], 4) == 0);
    }
    return levels[0][8 * 16 + 8];
}

int main() {
    const C4Pixel under{200, 100, 50, 255}; // b, g, r, a
    // Solid red, opaque.
    const uint8_t red[8] = {0x00, 0xF8, 0x00, 0xF8, 0, 0, 0, 0};
    C4Pixel out = Draw(Blp(8, 0, 0, red), under);
    assert(out.m_r == 255 && out.m_g == 0 && out.m_b == 0 && out.m_a == 255);
    // DXT5 at about half alpha blends with what is below.
    const uint8_t half[16] = {128, 128, 0, 0, 0, 0, 0, 0, 0x00, 0xF8, 0x00, 0xF8, 0, 0, 0, 0};
    out = Draw(Blp(8, 7, 8, half), under);
    assert(out.m_r == (255 * 128 + 50 * 127 + 127) / 255 && out.m_b == (200 * 127 + 127) / 255);
    // Fully clear leaves the skin alone.
    const uint8_t clear[16] = {0, 0, 0, 0, 0, 0, 0, 0, 0x00, 0xF8, 0x00, 0xF8, 0, 0, 0, 0};
    out = Draw(Blp(8, 7, 8, clear), under);
    assert(std::memcmp(&out, &under, 4) == 0);
    // Palettized and truncated files are left to the old path.
    auto bad = Blp(8, 0, 0, red);
    wxl::armor_color::Image image;
    bad[8] = 1;
    assert(!wxl::armor_color::ReadImage(bad.data(), bad.size(), bad.size(), image));
    bad[8] = 2;
    bad.resize(bad.size() - 1);
    assert(!wxl::armor_color::ReadImage(bad.data(), bad.size(), bad.size(), image));
    std::puts("full-color armor: opaque, blended, clear and rejected inputs passed");
}
