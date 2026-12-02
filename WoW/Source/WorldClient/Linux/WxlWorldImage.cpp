#if defined(WOWDECOMP_LINUX)
#define WOWDECOMP_GX_DXVK
#include <d3d9.h>
#include "WxlWorldImage.h"
#include "Engine/Source/ModernAssets/WxlWorldImage/AreaTex.h"
#include "Engine/Source/ModernAssets/WxlWorldImage/SearchTex.h"
#include "Engine/Source/ModernAssets/WxlWorldImage/image_shaders.h"
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstring>

namespace {
enum Surface { Scene, Edges, Weights, Area, Search, SurfaceCount, World = SurfaceCount };
enum Shader { Edge, Weight, Neighbor, Sharpen, ShaderCount };

struct Cache {
    IDirect3DDevice9* device = nullptr;
    IDirect3DTexture9* textures[SurfaceCount] = {};
    IDirect3DSurface9* surfaces[SurfaceCount] = {};
    IDirect3DSurface9* resolve = nullptr;
    IDirect3DPixelShader9* shaders[ShaderCount] = {};
    IDirect3DStateBlock9* state = nullptr;
    UINT width = 0, height = 0, targetWidth = 0, targetHeight = 0;
    D3DFORMAT format = D3DFMT_UNKNOWN;
    D3DMULTISAMPLE_TYPE samples = D3DMULTISAMPLE_NONE;
} cache;
bool failed = false;
bool lastSmaa = false;
bool lastSharpen = false;

template<class T> void Free(T*& object) {
    if (object) object->Release();
    object = nullptr;
}

bool Target(IDirect3DDevice9* d, Surface slot, UINT width, UINT height, D3DFORMAT format) {
    if (cache.textures[slot]) return true;
    return SUCCEEDED(d->CreateTexture(width, height, 1, D3DUSAGE_RENDERTARGET, format, D3DPOOL_DEFAULT,
                                      &cache.textures[slot], nullptr)) &&
           SUCCEEDED(cache.textures[slot]->GetSurfaceLevel(0, &cache.surfaces[slot]));
}

// The two SMAA lookup tables, expanded to A8R8G8B8.
bool Table(IDirect3DDevice9* d, Surface slot, UINT width, UINT height, const unsigned char* bytes, bool twoChannels) {
    if (cache.textures[slot]) return true;
    IDirect3DTexture9* upload = nullptr;
    if (FAILED(d->CreateTexture(width, height, 1, 0, D3DFMT_A8R8G8B8, D3DPOOL_SYSTEMMEM, &upload, nullptr))) return false;
    D3DLOCKED_RECT lock = {};
    bool ok = SUCCEEDED(upload->LockRect(0, &lock, nullptr, 0));
    if (ok) {
        for (UINT y = 0; y < height; ++y) {
            auto* row = reinterpret_cast<uint32_t*>(static_cast<char*>(lock.pBits) + y * lock.Pitch);
            for (UINT x = 0; x < width; ++x) {
                const size_t i = size_t(y) * width + x;
                const uint32_t red = twoChannels ? bytes[2 * i] : bytes[i];
                const uint32_t green = twoChannels ? bytes[2 * i + 1] : 0;
                row[x] = 0xff000000u | (red << 16) | (green << 8);
            }
        }
        ok = SUCCEEDED(upload->UnlockRect(0)) &&
             SUCCEEDED(d->CreateTexture(width, height, 1, 0, D3DFMT_A8R8G8B8, D3DPOOL_DEFAULT, &cache.textures[slot], nullptr)) &&
             SUCCEEDED(d->UpdateTexture(upload, cache.textures[slot]));
    }
    upload->Release();
    return ok;
}

bool Prepare(IDirect3DDevice9* d, const D3DSURFACE_DESC& target, UINT width, UINT height, bool smaa) {
    if (cache.device != d || cache.width != width || cache.height != height || cache.targetWidth != target.Width ||
        cache.targetHeight != target.Height || cache.format != target.Format || cache.samples != target.MultiSampleType) {
        WxlWorldImageRelease();
        cache.device = d;
        cache.width = width;
        cache.height = height;
        cache.targetWidth = target.Width;
        cache.targetHeight = target.Height;
        cache.format = target.Format;
        cache.samples = target.MultiSampleType;
    }
    const unsigned char* const code[ShaderCount] = {wxl_world_image_shaders::kEdge, wxl_world_image_shaders::kWeight,
                                                    wxl_world_image_shaders::kNeighbor, wxl_world_image_shaders::kSharpen};
    for (int i = 0; i < ShaderCount; ++i)
        if (!cache.shaders[i] && FAILED(d->CreatePixelShader(reinterpret_cast<const DWORD*>(code[i]), &cache.shaders[i])))
            return false;
    if (!cache.state && FAILED(d->CreateStateBlock(D3DSBT_ALL, &cache.state))) return false;
    if (!Target(d, Scene, width, height, target.Format)) return false;
    return !smaa || (Target(d, Edges, width, height, target.Format) && Target(d, Weights, width, height, D3DFMT_A8R8G8B8) &&
                     Table(d, Area, AREATEX_WIDTH, AREATEX_HEIGHT, areaTexBytes, true) &&
                     Table(d, Search, SEARCHTEX_WIDTH, SEARCHTEX_HEIGHT, searchTexBytes, false));
}

bool CopyScene(IDirect3DDevice9* d, IDirect3DSurface9* world, const D3DVIEWPORT9& view) {
    const RECT source = {LONG(view.X), LONG(view.Y), LONG(view.X + view.Width), LONG(view.Y + view.Height)};
    const bool whole = !view.X && !view.Y && view.Width == cache.targetWidth && view.Height == cache.targetHeight;
    // A multisampled target can only be resolved whole.
    if (!whole && cache.samples != D3DMULTISAMPLE_NONE) {
        if (!cache.resolve && FAILED(d->CreateRenderTarget(cache.targetWidth, cache.targetHeight, cache.format,
                                                           D3DMULTISAMPLE_NONE, 0, FALSE, &cache.resolve, nullptr)))
            return false;
        if (FAILED(d->StretchRect(world, nullptr, cache.resolve, nullptr, D3DTEXF_NONE))) return false;
        world = cache.resolve;
    }
    return SUCCEEDED(d->StretchRect(world, whole ? nullptr : &source, cache.surfaces[Scene], nullptr, D3DTEXF_NONE));
}

bool SetStates(IDirect3DDevice9* d, UINT targets) {
    if (FAILED(d->SetDepthStencilSurface(nullptr))) return false;
    for (UINT i = 1; i < targets; ++i)
        if (FAILED(d->SetRenderTarget(i, nullptr))) return false;
    if (FAILED(d->SetVertexShader(nullptr)) || FAILED(d->SetFVF(D3DFVF_XYZRHW)) || FAILED(d->SetStreamSourceFreq(0, 1)))
        return false;
    const struct { D3DRENDERSTATETYPE key; DWORD value; } states[] = {
        {D3DRS_ZENABLE, FALSE}, {D3DRS_ZWRITEENABLE, FALSE}, {D3DRS_STENCILENABLE, FALSE}, {D3DRS_ALPHATESTENABLE, FALSE},
        {D3DRS_ALPHABLENDENABLE, FALSE}, {D3DRS_FOGENABLE, FALSE}, {D3DRS_SRGBWRITEENABLE, FALSE},
        {D3DRS_SCISSORTESTENABLE, FALSE}, {D3DRS_CLIPPLANEENABLE, 0}, {D3DRS_FILLMODE, D3DFILL_SOLID},
        {D3DRS_CULLMODE, D3DCULL_NONE}, {D3DRS_MULTISAMPLEMASK, 0xffffffff}};
    for (auto s : states)
        if (FAILED(d->SetRenderState(s.key, s.value))) return false;
    const struct { D3DSAMPLERSTATETYPE key; DWORD value; } filters[] = {
        {D3DSAMP_MINFILTER, D3DTEXF_LINEAR}, {D3DSAMP_MAGFILTER, D3DTEXF_LINEAR}, {D3DSAMP_MIPFILTER, D3DTEXF_NONE},
        {D3DSAMP_ADDRESSU, D3DTADDRESS_CLAMP}, {D3DSAMP_ADDRESSV, D3DTADDRESS_CLAMP}, {D3DSAMP_SRGBTEXTURE, FALSE}};
    for (DWORD i = 0; i < 3; ++i)
        for (auto s : filters)
            if (FAILED(d->SetSamplerState(i, s.key, s.value))) return false;
    return true;
}

struct Pass {
    Shader shader;
    Surface target;
    Surface inputs[3];
};

bool Draw(IDirect3DDevice9* d, const Pass& pass, IDirect3DSurface9* world, const D3DVIEWPORT9& view, float sharpen) {
    for (DWORD i = 0; i < 3; ++i)
        if (FAILED(d->SetTexture(i, nullptr))) return false;
    const bool final = pass.target == World;
    const D3DVIEWPORT9 area = {final ? view.X : 0, final ? view.Y : 0, cache.width, cache.height, 0.0f, 1.0f};
    const float constants[3][4] = {
        {1.0f / cache.width, 1.0f / cache.height, float(cache.width), float(cache.height)},
        {1.0f / cache.width, 1.0f / cache.height, float(area.X), float(area.Y)},
        {sharpen, 0.0f, 0.0f, 0.0f}};
    if (FAILED(d->SetRenderTarget(0, final ? world : cache.surfaces[pass.target])) || FAILED(d->SetViewport(&area)) ||
        FAILED(d->SetPixelShader(cache.shaders[pass.shader])) ||
        FAILED(d->SetRenderState(D3DRS_COLORWRITEENABLE, final ? 7 : 15)) ||
        FAILED(d->SetPixelShaderConstantF(0, constants[0], 3)))
        return false;
    // The edge pass discards pixels without an edge.
    if (pass.shader == Edge && FAILED(d->Clear(0, nullptr, D3DCLEAR_TARGET, 0, 1.0f, 0))) return false;
    for (DWORD i = 0; i < 3; ++i)
        if (pass.inputs[i] != World && FAILED(d->SetTexture(i, cache.textures[pass.inputs[i]]))) return false;
    const float l = area.X - 0.5f, t = area.Y - 0.5f, r = l + area.Width, b = t + area.Height;
    const float quad[4][4] = {{l, t, 0, 1}, {r, t, 0, 1}, {l, b, 0, 1}, {r, b, 0, 1}};
    return SUCCEEDED(d->DrawPrimitiveUP(D3DPT_TRIANGLESTRIP, 2, quad, sizeof(quad[0])));
}

bool Run(IDirect3DDevice9* d, IDirect3DSurface9* world, const D3DVIEWPORT9& view, bool smaa, float sharpen) {
    D3DSURFACE_DESC desc = {};
    if (FAILED(world->GetDesc(&desc))) return false;
    if (desc.Format != D3DFMT_A8R8G8B8 && desc.Format != D3DFMT_X8R8G8B8 && desc.Format != D3DFMT_A2R10G10B10 &&
        desc.Format != D3DFMT_A2B10G10R10)
        return false;
    if (!view.Width || !view.Height || view.X + view.Width > desc.Width || view.Y + view.Height > desc.Height) return false;
    if (!Prepare(d, desc, view.Width, view.Height, smaa) || !CopyScene(d, world, view)) return false;

    D3DCAPS9 caps = {};
    if (FAILED(d->GetDeviceCaps(&caps)) || FAILED(cache.state->Capture())) return false;
    const UINT targets = std::min<UINT>(caps.NumSimultaneousRTs, 4);
    IDirect3DSurface9* color[4] = {};
    IDirect3DSurface9* depth = nullptr;
    for (UINT i = 1; i < targets; ++i)
        if (FAILED(d->GetRenderTarget(i, &color[i]))) color[i] = nullptr;
    if (FAILED(d->GetDepthStencilSurface(&depth))) depth = nullptr;

    bool ok = SetStates(d, targets);
    if (ok && smaa) {
        ok = Draw(d, {Edge, Edges, {Scene, World, World}}, world, view, sharpen) &&
             Draw(d, {Weight, Weights, {Edges, Area, Search}}, world, view, sharpen) &&
             Draw(d, {Neighbor, sharpen > 0 ? Edges : World, {Scene, Weights, World}}, world, view, sharpen);
        if (ok && sharpen > 0) ok = Draw(d, {Sharpen, World, {Edges, World, World}}, world, view, sharpen);
    } else if (ok) {
        ok = Draw(d, {Sharpen, World, {Scene, World, World}}, world, view, sharpen);
    }

    for (DWORD i = 0; i < 3; ++i) d->SetTexture(i, nullptr);
    d->SetDepthStencilSurface(nullptr);
    d->SetRenderTarget(0, world);
    for (UINT i = 1; i < targets; ++i) d->SetRenderTarget(i, color[i]);
    d->SetDepthStencilSurface(depth);
    cache.state->Apply();
    d->SetViewport(&view);
    for (auto*& surface : color) Free(surface);
    Free(depth);
    return ok;
}
}

