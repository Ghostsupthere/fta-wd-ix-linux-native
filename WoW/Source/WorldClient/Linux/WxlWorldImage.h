#ifndef WOW_SOURCE_WORLDCLIENT_LINUX_WXLWORLDIMAGE_H
#define WOW_SOURCE_WORLDCLIENT_LINUX_WXLWORLDIMAGE_H

// World image passes on Direct3D 9: SMAA 1x anti-aliasing, bloom, contrast adaptive sharpening and colour
// grading. They run on the finished world, before floating names and the interface. All are off by default (Video options, Effects,
// Visuals & Guidance, Text & Image). Ported from the Windows source of 2026-11-30 (WorldImage.cpp).

#if defined(WOWDECOMP_LINUX)

struct IDirect3DDevice9;

struct WxlWorldImageSettings {
    bool smaa = false;
    float sharpen = 0.0f;         // 0 to 1
    float bloom = 0.0f;           // intensity, 0 to 1
    float bloomThreshold = 0.7f;  // minimum brightness, 0 to 1
    bool color = false;           // the five adjustments below
    float temperature = 0.0f, tint = 0.0f, contrast = 0.0f, vibrance = 0.0f;  // -1 to 1
    float vignette = 0.0f;        // 0 to 1

    bool Bloom() const { return bloom > 0.0f && bloomThreshold < 1.0f; }
    bool Graded() const { return color && (temperature != 0 || tint != 0 || contrast != 0 || vibrance != 0 || vignette > 0); }
    bool Any() const { return smaa || sharpen > 0.0f || Bloom() || Graded(); }
};

// Filters the current viewport of render target 0 in place and restores the device state. Returns false when
// nothing was drawn: everything off, an unsupported target, or an earlier failure (retried after a settings
// change or a release).
bool WxlWorldImageApply(IDirect3DDevice9* device, const WxlWorldImageSettings& settings);
// True after a failed draw, until the enabled effects change or the resources are released.
bool WxlWorldImageFailed();
// Frees every device resource. Must run before a device reset or destruction.
void WxlWorldImageRelease();

#endif
#endif
