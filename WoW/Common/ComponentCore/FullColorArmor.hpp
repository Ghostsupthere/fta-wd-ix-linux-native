// Full-color (DXT and uncompressed) armor layers are drawn straight into the 32-bit character atlas
// instead of first being reduced to a 256-color palette. Headers this reader rejects take the old path.
#pragma once
#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <memory>
#include <new>
#if defined(__x86_64__)
#include <emmintrin.h>
#endif
#include "Engine/Source/BLPFile/Types.h"

namespace wxl::armor_color
{
    // The BLP header's pixel format byte for DXT textures.
    constexpr unsigned kDxt1 = 0, kDxt3 = 1, kDxt5 = 7;

    // S3TC block decoding.
    inline uint16_t Read16(uint8_t const* p) { return uint16_t(p[0]) | (uint16_t(p[1]) << 8); }
    inline C4Pixel Color(uint16_t value)
    {
        auto const r = (value >> 11) & 31, g = (value >> 5) & 63, b = value & 31;
        return {uint8_t((b << 3) | (b >> 2)), uint8_t((g << 2) | (g >> 4)),
            uint8_t((r << 3) | (r >> 2)), 255};
    }
    inline void Colors(uint16_t c0, uint16_t c1, bool four, C4Pixel* table)
    {
        table[0] = Color(c0);
        table[1] = Color(c1);
        for (unsigned i = 0; i < 2; ++i)
        {
            auto* out = reinterpret_cast<uint8_t*>(&table[i + 2]);
            auto const* a = reinterpret_cast<uint8_t const*>(&table[0]);
            auto const* b = reinterpret_cast<uint8_t const*>(&table[1]);
            for (unsigned channel = 0; channel < 3; ++channel)
                out[channel] = four ? uint8_t(((2 - i) * a[channel] + (i + 1) * b[channel]) / 3) :
                    uint8_t(i ? 0 : (unsigned(a[channel]) + b[channel]) / 2);
            out[3] = (!four && i) ? 0 : 255;
        }
    }
    inline void Alphas(uint8_t a0, uint8_t a1, uint8_t* table)
    {
        table[0] = a0;
        table[1] = a1;
        unsigned const count = a0 > a1 ? 7 : 5;
        for (unsigned i = 1; i < count; ++i)
            table[i + 1] = uint8_t(((count - i) * a0 + i * a1) / count);
        if (count == 5)
        {
            table[6] = 0;
            table[7] = 255;
        }
    }
    inline void DecodeBlock(uint32_t format, uint8_t const* block, C4Pixel* pixels, bool opaqueBc1 = false)
    {
        auto const* color = block + (format == kDxt1 ? 0 : 8);
        uint16_t const c0 = Read16(color), c1 = Read16(color + 2);
        C4Pixel table[4];
        Colors(c0, c1, opaqueBc1 || format != kDxt1 || c0 > c1, table);
        uint32_t indices{};
        std::memcpy(&indices, color + 4, 4);
        uint8_t alpha[8];
        uint64_t alphaIndices{};
        if (format == kDxt5)
        {
            Alphas(block[0], block[1], alpha);
            for (unsigned i = 0; i < 6; ++i)
                alphaIndices |= uint64_t(block[i + 2]) << (8 * i);
        }
        for (unsigned i = 0; i < 16; ++i)
        {
            pixels[i] = table[(indices >> (2 * i)) & 3];
            if (format == kDxt3)
                pixels[i].m_a = uint8_t(((block[i / 2] >> (4 * (i & 1))) & 15) * 17);
            else if (format == kDxt5)
                pixels[i].m_a = alpha[(alphaIndices >> (3 * i)) & 7];
        }
    }

    struct Image
    {
        unsigned width{}, height{}, encoding{}, format{}, alpha{}, levels{};
        std::array<unsigned, 16> offsets{};
    };

    inline bool ReadImage(void const* header, std::size_t available, std::size_t fileSize, Image& out)
    {
        constexpr unsigned fixedHeader = 0x94;
        if (!header || available < fixedHeader || fileSize < fixedHeader || fileSize > 32u * 1024 * 1024)
            return false;
        auto p = static_cast<std::uint8_t const*>(header);
        auto word = [p](unsigned at) {
            std::uint32_t v;
            std::memcpy(&v, p + at, sizeof(v));
            return v;
        };
        if (word(0) != 0x32504c42 || word(4) != 1 || (p[8] != 2 && p[8] != 3) || p[11] > 1)
            return false;
        Image image{};
        image.width = word(12);
        image.height = word(16);
        image.encoding = p[8];
        image.alpha = p[9];
        image.format = p[10];
        if (!image.width || !image.height || image.width > 2048 || image.height > 2048 ||
            (image.alpha != 0 && image.alpha != 1 && image.alpha != 4 && image.alpha != 8) ||
            (image.encoding == 2 && image.format != 0 && image.format != 1 && image.format != 7))
            return false;
        unsigned width = image.width, height = image.height, end = fixedHeader;
        bool finished = false;
        for (unsigned i = 0; i < image.offsets.size(); ++i)
        {
            unsigned offset = word(0x14 + i * 4), bytes = word(0x54 + i * 4);
            if (!bytes)
            {
                if (offset && offset != fileSize)
                    return false;
                finished = true;
                continue;
            }
            unsigned needed = image.encoding == 3
                                  ? width * height * 4
                                  : ((width + 3) / 4) * ((height + 3) / 4) * (image.format == 0 ? 8 : 16);
            if (finished || offset < end || offset > fileSize || bytes > fileSize - offset ||
                bytes < needed || (image.encoding == 3 && bytes != needed))
                return false;
            image.offsets[image.levels++] = offset;
            end = offset + bytes;
            finished = width == 1 && height == 1;
            width = std::max(1u, width / 2);
            height = std::max(1u, height / 2);
        }
        if (!image.levels)
            return false;
        out = image;
        return true;
    }

