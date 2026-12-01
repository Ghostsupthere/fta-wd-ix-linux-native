// Runs from a client-like folder: g++ -std=c++20 -I. tests/wxl_file_data_id_test.cpp
//   Engine/Source/ModernAssets/FileDataIdResolver.cpp -o /tmp/ids && /tmp/ids <empty folder>
#include "Engine/Source/ModernAssets/FileDataIdResolver.h"
#include <cassert>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <string>

namespace fs = std::filesystem;
static void Write(const fs::path& path, const char* text) {
    fs::create_directories(path.parent_path());
    std::ofstream(path) << text;
}

int main(int argc, char** argv) {
    assert(argc == 2);
    fs::current_path(argv[1]);
    fs::create_directories("Data");
    // Only the older place has the main list, and the newer place has an extra list that names newer files.
    Write("Utils/WarcraftXL/FileDataID.csv", "10;old/ten.blp\n20;old/twenty.blp\n");
    Write("Data/ClientResources/FileDataID.extra.csv", "99;new/ninety_nine.blp\n");
    std::string path;
    assert(ResolveModernAssetFileDataId(20, path) && path == "old\\twenty.blp");
    assert(ResolveModernAssetFileDataId(99, path) && path == "new\\ninety_nine.blp");
    std::puts("file ids: older main list and newer extra list both found");
}
