# World image passes

* `SMAA.hlsl`, `AreaTex.h`, `SearchTex.h`: SMAA reference implementation, `SMAA-LICENSE.txt`.
* The sharpening function in `image.hlsl`: AMD FidelityFX CAS, `CAS-LICENSE.txt`.
* Bloom and colour grading in `image.hlsl` follow the 2026-11-30 Windows source.
* `image_shaders.h` is generated: `tools/build-world-image-shaders.py` (compiler as in `../WxlVisuals/SOURCE.md`);
  `--verify` checks it against the sources without Wine.
