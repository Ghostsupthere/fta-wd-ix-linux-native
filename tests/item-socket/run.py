#!/usr/bin/env python3
"""Build and run the socket window test: ItemSocketInfo.cpp with every game header it includes replaced."""
import pathlib, re, subprocess, tempfile

here = pathlib.Path(__file__).resolve().parent
ui = here.parents[1] / "WoW/Source/Ui"
source = (ui / "ItemSocketInfo.cpp").read_text()
header = (ui / "ItemSocketInfo.h").read_text()
with tempfile.TemporaryDirectory() as folder:
    out = pathlib.Path(folder)
    (out / "stand_ins.h").write_text((here / "stand_ins.h").read_text())
    for name in re.findall(r'#include "([^"]+)"', source + header):
        stub = out / name
        stub.parent.mkdir(parents=True, exist_ok=True)
        stub.write_text('#include "stand_ins.h"\n')
    # The real class declaration, with its own includes swapped for the stand-ins.
    header = re.sub(r'#include "[^"]+"\n', "", header)
    (out / "ItemSocketInfo.h").write_text('#include "stand_ins.h"\n' + header)
    (out / "ItemSocketInfo.cpp").write_text(source)
    program = out / "test"
    subprocess.check_call(["g++", "-std=c++20", "-g", "-fsanitize=address,undefined", "-I", folder,
                           str(here / "socket_window_test.cpp"), "-o", str(program)])
    subprocess.check_call([str(program)])
