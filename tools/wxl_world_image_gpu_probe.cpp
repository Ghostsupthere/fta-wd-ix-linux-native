// Synthetic, hidden-window probe for SMAA and sharpening. Does not start the game or alter client data.
// Build (inside shell-native.nix), then run with DXVK_WSI_DRIVER=SDL3 and an argument of 0 or 4 (MSAA samples):
//   g++ -std=c++20 -DWOWDECOMP_LINUX -I. -I.deps/dxvk/include/native/windows -I.deps/dxvk/include/native/directx
//       tools/wxl_world_image_gpu_probe.cpp WoW/Source/WorldClient/Linux/WxlWorldImage.cpp -lSDL3 -ldl
#define WOWDECOMP_GX_DXVK
#include <d3d9.h>
#include <SDL3/SDL.h>
#include <dlfcn.h>
#include <cstdio>
#include <cstdlib>
#include <vector>
#include "WoW/Source/WorldClient/Linux/WxlWorldImage.h"

static void Check(HRESULT r, const char* what) {
    if (FAILED(r)) { std::fprintf(stderr, "%s: %08x\n", what, unsigned(r)); std::exit(1); }
}
static void Require(bool ok, const char* what) {
    if (!ok) { std::fprintf(stderr, "FAILED: %s\n", what); std::exit(1); }
}
constexpr unsigned W = 128, H = 96;
static std::vector<unsigned> Pixels(IDirect3DDevice9* d) {
    IDirect3DSurface9 *target = nullptr, *resolved = nullptr, *cpu = nullptr;
    Check(d->GetRenderTarget(0, &target), "target");
    Check(d->CreateRenderTarget(W, H, D3DFMT_A8R8G8B8, D3DMULTISAMPLE_NONE, 0, FALSE, &resolved, nullptr), "resolve");
    Check(d->StretchRect(target, nullptr, resolved, nullptr, D3DTEXF_NONE), "copy");
    Check(d->CreateOffscreenPlainSurface(W, H, D3DFMT_A8R8G8B8, D3DPOOL_SYSTEMMEM, &cpu, nullptr), "cpu");
    Check(d->GetRenderTargetData(resolved, cpu), "read");
    D3DLOCKED_RECT lock = {};
    Check(cpu->LockRect(&lock, nullptr, D3DLOCK_READONLY), "lock");
    std::vector<unsigned> out(W * H);
    for (unsigned y = 0; y < H; ++y)
        for (unsigned x = 0; x < W; ++x)
            out[y * W + x] = reinterpret_cast<const unsigned*>(static_cast<const char*>(lock.pBits) + y * lock.Pitch)[x] & 0xffffff;
    cpu->UnlockRect(); target->Release(); resolved->Release(); cpu->Release();
    return out;
}
struct V { float x, y, z, w; DWORD c; };
static void Quad(IDirect3DDevice9* d, float x0, float y0, float x1, float y1, unsigned grey) {
    const DWORD c = 0xff000000u | grey * 0x010101u;
    const V v[] = {{x0 - .5f, y0 - .5f, .5f, 1, c}, {x1 - .5f, y0 - .5f, .5f, 1, c}, {x0 - .5f, y1 - .5f, .5f, 1, c}, {x1 - .5f, y1 - .5f, .5f, 1, c}};
    Check(d->SetFVF(D3DFVF_XYZRHW | D3DFVF_DIFFUSE), "fvf");
    Check(d->DrawPrimitiveUP(D3DPT_TRIANGLESTRIP, 2, v, sizeof(V)), "quad");
}
// A white aliased triangle on black on the left, a soft two-tone step on the right.
static void Scene(IDirect3DDevice9* d) {
    D3DVIEWPORT9 full = {0, 0, W, H, 0, 1};
    d->SetViewport(&full);
    d->SetRenderState(D3DRS_MULTISAMPLEANTIALIAS, FALSE);
    d->SetRenderState(D3DRS_CULLMODE, D3DCULL_NONE);
    d->SetRenderState(D3DRS_LIGHTING, FALSE);
    d->SetRenderState(D3DRS_ZENABLE, FALSE);
    Check(d->Clear(0, nullptr, D3DCLEAR_TARGET, 0xff000000, 1, 0), "clear");
    const V tri[] = {{4, 8, .5f, 1, 0xffffffff}, {60, 30, .5f, 1, 0xffffffff}, {4, 70, .5f, 1, 0xffffffff}};
    Check(d->SetFVF(D3DFVF_XYZRHW | D3DFVF_DIFFUSE), "fvf");
    Check(d->DrawPrimitiveUP(D3DPT_TRIANGLELIST, 1, tri, sizeof(V)), "triangle");
    Quad(d, 70, 0, 100, H, 100);
    Quad(d, 100, 0, W, H, 140);
}
static bool Apply(IDirect3DDevice9* d, bool smaa, float sharpen) {
    WxlWorldImageSettings s;
    s.smaa = smaa;
    s.sharpen = sharpen;
    return WxlWorldImageApply(d, s);
}
static unsigned Intermediate(const std::vector<unsigned>& p) {
    unsigned count = 0;
    for (unsigned y = 0; y < H; ++y)
        for (unsigned x = 0; x < 64; ++x) {
            const unsigned g = p[y * W + x] & 255;
            count += g > 8 && g < 247;
        }
    return count;
}
int main(int argc, char** argv) {
    const unsigned samples = argc > 1 ? unsigned(std::atoi(argv[1])) : 0;
    Require(SDL_Init(SDL_INIT_VIDEO), SDL_GetError());
    auto* window = SDL_CreateWindow("world image probe", W, H, SDL_WINDOW_VULKAN | SDL_WINDOW_HIDDEN);
    Require(window, SDL_GetError());
    auto* library = dlopen("libdxvk_d3d9.so", RTLD_NOW | RTLD_LOCAL);
    Require(library, dlerror());
    auto create = reinterpret_cast<IDirect3D9* (*)(UINT)>(dlsym(library, "Direct3DCreate9"));
    auto* d3d = create(D3D_SDK_VERSION);
    D3DPRESENT_PARAMETERS pp = {};
    pp.BackBufferWidth = W; pp.BackBufferHeight = H; pp.BackBufferFormat = D3DFMT_A8R8G8B8; pp.BackBufferCount = 1;
    pp.SwapEffect = D3DSWAPEFFECT_DISCARD; pp.Windowed = TRUE; pp.hDeviceWindow = reinterpret_cast<HWND>(window);
    pp.EnableAutoDepthStencil = TRUE; pp.AutoDepthStencilFormat = D3DFMT_D24S8;
    pp.MultiSampleType = static_cast<D3DMULTISAMPLE_TYPE>(samples);
    IDirect3DDevice9* d = nullptr;
    Check(d3d->CreateDevice(0, D3DDEVTYPE_HAL, pp.hDeviceWindow, D3DCREATE_HARDWARE_VERTEXPROCESSING, &pp, &d), "device");

    for (int round = 0; round < 2; ++round) {
        Check(d->BeginScene(), "begin");
        Scene(d);
        const auto plain = Pixels(d);
        Require(Intermediate(plain) == 0, "the source edge is aliased");
        Require(!Apply(d, false, 0), "off draws nothing");
        Require(Pixels(d) == plain, "off leaves the image");

        d->SetRenderState(D3DRS_ZENABLE, TRUE);
        d->SetRenderState(D3DRS_ALPHABLENDENABLE, TRUE);
        IDirect3DSurface9 *depthBefore = nullptr, *depthAfter = nullptr;
        d->GetDepthStencilSurface(&depthBefore);
        Require(Apply(d, true, 0), "SMAA draws");
        DWORD z = 0, blend = 0;
        d->GetRenderState(D3DRS_ZENABLE, &z);
        d->GetRenderState(D3DRS_ALPHABLENDENABLE, &blend);
        IDirect3DPixelShader9* shader = nullptr;
        d->GetPixelShader(&shader);
        d->GetDepthStencilSurface(&depthAfter);
        Require(z == TRUE && blend == TRUE && !shader && depthBefore == depthAfter, "device state restored");
        depthBefore->Release(); depthAfter->Release();
        const auto smaa = Pixels(d);
        std::printf("SMAA smoothed pixels: %u\n", Intermediate(smaa));
        Require(Intermediate(smaa) > 40, "SMAA smooths the edge");
        Require(smaa[39 * W + 10] == 0xffffff && smaa[5 * W + 50] == 0 && smaa[48 * W + 85] == plain[48 * W + 85], "flat areas untouched");

        Scene(d);
        Require(Apply(d, false, 1.0f), "sharpen draws");
        const auto sharp = Pixels(d);
        const int low = sharp[48 * W + 99] & 255, high = sharp[48 * W + 100] & 255;
        std::printf("sharpened step: %d|%d from 100|140\n", low, high);
        Require(low < 99 && high > 141, "sharpening raises local contrast");
        Require(sharp[48 * W + 85] == plain[48 * W + 85] && sharp[48 * W + 115] == plain[48 * W + 115], "flat colours exact");

        Scene(d);
        Require(Apply(d, true, 0.5f), "both draw");
        const auto both = Pixels(d);
        Require(Intermediate(both) > 30 && (both[48 * W + 99] & 255) < 100, "both effects apply");

        // Bloom: light spills past the bright triangle; dim areas below the threshold stay as they were.
        Scene(d);
        WxlWorldImageSettings glow;
        glow.bloom = 1.0f;
        Require(WxlWorldImageApply(d, glow), "bloom draws");
        const auto bloomed = Pixels(d);
        unsigned spill = 0;
        for (unsigned y = 0; y < H; ++y)
            for (unsigned x = 0; x < 68; ++x) spill += !(plain[y * W + x] & 255) && (bloomed[y * W + x] & 255) > 4;
        std::printf("bloom spill pixels: %u\n", spill);
        Require(spill > 100, "bloom spreads light");
        Require(bloomed[48 * W + 115] == plain[48 * W + 115] && bloomed[39 * W + 10] == 0xffffff, "dim and white unchanged");

        // Colour: neutral settings draw nothing; warm raises red over blue; black and white stay fixed.
        Scene(d);
        WxlWorldImageSettings grade;
        grade.color = true;
        Require(!WxlWorldImageApply(d, grade), "neutral colour draws nothing");
        grade.temperature = 1.0f;
        Require(WxlWorldImageApply(d, grade), "colour draws");
        auto warm = Pixels(d);
        const unsigned mid = warm[48 * W + 115];
        std::printf("warm grey 140 -> %06x\n", mid);
        Require((mid >> 16 & 255) > 145 && (mid & 255) < 135, "temperature warms");
        Require(warm[39 * W + 10] == 0xffffff && warm[5 * W + 50] == 0, "endpoints fixed");

        Scene(d);
        grade.temperature = 0.0f;
        grade.vignette = 1.0f;
        Require(WxlWorldImageApply(d, grade), "vignette draws");
        const auto dim = Pixels(d);
        Require((dim[48 * W + 85] & 255) >= 98 && (dim[1 * W + 126] & 255) < 80, "corners darken, centre keeps");

        // Everything together.
        Scene(d);
        WxlWorldImageSettings all = grade;
        all.smaa = true;
        all.sharpen = 0.5f;
        all.bloom = 0.5f;
        all.contrast = 0.5f;
        Require(WxlWorldImageApply(d, all), "all draw");

        // A world viewport smaller than the target: nothing outside it changes.
        Scene(d);
        D3DVIEWPORT9 part = {32, 16, 80, 64, 0, 1}, after = {};
        d->SetViewport(&part);
        Require(Apply(d, true, 1.0f), "sub-viewport draws");
        d->GetViewport(&after);
        Require(after.X == 32 && after.Width == 80, "viewport restored");
        const auto sub = Pixels(d);
        unsigned inside = 0;
        for (unsigned y = 0; y < H; ++y)
            for (unsigned x = 0; x < W; ++x) {
                const bool in = x >= 32 && x < 112 && y >= 16 && y < 80;
                if (!in) Require(sub[y * W + x] == plain[y * W + x], "outside the viewport untouched");
                else inside += sub[y * W + x] != plain[y * W + x];
            }
        Require(inside > 20, "inside the viewport filtered");
        D3DVIEWPORT9 full = {0, 0, W, H, 0, 1};
        d->SetViewport(&full);
        Check(d->EndScene(), "end");
        WxlWorldImageRelease();
        Check(d->Reset(&pp), "reset after release");
    }
    Require(d->Release() == 0, "no leaked device references");
    std::printf("world image probe passed (%ux MSAA)\n", samples);
    d3d->Release();
    SDL_Quit();
    return 0;
}