    inline bool Supported(void const* header, std::size_t available, std::size_t fileSize)
    {
        Image image;
        return ReadImage(header, available, fileSize, image);
    }

    inline void Decode(Image const& image, std::uint8_t const* file, unsigned level, C4Pixel* out)
    {
        auto const p = file + image.offsets[level];
        unsigned const w = std::max(1u, image.width >> level), h = std::max(1u, image.height >> level);
        if (image.encoding == 3)
        {
            std::memcpy(out, p, std::size_t(w) * h * sizeof(C4Pixel));
            if (!image.alpha)
                for (unsigned i = 0; i < w * h; ++i)
                    out[i].m_a = 255;
            return;
        }
        unsigned const blocks = (w + 3) / 4, bytes = image.format == kDxt1 ? 8 : 16;
        for (unsigned y = 0; y < h; y += 4)
            for (unsigned x = 0; x < w; x += 4)
            {
                C4Pixel pixels[16];
                DecodeBlock(image.format, p + ((y / 4) * blocks + x / 4) * bytes, pixels,
                                     image.format == kDxt1 && !image.alpha);
                for (unsigned j = 0; j < std::min(4u, h - y); ++j)
                    for (unsigned i = 0; i < std::min(4u, w - x); ++i)
                    {
                        C4Pixel color = pixels[4 * j + i];
                        if (!image.alpha)
                            color.m_a = 255;
                        out[(y + j) * w + x + i] = color;
                    }
            }
    }

    // Filter in premultiplied alpha, then return straight BGRA for the over operation.
    inline C4Pixel Filter(C4Pixel a, C4Pixel b, C4Pixel c, C4Pixel d, unsigned fx, unsigned fy)
    {
        unsigned weights[] = {(256 - fx) * (256 - fy) * a.m_a, fx * (256 - fy) * b.m_a,
                              (256 - fx) * fy * c.m_a, fx * fy * d.m_a};
        unsigned alpha = weights[0] + weights[1] + weights[2] + weights[3];
        if (!alpha)
            return {};
        auto channel = [&](std::uint8_t C4Pixel::* field) {
            return std::uint8_t((weights[0] * (a.*field) + weights[1] * (b.*field) + weights[2] * (c.*field) +
                                 weights[3] * (d.*field) + alpha / 2) /
                                alpha);
        };
        return {channel(&C4Pixel::m_b), channel(&C4Pixel::m_g), channel(&C4Pixel::m_r),
                std::uint8_t((alpha + 32768) / 65536)};
    }

    inline void Half(C4Pixel* image, unsigned w, unsigned h)
    {
        unsigned width = std::max(1u, w / 2), height = std::max(1u, h / 2);
        for (unsigned y = 0; y < height; ++y)
            for (unsigned x = 0; x < width; ++x)
            {
                unsigned first = 2 * y * w, last = std::min(2 * y + 1, h - 1) * w;
                unsigned left = 2 * x, right = std::min(left + 1, w - 1);
                image[y * width + x] = Filter(image[first + left], image[first + right], image[last + left],
                                              image[last + right], 128, 128);
            }
    }

    inline void Over(C4Pixel src, C4Pixel& dst)
    {
        if (!src.m_a)
            return;
        if (src.m_a == 255)
        {
            dst = src;
            return;
        }
        auto blend = [a = unsigned(src.m_a)](unsigned over, unsigned under) {
            return std::uint8_t((over * a + under * (255 - a) + 127) / 255);
        };
        dst = {blend(src.m_b, dst.m_b), blend(src.m_g, dst.m_g), blend(src.m_r, dst.m_r), 255};
    }

