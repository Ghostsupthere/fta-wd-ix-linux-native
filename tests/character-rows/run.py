#!/usr/bin/env python3
"""Compress synthetic atlases with the engine's own block compressor, serially and through CharacterRows.

Checks byte equality and prints timings. Run from the repository root.
"""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / 'WoW/Common/ComponentCore/CharacterComponent.cpp').read_text()
start = source.index('static void CompressBlockSSE(')
end = source.index('\n}\n', start) + 3
program = '''#include "WoW/Common/ComponentCore/CharacterRows.hpp"
#include <chrono>
#include <cstdio>
#include <cstring>
#include <vector>
#include <emmintrin.h>
''' + source[start:end] + r'''
static void Rows(const uint8_t* in, uint32_t* out, int size, unsigned first, unsigned last) {
    const unsigned stride = 4 * size, blocks = size / 4;
    for (unsigned by = first; by < last; ++by)
        for (unsigned bx = 0; bx < blocks; ++bx)
            CompressBlockSSE(in + size_t(by) * 4 * stride + 16 * bx, stride, out + (size_t(by) * blocks + bx) * 2);
}
int main() {
    // Pools are never destroyed, as in the client: the helpers sleep on them until exit.
    auto &pool = *new wxl::compositor::RowPool(3), &none = *new wxl::compositor::RowPool(0);
    int fails = 0;
    for (int size : {256, 512, 1024}) {
        std::vector<uint8_t> raw(size_t(size) * size * 4 + 16);
        uint8_t* in = raw.data() + (16 - reinterpret_cast<uintptr_t>(raw.data()) % 16) % 16;
        uint32_t seed = 12345;
        for (size_t i = 0; i < size_t(size) * size * 4; ++i) {
            seed = seed * 1103515245 + 12345;
            in[i] = uint8_t((i / 977) + (seed >> 28));
        }
        const unsigned blocks = size / 4;
        std::vector<uint32_t> serial(size_t(blocks) * blocks * 2), parallel(serial.size());
        struct Job { const uint8_t* in; uint32_t* out; int size; } job{in, parallel.data(), size};
        const auto run = [](void* c, uint32_t b, uint32_t e) { auto* j = static_cast<Job*>(c); Rows(j->in, j->out, j->size, b, e); };
        double a = 0, b = 0;
        for (int round = 0; round < 40; ++round) {
            auto t0 = std::chrono::steady_clock::now();
            Rows(in, serial.data(), size, 0, blocks);
            auto t1 = std::chrono::steady_clock::now();
            std::fill(parallel.begin(), parallel.end(), 0u);
            auto t2 = std::chrono::steady_clock::now();
            pool.Run(blocks, 8, run, &job);
            auto t3 = std::chrono::steady_clock::now();
            a += std::chrono::duration<double, std::milli>(t1 - t0).count();
            b += std::chrono::duration<double, std::milli>(t3 - t2).count();
            fails += std::memcmp(serial.data(), parallel.data(), serial.size() * 4) != 0;
        }
        std::fill(parallel.begin(), parallel.end(), 0u);
        none.Run(blocks, 8, run, &job);
        fails += std::memcmp(serial.data(), parallel.data(), serial.size() * 4) != 0;
        std::printf("%4d: serial %.2f ms, 4 threads %.2f ms\n", size, a / 40, b / 40);
    }
    // Two callers at once: one gets the helpers, the other runs by itself; both complete every row.
    std::atomic<uint64_t> total{0};
    const auto count = [](void* c, uint32_t b, uint32_t e) { static_cast<std::atomic<uint64_t>*>(c)->fetch_add(e - b); };
    std::thread other([&] { for (int i = 0; i < 2000; ++i) pool.Run(100, 8, count, &total); });
    for (int i = 0; i < 2000; ++i) pool.Run(100, 8, count, &total);
    other.join();
    fails += total != 400000;
    std::puts(fails ? "FAILED" : "ok");
    return fails != 0;
}
'''
with tempfile.TemporaryDirectory() as temp:
    cpp = Path(temp) / 'rows.cpp'
    cpp.write_text(program)
    for extra in (['-O2'], ['-O1', '-fsanitize=thread']):
        binary = Path(temp) / 'rows'
        subprocess.run(['g++', '-std=c++20', *extra, '-pthread', f'-I{ROOT}', str(cpp), '-o', str(binary)], check=True)
        print(' '.join(extra), flush=True)
        subprocess.run([str(binary)], check=True)
