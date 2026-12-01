// Same idea with the main list in the newer place only: build like wxl_file_data_id_test.cpp.
#include "Engine/Source/ModernAssets/FileDataIdResolver.h"
#include <cassert>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <string>

namespace fs = std::filesystem;
int main(int argc, char** argv) {
    assert(argc == 2);
    fs::current_path(argv[1]);
    fs::create_directories("Data/ClientResources");
    fs::create_directories("Utils/WarcraftXL");
    std::ofstream("Data/ClientResources/FileDataID.csv") << "10;new/ten.blp\n";
    std::ofstream("Utils/WarcraftXL/FileDataID.csv") << "10;old/ten.blp\n30;old/thirty.blp\n";
    std::string path;
    // The newer list is used when both exist.
    assert(ResolveModernAssetFileDataId(10, path) && path == "new\\ten.blp");
    std::puts("file ids: newer main list preferred");
}
