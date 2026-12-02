#ifndef WOW_SOURCE_WORLDCLIENT_LINUX_WXLWORLDIMAGE_H
#define WOW_SOURCE_WORLDCLIENT_LINUX_WXLWORLDIMAGE_H

// World image passes on Direct3D 9: SMAA 1x anti-aliasing and contrast adaptive sharpening. They run on the
// finished world, before floating names and the interface. Both are off by default (Video options, Effects,
// Visuals & Guidance, Text & Image). Ported from the Windows source of 2026-11-30 (WorldImage.cpp).

#if defined(WOWDECOMP_LINUX)

struct IDirect3DDevice9;

// Filters the current viewport of render target 0 in place and restores the device state. sharpen is 0 to 1.
// Returns false when nothing was drawn: both effects off, an unsupported target, or an earlier failure
// (retried after a settings change or a release).
bool WxlWorldImageApply(IDirect3DDevice9* device, bool smaa, float sharpen);
// Frees every device resource. Must run before a device reset or destruction.
void WxlWorldImageRelease();

#endif
#endif