    inline void OverRow(C4Pixel const* src, C4Pixel* dst, unsigned width)
    {
        unsigned x = 0;
#if defined(__x86_64__)
        const auto zero = _mm_setzero_si128();
        const auto alphaLimit = _mm_set1_epi16(255);
        const auto alphaByte = _mm_set1_epi32(255);
        const auto opaque = _mm_slli_epi32(alphaByte, 24);
        const auto rounding = _mm_set1_epi16(128);
        auto blend = [&](__m128i over, __m128i under) {
            auto alpha = _mm_shufflelo_epi16(over, _MM_SHUFFLE(3, 3, 3, 3));
            alpha = _mm_shufflehi_epi16(alpha, _MM_SHUFFLE(3, 3, 3, 3));
            auto sum = _mm_add_epi16(_mm_mullo_epi16(over, alpha),
                _mm_mullo_epi16(under, _mm_sub_epi16(alphaLimit, alpha)));
            // This computes (sum + 127) / 255 exactly over the byte-weighted range.
            auto biased = _mm_add_epi16(sum, rounding);
            return _mm_srli_epi16(_mm_add_epi16(biased, _mm_srli_epi16(biased, 8)), 8);
        };
        for (; x + 4 <= width; x += 4)
        {
            auto over = _mm_loadu_si128(reinterpret_cast<__m128i const*>(src + x));
            auto* output = reinterpret_cast<__m128i*>(dst + x);
            auto alpha = _mm_srli_epi32(over, 24);
            auto transparent = _mm_cmpeq_epi32(alpha, zero);
            if (_mm_movemask_epi8(transparent) == 0xffff)
                continue;
            if (_mm_movemask_epi8(_mm_cmpeq_epi32(alpha, alphaByte)) == 0xffff)
            {
                _mm_storeu_si128(output, over);
                continue;
            }
            auto under = _mm_loadu_si128(output);
            auto low = blend(_mm_unpacklo_epi8(over, zero), _mm_unpacklo_epi8(under, zero));
            auto high = blend(_mm_unpackhi_epi8(over, zero), _mm_unpackhi_epi8(under, zero));
            auto pixels = _mm_or_si128(_mm_packus_epi16(low, high), opaque);
            _mm_storeu_si128(output, _mm_or_si128(_mm_andnot_si128(transparent, pixels),
                _mm_and_si128(transparent, under)));
        }
#endif
        for (; x < width; ++x)
            Over(src[x], dst[x]);
    }

    inline unsigned Coordinate(unsigned pos, unsigned source, unsigned target)
    {
        // Fixed point, sampling at pixel centers with edge clamping.
        int coord = int((2 * pos + 1) * source * 128 / target) - 128;
        return unsigned(std::clamp(coord, 0, int((source - 1) * 256)));
    }

    inline void PasteLevel(C4Pixel const* src, unsigned w, unsigned h, C4Pixel* dst, unsigned stride,
                           unsigned width, unsigned height)
    {
        if (w == width && h == height)
        {
            for (unsigned y = 0; y < height; ++y)
                OverRow(src + y * w, dst + y * stride, width);
            return;
        }
        for (unsigned y = 0; y < height; ++y)
        {
            unsigned sy = Coordinate(y, h, height), t = (sy / 256) * w, b = std::min(sy / 256 + 1, h - 1) * w;
            for (unsigned x = 0; x < width; ++x)
            {
                unsigned sx = Coordinate(x, w, width), l = sx / 256, r = std::min(l + 1, w - 1);
                Over(Filter(src[t + l], src[t + r], src[b + l], src[b + r], sx % 256, sy % 256),
                     dst[y * stride + x]);
            }
        }
    }

    inline unsigned BestLevel(Image const& image, unsigned width, unsigned height)
    {
        unsigned level = 0;
        unsigned w = image.width, h = image.height;
        while (w > 1 || h > 1)
        {
            w = std::max(1u, w / 2);
            h = std::max(1u, h / 2);
            if (w < width || h < height)
                break;
            ++level;
        }
        return level;
    }

    inline bool Compose(Image const& image, std::uint8_t const* file, C4Pixel* const* mips, unsigned edge,
                        unsigned x, unsigned y, unsigned width, unsigned height)
    {
        if (!file || !mips || !edge || (edge & (edge - 1)) || edge > 2048 || !width || !height || x >= edge ||
            y >= edge || width > edge - x || height > edge - y)
            return false;
        unsigned count = 1;
        for (unsigned v = std::max(width, height); v > 1; v /= 2)
            ++count;
        for (unsigned i = 0; i < count; ++i)
            if (!mips[i])
                return false;
        unsigned current = std::min(BestLevel(image, width, height), image.levels - 1);
        unsigned w = std::max(1u, image.width >> current), h = std::max(1u, image.height >> current);
        std::unique_ptr<C4Pixel[]> pixels(new (std::nothrow) C4Pixel[std::size_t(w) * h]);
        if (!pixels)
            return false;
        Decode(image, file, current, pixels.get());
        for (unsigned i = 0; i < count; ++i)
        {
            unsigned goal = BestLevel(image, width, height);
            while (current < goal)
            {
                ++current;
                if (current < image.levels)
                    Decode(image, file, current, pixels.get());
                else
                    Half(pixels.get(), w, h);
                w = std::max(1u, w / 2);
                h = std::max(1u, h / 2);
            }
            PasteLevel(pixels.get(), w, h, mips[i] + y * edge + x, edge, width, height);
            edge /= 2;
            x /= 2;
            y /= 2;
            width = std::max(1u, width / 2);
            height = std::max(1u, height / 2);
        }
        return true;
    }
} // namespace wxl::armor_color