bool WxlWorldImageApply(IDirect3DDevice9* device, bool smaa, float sharpen) {
    sharpen = sharpen > 0.0f ? std::min(sharpen, 1.0f) : 0.0f;
    if (smaa != lastSmaa || (sharpen > 0) != lastSharpen) {
        lastSmaa = smaa;
        lastSharpen = sharpen > 0;
        failed = false;
        if (!smaa && !(sharpen > 0)) WxlWorldImageRelease();
        std::fprintf(stderr, "world image: smaa=%d sharpen=%.2f\n", smaa, sharpen);
    }
    if (!device || failed || (!smaa && !(sharpen > 0))) return false;
    IDirect3DSurface9* world = nullptr;
    D3DVIEWPORT9 view = {};
    if (FAILED(device->GetRenderTarget(0, &world)) || !world) return false;
    const bool ok = SUCCEEDED(device->GetViewport(&view)) && Run(device, world, view, smaa, sharpen);
    world->Release();
    if (!ok) {
        std::fprintf(stderr, "world image: unavailable (%ux%u viewport); off until the settings change\n",
                     unsigned(view.Width), unsigned(view.Height));
        WxlWorldImageRelease();
        failed = true;
    }
    return ok;
}

void WxlWorldImageRelease() {
    for (auto*& surface : cache.surfaces) Free(surface);
    for (auto*& texture : cache.textures) Free(texture);
    for (auto*& shader : cache.shaders) Free(shader);
    Free(cache.resolve);
    Free(cache.state);
    cache = {};
    failed = false;
}
#endif
