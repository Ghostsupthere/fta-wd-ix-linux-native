// Engine glue for the native unit-outline port: installs the event sources the supplied wxl-unit-outline
// (WxlUnitOutline/Outline.cpp) subscribes to. The Windows core fired OnM2BatchDraw, OnEndScene, OnDeviceLost,
// OnDeviceReset and OnWorldLeave from detours; here the same events are dispatched from the native draw path.
#if defined(WOWDECOMP_LINUX)
#define WOWDECOMP_GX_DXVK
#include <d3d9.h>
#endif
#include "WoW/Source/WorldClient/Linux/WxlUnitOutline.h"
#if defined(WOWDECOMP_LINUX)
#include "Engine/Source/Model2/M2Model.h"
#include "Engine/Source/ModernAssets/NativeDiagnostic.h"
#include "Engine/Source/ModernAssets/NativeVisualHooks.h"
#include "WoW/Source/Ui/Linux/WxlCombatReadability.h"
#include "WoW/Source/Ui/Linux/WxlControlBridge.h"
#include "WoW/Source/WorldClient/Linux/WxlFeatureSwitches.h"
#include "WoW/Source/WorldClient/Linux/WxlUnitOutline/gpu/Control.hpp"
#include "WoW/Source/WorldClient/Linux/WxlUnitOutline/events/EventScript.hpp"
#include "WoW/Source/WorldClient/Linux/WxlUnitOutline/game/camera/Camera.hpp"
#include "WoW/Source/WorldClient/Linux/WxlVisualEnvironment.h"
#include "WoW/Source/WorldClient/World.h"

void WxlUnitOutlineInit();               // WxlUnitOutline/Outline.cpp
bool WxlUnitOutlineStoreCamera();        // WxlUnitOutline/NativeFacade.cpp

namespace {
namespace ev = wxl::events;
bool g_installed = false;
bool g_built = false;   // the renderer exists; made the first time something is switched on
bool g_active = false;  // it is drawing, and model batches are reported to it
bool g_cameraFresh = false;

// Anything to draw: an outline, facing markers, or the add-on's frontal guide.
bool Wanted() {
    wxl::gpu::control::Settings control{};
    if (WxlGetControlSettings(&control, sizeof(control)) &&
        (control.outlineEnabled || control.facingMode != wxl::gpu::control::FacingOff))
        return true;
    const wxl::readability::Settings guide = WxlReadabilitySnapshot();
    return guide.enabled && guide.dangerEnabled;
}

void OnBatch(CM2Model* model, void* device, int type, int base, unsigned minimum, unsigned count, unsigned start, unsigned primitives) {
    // The outline reads the world camera for its ground cues; take it once per frame, at the first model batch
    // of the world pass, when the Gx matrices are the world camera's.
    if (!g_cameraFresh) g_cameraFresh = WxlUnitOutlineStoreCamera();
    ev::M2BatchDrawArgs args{};
    args.device = device;
    args.model = model;
    args.primType = type;
    args.baseVertex = base;
    args.minIndex = minimum;
    args.numVerts = count;
    args.startIndex = start;
    args.primCount = primitives;
    args.phase = 1;
    args.uiModelPass = model->m_scene != World::s_m2Scene;
    ev::Dispatch(ev::Event::OnM2BatchDraw, args);
}

// Releases everything the renderer holds and stops reporting model batches to it.
void Rest() {
    ev::Dispatch(ev::Event::OnWorldLeave, ev::WorldLeaveArgs{});
    ev::Dispatch(ev::Event::OnDeviceLost, ev::DeviceResetArgs{nullptr});
    NativeVisualHooks::m2BatchDrawn = nullptr;
    g_active = false;
    g_cameraFresh = false;
}

void OnOverlay(void* device) {
    if (!Wanted()) {
        if (g_active) Rest();
        return;
    }
    if (!g_built) { WxlUnitOutlineInit(); g_built = true; }
    if (!g_active) {
        NativeVisualHooks::m2BatchDrawn = &OnBatch;
        g_active = true;
        WxlNativeDiagnostic("unit-outline: drawing");
    }
    ev::Dispatch(ev::Event::OnEndScene, ev::EndSceneArgs{device});
    g_cameraFresh = false;
}

void OnDeviceLost() {
    // A null device releases every default-pool resource the module holds.
    ev::Dispatch(ev::Event::OnDeviceLost, ev::DeviceResetArgs{nullptr});
    g_cameraFresh = false;
}
}  // namespace

void WxlUnitOutlineInstall() {
    if (g_installed || !WxlFeatureAllowed("WXL_UNIT_OVERLAYS")) return;
    g_installed = true;
    NativeVisualHooks::outlineOverlay = &OnOverlay;
    NativeVisualHooks::outlineDeviceLost = &OnDeviceLost;
    WxlNativeDiagnostic("unit-outline: installed");
}

void WxlUnitOutlineWorldLeave() {
    if (!g_active) return;
    ev::Dispatch(ev::Event::OnWorldLeave, ev::WorldLeaveArgs{});
    g_cameraFresh = false;
}
#else
void WxlUnitOutlineInstall() {}
void WxlUnitOutlineWorldLeave() {}
#endif
