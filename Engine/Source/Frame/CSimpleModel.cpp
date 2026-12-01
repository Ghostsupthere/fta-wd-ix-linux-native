#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <set>
#include <strings.h>
#include "Engine/Source/Frame/CSimpleModel.h"
#include "Engine/Source/Base/Coordinate.h"
#include "Engine/Source/Base/Handle.h"
#include "Engine/Source/Base/Status.h"
#include "Engine/Source/Frame/CRenderBatch.h"
#include "Engine/Source/Frame/CScriptObject.h"
#include "Engine/Source/Frame/CScriptRegion.h"
#include "Engine/Source/Frame/CSimpleFrame.h"
#include "Engine/Source/FrameScript/FrameScript.h"
#include "Engine/Source/FrameXML/LoadXML.h"
#include "Engine/Source/FrameXML/XMLTree.h"
#include "Engine/Source/Gx/CGxDevice/CGxDevice.h"
#include "Engine/Source/Gx/CGxTexFlags.h"
#include "Engine/Source/Gx/Gx.h"
#include "Engine/Source/Model2/M2Cache.h"
#include "Engine/Source/Model2/M2Data.h"
#include "Engine/Source/Model2/M2Model.h"
#include "Engine/Source/Model2/M2Scene.h"
#include "Engine/Source/Model2/M2Shared.h"
#include "Engine/Source/Services/Camera.h"
#include "Engine/Source/Services/CameraInt.h"
#include "Engine/Source/Services/SysMessage.h"
#include "Engine/Source/Services/Texture.h"
#include "Engine/Source/ShaderEffect/ShaderEffect.h"
#include "Engine/Source/Storm/H/storm.h"
#include "Engine/Source/Tempest/C44Matrix.h"
#include "Engine/Source/Tempest/CMath.h"
#include "Engine/Source/Tempest/CRect.h"
#include "Engine/Source/lua-5.1/src/lauxlib.h"

// STATIC: 0x00B2CB0C
const char* CSimpleModel::s_objectTypeName = "Model";

// STATIC: 0x00DCE428
int32_t CSimpleModel::s_objectType;

// STATIC: 0x00DCE42C
CDataAllocator CSimpleModel::s_allocator(sizeof(CSimpleModel), 3);

// VERIFY: e99a2a7c auto
// OFFSET: 0x0095F370
static void AnimFinishedCallback(CM2Model* model, uint32_t boneId, uint32_t sequenceId, int32_t interrupted, uint32_t time, uint64_t param) {
    if (!interrupted) {
        CSimpleModel* simpleModel = reinterpret_cast<CSimpleModel*>(static_cast<uintptr_t>(param));

        if (simpleModel->m_onAnimFinished.m_luaRef) {
            simpleModel->RunScript(simpleModel->m_onAnimFinished, 0, nullptr);
        }
    }
}

// A component or another scene owner can keep a model alive after its frame has dropped it, so
// take the frame's callbacks off the model before letting go of it.
void CSimpleModel::ReleaseFrameModel() {
    CM2Model* model = this->m_model;
    if (!model) {
        return;
    }
    this->m_model = nullptr;
    if (model->m_loadedCallback == &CSimpleModel::ModelLoaded && model->m_loadedArg == this) {
        model->m_loadedCallback = nullptr;
        model->m_loadedArg = nullptr;
    }
    if (model->m_lightingCallback == &CSimpleModel::LightingCallback && model->m_lightingArg == this) {
        model->m_lightingCallback = nullptr;
        model->m_lightingArg = nullptr;
    }
    if (model->m_sequenceCallback == reinterpret_cast<void*>(&AnimFinishedCallback)
        && model->m_sequenceCallbackParam == reinterpret_cast<uintptr_t>(this)) {
        model->SetSequenceCallback(nullptr, 0);
    }
    model->Release();
}

// INLINED
int32_t CSimpleModel::GetObjectType() {
    if (!CSimpleModel::s_objectType) {
        CSimpleModel::s_objectType = ++FrameScript_Object::s_objectTypes;
    }

    return CSimpleModel::s_objectType;
}

// INLINED
void CSimpleModel::operator delete(void* ptr) {
    if (ptr) {
        CSimpleModel::s_allocator.PutData(ptr, nullptr, 0);
    }
}

// VERIFY: 56a4df90 auto
// OFFSET: 0x004E60B0
int32_t CSimpleModel::IsDrawable() {
    return this->m_model && this->m_model->IsDrawable(0, 1);
}

// VERIFY: 9bb9dd69 auto
// OFFSET: 0x004E60D0
bool CSimpleModel::IsA(int32_t type) {
    return type == CSimpleModel::s_objectType || type == CSimpleFrame::s_objectType || type == CScriptRegion::s_objectType || type == CScriptObject::s_objectType;
}

// VERIFY: 3d38f994 auto
// OFFSET: 0x004E6110
bool CSimpleModel::IsA(const char* typeName) {
    return !SStrCmpI(typeName, CSimpleModel::s_objectTypeName, STORM_MAX_STR) || CSimpleFrame::IsA(typeName);
}

// VERIFY: 2b17add5 auto
// OFFSET: 0x004E6150
const char* CSimpleModel::GetObjectTypeName() {
    return CSimpleModel::s_objectTypeName;
}

// VERIFY: 504a298c auto
// OFFSET: 0x00632050
void CSimpleModel::SetGlow(float glow) {
}

// VERIFY: 13ff18fe auto
// OFFSET: 0x008C8DE0
int32_t CSimpleModel::AdvanceTime() {
    return 1;
}

// VERIFY: d4b291b5 auto
// OFFSET: [0x0095F3A0, 0x0095F670, 0x0095F7D0]
CSimpleModel::~CSimpleModel() {
#if defined(WOWDECOMP_LINUX)
    if (this->m_model) this->m_model->m_wxlEquipmentPreviewOwner = false;
#endif
    if (this->m_camera) {
        HandleClose(reinterpret_cast<HOBJECT>(this->m_camera));
    }

    this->ReleaseFrameModel();

    if (this->m_scene) {
        this->m_scene->Release();
    }
}

// VERIFY: 8bffeeff auto
// OFFSET: 0x0095F410
int32_t CSimpleModel::GetScriptMetaTable() {
    return CSimpleModel::s_metatable;
}

// VERIFY: 79a3582b auto
// OFFSET: 0x0095F420
FrameScript_Object::ScriptIx* CSimpleModel::GetScriptByName(const char* name, FrameScript_Object::ScriptData& data) {
    FrameScript_Object::ScriptIx* script = CSimpleFrame::GetScriptByName(name, data);

    if (script) {
        return script;
    }

    if (!SStrCmpI(name, "OnUpdateModel", STORM_MAX_STR)) {
        return &this->m_onUpdateModel;
    }

    if (!SStrCmpI(name, "OnAnimFinished", STORM_MAX_STR)) {
        return &this->m_onAnimFinished;
    }

    return nullptr;
}

// VERIFY: 4c330b1e auto
// OFFSET: 0x0095F480
void CSimpleModel::GetScriptTime(lua_State* L, double* time, uint32_t* count, int32_t recurse) {
    FrameScript_Object::GetScriptTime(L, this->m_onUpdateModel, time, count);
    FrameScript_Object::GetScriptTime(L, this->m_onAnimFinished, time, count);
    CSimpleFrame::GetScriptTime(L, time, count, recurse);
}

// VERIFY: a46fe975 auto
// OFFSET: 0x0095F4D0
void CSimpleModel::ModelLoaded(CM2Model* model, void* arg) {
    static_cast<CSimpleModel*>(arg)->OnModelLoaded(model);
}

// VERIFY: 21715380 auto
// OFFSET: 0x0095F4F0
void CSimpleModel::SetCamera(CCamera* camera) {
    CCamera* newCamera = camera;

    if (camera) {
        newCamera = reinterpret_cast<CCamera*>(HandleDuplicate(reinterpret_cast<HOBJECT>(camera)));
    }

    if (this->m_camera) {
        HandleClose(reinterpret_cast<HOBJECT>(this->m_camera));
    }

    this->m_camera = newCamera;
    this->m_pendingCameraIndex = 0xFFFFFFFF;
    this->m_pendingCameraId = 0xFFFFFFFF;
}

// VERIFY: 26f68f9c auto
// OFFSET: 0x0095F540
void CSimpleModel::SetCameraByID(uint32_t id) {
    if (!this->m_model || !this->m_model->IsLoaded(0, 0)) {
        this->m_pendingCameraId = id;
        return;
    }

    if (id < NUM_OBJECT_CAMERAS) {
        this->SetCamera(this->m_model->GetCameraById(id));
        return;
    }

    if (this->m_camera) {
        HandleClose(reinterpret_cast<HOBJECT>(this->m_camera));
    }

    this->m_camera = nullptr;
    this->m_pendingCameraIndex = 0xFFFFFFFF;
    this->m_pendingCameraId = 0xFFFFFFFF;
}

// VERIFY: 99c16903 auto
// OFFSET: 0x0095F5C0
void CSimpleModel::SetLight(const CM2Light& light) {
    this->m_light = light;
}

// VERIFY: bd3e4cc4 auto
// OFFSET: 0x0095F5E0
void CSimpleModel::SetSequence(uint32_t sequence) {
    if (this->m_model) {
        this->m_model->SetBoneSequence(0xFFFFFFFF, sequence, 0xFFFFFFFF, 0, 1.0f, 0, 1);
    }
}

// VERIFY: 5e59b8f4 auto
// OFFSET: 0x0095F610
int32_t CSimpleModel::SetSequenceTime(uint32_t sequence, int32_t time) {
    if (this->m_model) {
        this->m_model->SetBoneSequence(0xFFFFFFFF, sequence, 0xFFFFFFFF, time, 1.0f, 0, 1);
    }

    return 1;
}

// VERIFY: 209c9b4c auto
// OFFSET: 0x0095F650
CM2Scene* CSimpleModel::GetScene() {
    if (!this->m_scene) {
        this->m_scene = M2CreateScene();
    }

    return this->m_scene;
}

// VERIFY: 2fd138ba manual
// OFFSET: 0x0095F680
CSimpleModel::CSimpleModel(CSimpleFrame* parent) : CSimpleFrame(parent) {
    this->m_scene = nullptr;
    this->m_model = nullptr;
    this->m_camera = nullptr;
    this->m_pendingCameraIndex = 0;
    this->m_pendingCameraId = 0;
    this->m_facing = 0.0f;
    this->m_flags = 0;
    this->m_modelScale = 1.0f;
    this->m_fogNear = 0.0f;
    this->m_fogFar = 1.0f;
    this->m_bounds.b = C3Vector();
    this->m_bounds.t = C3Vector();
    this->m_light.SetVisible(0);
    this->m_light.SetLightType(M2LIGHT_POINT);
    this->m_light.m_ambColor = C3Vector(1.0f, 1.0f, 1.0f);
    this->m_light.m_dirColor = C3Vector(1.0f, 1.0f, 1.0f);
    this->m_fogColor.b = 0xFF;
    this->m_fogColor.g = 0xFF;
    this->m_fogColor.r = 0xFF;
    this->m_fogColor.a = 0xFF;
}

// VERIFY: ac71f78a auto
// OFFSET: 0x0095F800
void CSimpleModel::LoadXML(XMLNode* node, CStatus* status) {
    this->CSimpleFrame::LoadXML(node, status);

    const char* file = node->GetAttributeByName("file");

    if (file && *file) {
        this->SetModel(file);

        if (!this->m_model) {
            const char* name = this->GetName();
            status->Add(STATUS_WARNING, "Frame %s: Bad model file: %s", name ? name : "<unnamed>", file);
        }
    }

    const char* scale = node->GetAttributeByName("scale");

    if (scale && *scale) {
        float value = SStrToFloat(scale);

        if (value > 0.0f) {
            this->m_modelScale = value;
        } else {
            const char* name = this->GetName();
            status->Add(STATUS_WARNING, "Frame %s: Invalid model scale: %s", name ? name : "<unnamed>", scale);
        }
    }

    const char* fogNear = node->GetAttributeByName("fogNear");

    if (fogNear && *fogNear) {
        float value = SStrToFloat(fogNear);
        this->m_fogNear = value < 0.0f ? 0.0f : value;
    }

    const char* fogFar = node->GetAttributeByName("fogFar");

    if (fogFar && *fogFar) {
        float value = SStrToFloat(fogFar);
        this->m_fogFar = value < 0.0f ? 0.0f : value;
    }

    for (XMLNode* child = node->m_child; child; child = child->m_next) {
        if (!SStrCmpI(child->m_name.m_str, "FogColor", STORM_MAX_STR)) {
            CImVector color;
            LoadXML_Color(child, color, status);
            this->m_fogColor = color;
            this->m_flags |= CSimpleModel::MODEL_FOGGED;
        }
    }
}

// VERIFY: 4963ebe3 auto
// OFFSET: 0x0095F990
void CSimpleModel::SetModel(const char* fileName) {
    CM2Model* model = nullptr;

    if (fileName && *fileName) {
        model = this->GetScene()->CreateModel(fileName, 1);
    }

    this->SetModel(model);

    if (model) {
        model->Release();
    }
}

// VERIFY: 75d88bb3 auto
// OFFSET: 0x0095F9F0
void CSimpleModel::SetCameraByIndex(uint32_t index) {
    if (!this->m_model || !this->m_model->IsLoaded(0, 0)) {
        this->m_pendingCameraIndex = index;
        return;
    }

    CM2Model* model = this->m_model;

    if (!model->WaitForLoad(nullptr) || this->m_model != model) {
        return;
    }

    M2Data* data = model->m_shared->m_data;

    if (index < data->m_cameras.m_count) {
        uint32_t chosen = index;

        // Camera 0 means the portrait camera (type 0). Stock models keep it at index 0, but a model
        // whose portrait camera sits elsewhere (the converted HD dwarf male) framed mid-body.
        if (index == 0 && data->m_cameraIndicesById.m_count > 0) {
            uint16_t portrait = data->m_cameraIndicesById[0];

            if (portrait != 0xFFFF && portrait < data->m_cameras.m_count) {
                chosen = portrait;
            }
        }

        // The converted HD dwarf male reuses the stock dwarf's portrait camera, which aims about 0.1
        // below its head (target 0.29 under the Helm attachment against 0.18-0.21 on the other races),
        // so a wide overlay portrait showed beard and chest. Raise it once; the camera is rebuilt from
        // this shared data every update.
        static const struct {
            const char* model;
            float dz;
        } kPortraitAdjust[] = { { "dwarfmale_hd.m2", 0.10f } };
        static std::set<const M2Data*> adjusted;

        for (const auto& entry : kPortraitAdjust) {
            if (model->m_shared->m_fileNameWithoutPath && !strcasecmp(model->m_shared->m_fileNameWithoutPath, entry.model) &&
                adjusted.insert(data).second) {
                data->m_cameras[chosen].m_positionBase.z += entry.dz;
                data->m_cameras[chosen].m_targetPositionBase.z += entry.dz;
            }
        }

        static const bool tracePortrait = [] {
            const char* env = std::getenv("FTA_TRACE_PORTRAIT");
            return env && env[0] == '1';
        }();

        if (tracePortrait) {
            fprintf(stderr, "FTA_TRACE_PORTRAIT: frame=%s loadedCallbackPending=%d\n", this->GetName() ? this->GetName() : "?",
                    model->m_loadedCallback != nullptr);
            FrameScript_TraceStack("setcamera");
            CAaBox box = model->GetBoundingBox();
            fprintf(stderr, "FTA_TRACE_PORTRAIT: SetCameraByIndex(%u) model=%s cameras=%u byId0=%d chosen=%u bbox=(%.2f %.2f %.2f)-(%.2f %.2f %.2f)\n", index,
                    model->m_shared->m_fileNameWithoutPath, data->m_cameras.m_count,
                    data->m_cameraIndicesById.m_count ? static_cast<int>(data->m_cameraIndicesById[0]) : -1, chosen,
                    box.b.x, box.b.y, box.b.z, box.t.x, box.t.y, box.t.z);

            // GetAttachmentPivot does not bounds-check, so look the attachment up here.
            for (uint32_t id : { 11u, 0u }) {
                if (id < data->m_attachmentIndicesById.m_count) {
                    uint16_t slot = data->m_attachmentIndicesById[id];

                    if (slot != 0xFFFF && slot < data->m_attachments.m_count) {
                        C3Vector pivot = data->m_attachments[slot].m_position;
                        fprintf(stderr, "FTA_TRACE_PORTRAIT:   attachment %u pivot=(%.2f %.2f %.2f)\n", id, pivot.x, pivot.y, pivot.z);
                    }
                }
            }

            for (uint32_t i = 0; i < data->m_cameras.m_count; i++) {
                C3Vector pos, target;
                pos = C3Vector();
                target = C3Vector();
                CCamera* candidate = static_cast<CCamera*>(model->GetCameraByIndex(i));

                if (candidate) {
                    DataMgrGetCoord(candidate, 7, &pos);
                    DataMgrGetCoord(candidate, 8, &target);
                }

                fprintf(stderr, "FTA_TRACE_PORTRAIT:   camera %u pos=(%.2f %.2f %.2f) tgt=(%.2f %.2f %.2f)\n", i, pos.x, pos.y, pos.z,
                        target.x, target.y, target.z);
            }
        }

        this->SetCamera(static_cast<CCamera*>(this->m_model->GetCameraByIndex(chosen)));
        return;
    }

    if (this->m_camera) {
        HandleClose(reinterpret_cast<HOBJECT>(this->m_camera));
    }

    this->m_camera = nullptr;
    this->m_pendingCameraIndex = 0xFFFFFFFF;
    this->m_pendingCameraId = 0xFFFFFFFF;
}

// VERIFY: 2982168f auto
// OFFSET: 0x0095FAA0
float CSimpleModel::GetWidth() {
    float width = this->CLayoutFrame::GetWidth();

    if (width == 0.0f && this->m_model && this->m_model->IsLoaded(0, 0)) {
        return this->m_bounds.t.x - this->m_bounds.b.x;
    }

    return width;
}

// VERIFY: f3d8262a auto
// OFFSET: 0x0095FAF0
float CSimpleModel::GetHeight() {
    float height = this->CLayoutFrame::GetHeight();

    if (height == 0.0f && this->m_model && this->m_model->IsLoaded(0, 0)) {
        return this->m_bounds.t.y - this->m_bounds.b.y;
    }

    return height;
}

// VERIFY: 554b25c2 manual
// OFFSET: 0x0095FB40
void CSimpleModel::UpdateAlpha() {
    this->CSimpleFrame::UpdateAlpha();

    CM2Model* model = this->m_model;

    if (model) {
        model->m_fadeAlpha = static_cast<uint8_t>(this->m_alpha * this->m_parentAlpha / 255) * 0.0039215689f;
    }
}

// VERIFY: ff61c16f auto
// OFFSET: 0x0095FBA0
void CSimpleModel::UpdateModel() {
    if (this->m_onUpdateModel.m_luaRef) {
        this->RunScript(this->m_onUpdateModel, 0, nullptr);
    }

    // The script may have cleared the model.
    if (!this->m_model) {
        return;
    }

    float height = NDCToDDCHeight(1.0f) * 1.6666666f;
    float layoutScale = this->m_layoutScale;

    C3Vector position;
    position.x = layoutScale * this->m_position.x;
    position.y = this->m_position.y * layoutScale;
    position.z = layoutScale * this->m_position.z;

    this->m_model->SetWorldTransform(position, this->m_facing, this->m_modelScale * this->m_layoutScale * height);
}

#if defined(WOWDECOMP_LINUX)
namespace {
// Each portrait is drawn into the top left corner of one shared target at twice its
// on-screen size, so scaling it down smooths its edges. The target caps that size.
constexpr uint32_t PortraitTargetSize = 512;
constexpr uint32_t PortraitMinSize = 64;
constexpr float PortraitSupersample = 2.0f;
constexpr uint32_t PortraitMaskSize = 256;
CTexture* s_livePortraitColor = nullptr;
CTexture* s_livePortraitMask = nullptr;

void UpdatePortraitMask(EGxTexCommand command, uint32_t, uint32_t, uint32_t,
                        uint32_t, void*, uint32_t& stride, const void*& texels) {
    if (command != GxTex_Latch) return;

    static const auto mask = [] {
        std::array<uint32_t, PortraitMaskSize * PortraitMaskSize> pixels{};
        constexpr float centre = PortraitMaskSize * 0.5f - 0.5f;
        // The mask is scaled down on screen and has no mipmaps, so its edge is
        // feathered over a few texels to stay smooth.
        constexpr float feather = 3.0f;
        constexpr float radius = centre - feather * 0.5f;
        for (uint32_t y = 0; y < PortraitMaskSize; ++y) {
            for (uint32_t x = 0; x < PortraitMaskSize; ++x) {
                float distance = std::hypot(x - centre, y - centre);
                float coverage = std::clamp((radius - distance) / feather + 0.5f, 0.0f, 1.0f);
                pixels[y * PortraitMaskSize + x] = 0x00FFFFFFu |
                    (static_cast<uint32_t>(std::lround(coverage * 255.0f)) << 24);
            }
        }
        return pixels;
    }();
    stride = PortraitMaskSize * sizeof(mask[0]);
    texels = mask.data();
}

// GxTexCreate rejects textures without an update function, even render targets.
void NoPortraitTexels(EGxTexCommand, uint32_t, uint32_t, uint32_t, uint32_t, void*,
                      uint32_t&, const void*&) {}
}

bool CSimpleModel::CircleClipSupported() {
    static const bool enabled = [] {
        const char* setting = std::getenv("WXL_PORTRAIT_3D");
        return !setting || std::strcmp(setting, "0") != 0;
    }();
    auto* device = g_theGxDevicePtr;
    return enabled && device && device->DeviceApi() == GxApi_D3d9Ex &&
        device->Caps().m_rttFormat[GxTex_Argb8888] && device->Caps().m_numTmus >= 2;
}

void CSimpleModel::ReleaseCircleClipTextures() {
    if (s_livePortraitColor) HandleClose(reinterpret_cast<HOBJECT>(s_livePortraitColor));
    if (s_livePortraitMask) HandleClose(reinterpret_cast<HOBJECT>(s_livePortraitMask));
    s_livePortraitColor = nullptr;
    s_livePortraitMask = nullptr;
}

void CSimpleModel::RenderCircleClipped(const CRect& rect) {
    if (!CircleClipSupported() || !this->m_camera || !this->IsDrawable() ||
        this->m_pendingCameraIndex != 0xFFFFFFFF || rect.minX >= rect.maxX || rect.minY >= rect.maxY) {
        return;
    }
    const uint8_t alpha = this->GetEffectiveAlpha();
    if (!alpha) return;

    // UI callbacks finish their composite immediately, so all PlayerModels
    // can share one color target, the backend's offscreen depth, and one mask.
    const CGxTexFlags colorFlags(GxTex_Linear, 0, 0, 0, 0, 1, 1);
    const CGxTexFlags maskFlags(GxTex_Linear, 0, 0, 0, 0, 0, 1);
    if (!s_livePortraitColor) {
        s_livePortraitColor = TextureCreate(PortraitTargetSize, PortraitTargetSize, GxTex_Argb8888,
            GxTex_Argb8888, colorFlags, nullptr, NoPortraitTexels, "LivePortraitColor", 0);
    }
    if (!s_livePortraitMask) {
        s_livePortraitMask = TextureCreate(PortraitMaskSize, PortraitMaskSize, GxTex_Argb8888,
            GxTex_Argb8888, maskFlags, nullptr, UpdatePortraitMask, "LivePortraitMask", 0);
    }
    if (!s_livePortraitColor || !s_livePortraitMask) return;
    CGxTex* color = TextureGetGxTex(s_livePortraitColor, 1, nullptr);
    CGxTex* mask = TextureGetGxTex(s_livePortraitMask, 1, nullptr);
    auto* device = g_theGxDevicePtr;
    if (!color || !mask) return;

    C44Matrix projection, view;
    GxXformProjection(projection);
    GxXformView(view);
    float minX, maxX, minY, maxY, minZ, maxZ;
    GxXformViewport(minX, maxX, minY, maxY, minZ, maxZ);

    // The size on screen, measured before the target changes what "window" means.
    CRect screen = rect;
    DDCToNDC(screen.minX, screen.minY, &screen.minX, &screen.minY);
    DDCToNDC(screen.maxX, screen.maxY, &screen.maxX, &screen.maxY);
    const CRect window = device->DeviceCurWindow();
    const float pixels = std::max((screen.maxX - screen.minX) * maxX * window.maxX,
                                  (screen.maxY - screen.minY) * maxY * window.maxY);
    const float wanted = std::clamp(std::ceil(pixels * PortraitSupersample),
        static_cast<float>(PortraitMinSize), static_cast<float>(PortraitTargetSize));
    // The share of the target this portrait uses, as a viewport and as texture coordinates.
    const float used = wanted / PortraitTargetSize;

    device->RsPush();
    if (!GxBindUiPortraitTarget(color, mask)) {
        device->RsPop();
        return;
    }
    GxRsSet(GxRs_ScissorTest, 0);
    // With a texture bound, viewport y counts down from the top of the texture.
    GxXformSetViewport(0.0f, used, 0.0f, used, 0.0f, 1.0f);
    GxSceneClear(GxBufferBit_Color | GxBufferBit_Depth, CImVector(16, 13, 12, 255));
    CameraSetupWorldProjection(this->m_camera, CRect{0.0f, 0.0f, 1.0f, 1.0f}, 0);
    C3Vector cameraPos;
    DataMgrGetCoord(this->m_camera, 7, &cameraPos);
    this->UpdateModel();
    this->GetScene()->Animate(cameraPos);
    this->GetScene()->Draw(M2PASS_0);
    this->GetScene()->Draw(M2PASS_1);
    device->RsPop();

    device->DeviceSetRenderTarget(GxBuffers_Color, nullptr, 0);
    GxXformSetViewport(minX, maxX, minY, maxY, minZ, maxZ);
    GxXformSetProjection(projection);
    GxXformSetView(view);
    CShaderEffect::UpdateProjMatrix();

    device->RsPush();
    GxRsSet(GxRs_VertexShader, nullptr);
    GxRsSet(GxRs_PixelShader, nullptr);
    GxRsSet(GxRs_Fog, 0);
    GxRsSet(GxRs_Lighting, 0);
    GxRsSet(GxRs_Culling, 0);
    GxRsSet(GxRs_ClipPlaneMask, 0);
    GxRsSet(GxRs_DepthTest, 0);
    GxRsSet(GxRs_DepthWrite, 0);
    GxRsSet(GxRs_ColorWrite, 15);
    GxRsSet(GxRs_BlendingMode, GxBlend_Alpha);
    GxRsSet(GxRs_AlphaRef, 0);
    GxRsSet(GxRs_Texture0, color);
    GxRsSet(GxRs_Texture1, mask);
    GxRsSet(GxRs_Texture2, nullptr);
    GxRsSet(GxRs_ColorOp0, GxTexOp_Mod);
    GxRsSet(GxRs_AlphaOp0, GxTexOp_PassThru);
    GxRsSet(GxRs_ColorOp1, GxTexOp_PassThru);
    GxRsSet(GxRs_AlphaOp1, GxTexOp_Mod);
    GxRsSet(GxRs_TexGen0, 0);
    GxRsSet(GxRs_TexGen1, 0);
    GxRsSet(GxRs_TextureCoord0, 0);
    GxRsSet(GxRs_TextureCoord1, 1);

    const C44Matrix identity;
    device->XformPushAndSet(GxXform_World, identity);
    const C3Vector vertices[] = {
        {rect.minX, rect.maxY, 0.0f}, {rect.minX, rect.minY, 0.0f},
        {rect.maxX, rect.maxY, 0.0f}, {rect.maxX, rect.minY, 0.0f},
    };
    const C2Vector colorUv[] = {{0.0f, 0.0f}, {0.0f, used}, {used, 0.0f}, {used, used}};
    static const C2Vector maskUv[] = {{0.0f, 0.0f}, {0.0f, 1.0f}, {1.0f, 0.0f}, {1.0f, 1.0f}};
    const CImVector tint(255, 255, 255, alpha);
    const CImVector colors[] = {tint, tint, tint, tint};
    static const uint16_t indices[] = {0, 1, 2, 3};
    GxPrimLockVertexPtrs(4, vertices, sizeof(vertices[0]), nullptr, 0, colors, sizeof(colors[0]),
                        nullptr, 0, colorUv, sizeof(colorUv[0]), maskUv, sizeof(maskUv[0]));
    GxDrawLockedElements(GxPrim_TriangleStrip, 4, indices);
    GxPrimUnlockVertexPtrs();
    GxXformPop(GxXform_World);
    device->RsPop();
}
#endif

// VERIFY: 722f8373 manual
// OFFSET: 0x0095FC30
void CSimpleModel::RenderModel(void* arg) {
    CSimpleModel* simpleModel = static_cast<CSimpleModel*>(arg);

    if (!simpleModel->m_model) {
        return;
    }

    CRect rect = { 0.0f, 0.0f, 0.0f, 0.0f };

    if (!simpleModel->GetRect(&rect)) {
        return;
    }

#if defined(WOWDECOMP_LINUX)
    if (simpleModel->m_clipCircle) {
        simpleModel->RenderCircleClipped(rect);
        return;
    }
#endif

    CGxDevice* device = g_theGxDevicePtr;
    C44Matrix projection;
    C44Matrix view;
    projection = device->m_projection;
    view = device->m_xforms[GxXform_View].m_mtx[device->m_xforms[GxXform_View].m_level];

    float minX;
    float maxX;
    float minY;
    float maxY;
    float minZ;
    float maxZ;
    GxXformViewport(minX, maxX, minY, maxY, minZ, maxZ);

    CCamera* camera = simpleModel->m_camera;
    C3Vector cameraPos(0.0f, 0.0f, 0.0f);
    C3Vector cameraTarget;

    if (camera) {
        DataMgrGetCoord(camera, 7, &cameraPos);
        DataMgrGetCoord(camera, 8, &cameraTarget);
        CameraSetupWorldProjection(camera, rect, 0);
#if defined(WOWDECOMP_LINUX)
        if (simpleModel->m_wxlPreviewGeneration == NativePreviewGeneration()) {
            C44Matrix preview = device->m_projection;
            ApplyNativePreview(preview, simpleModel->m_wxlPreviewView);
            device->XformSetProjection(preview);
        }
#endif
    } else {
        C2Vector offset;
        offset.x = rect.minX;
        offset.y = rect.minY;
        CameraSetupScreenProjection(rect, offset, 0.0f, 1);
    }

    DDCToNDC(rect.minX, rect.minY, &rect.minX, &rect.minY);
    DDCToNDC(rect.maxX, rect.maxY, &rect.maxX, &rect.maxY);

    rect.minX = rect.minX >= 1.0f ? 1.0f : (rect.minX <= 0.0f ? 0.0f : rect.minX);
    rect.maxX = rect.maxX >= 1.0f ? 1.0f : (rect.maxX <= 0.0f ? 0.0f : rect.maxX);
    rect.minY = rect.minY >= 1.0f ? 1.0f : (rect.minY <= 0.0f ? 0.0f : rect.minY);
    rect.maxY = rect.maxY >= 1.0f ? 1.0f : (rect.maxY <= 0.0f ? 0.0f : rect.maxY);

    if (fabs(rect.minX - rect.maxX) < 0.00000023841858f || fabs(rect.minY - rect.maxY) < 0.00000023841858f) {
        g_theGxDevicePtr->XformSetProjection(projection);
        g_theGxDevicePtr->XformSetView(view);
        GxXformSetViewport(minX, maxX, minY, maxY, minZ, maxZ);
        return;
    }

    GxXformSetViewport(rect.minX * maxX, rect.maxX * maxX, rect.minY * maxY, rect.maxY * maxY, 0.0f, 1.0f);

    CImVector clearColor;
    clearColor.b = 0x00;
    clearColor.g = 0x00;
    clearColor.r = 0x00;
    clearColor.a = 0xFF;
    GxSceneClear(GxBufferBit_Depth, clearColor);

    CShaderEffect::UpdateProjMatrix();
    simpleModel->UpdateModel();
#if defined(WOWDECOMP_LINUX)
    if (simpleModel->m_model) {
        simpleModel->m_model->m_wxlEquipmentPreviewOwner = simpleModel->m_wxlEquipmentPreview &&
            simpleModel->m_wxlEquipmentGeneration == NativeEquipmentPreviewGeneration();
        simpleModel->m_model->m_wxlEquipmentPreviewGeneration = simpleModel->m_wxlEquipmentGeneration;
    }
#endif

    if (simpleModel->m_pendingCameraIndex == 0xFFFFFFFF) {
        simpleModel->GetScene()->Animate(cameraPos);
        simpleModel->GetScene()->Draw(M2PASS_0);
        simpleModel->GetScene()->Draw(M2PASS_1);
    }

    g_theGxDevicePtr->XformSetProjection(projection);
    g_theGxDevicePtr->XformSetView(view);
    GxXformSetViewport(minX, maxX, minY, maxY, minZ, maxZ);
    CShaderEffect::UpdateProjMatrix();
}

// VERIFY: ae8cc858 auto
// OFFSET: 0x00960070
void CSimpleModel::LightingCallback(CM2Model* model, CM2Lighting* lighting, void* arg) {
    CSimpleModel* simpleModel = static_cast<CSimpleModel*>(arg);

    if (simpleModel->m_flags & CSimpleModel::MODEL_FOGGED) {
        lighting->SetFog(C3Vector(simpleModel->m_fogColor), simpleModel->m_fogNear, simpleModel->m_fogFar);
    }

    if (simpleModel->m_light.m_visible) {
        lighting->AddLight(&simpleModel->m_light);
    }
}

// VERIFY: 45e34e76 manual
// OFFSET: 0x009600E0
void CSimpleModel::SetModel(CM2Model* model) {
    if (model) {
        model->m_refCount++;
    }

    this->ReleaseFrameModel();
    this->m_model = model;

    if (model) {
        model->m_fadeAlpha = static_cast<uint8_t>(this->m_alpha * this->m_parentAlpha / 255) * 0.0039215689f;
        this->m_model->SetSequenceCallback(reinterpret_cast<void*>(&AnimFinishedCallback), reinterpret_cast<uintptr_t>(this));
        this->m_model->m_lightingCallback = &CSimpleModel::LightingCallback;
        this->m_model->m_lightingArg = this;
        this->m_model->SetLoadedCallback(&CSimpleModel::ModelLoaded, this);
    }

    this->NotifyDrawLayerChanged(DRAWLAYER_ARTWORK);
}

// VERIFY: b15a7a55 auto
// OFFSET: 0x00960190
void CSimpleModel::OnModelLoaded(CM2Model* model) {
    model->SetAnimating(1);
    model->m_scene->Animate(C3Vector());

    if (this->m_pendingCameraIndex != 0xFFFFFFFF) {
        this->SetCameraByIndex(this->m_pendingCameraIndex);
    } else if (this->m_pendingCameraId != 0xFFFFFFFF) {
        this->SetCameraByID(this->m_pendingCameraId);
    }

    this->m_bounds = model->GetBoundingBox();
    this->Resize(0);
}

Profiler::Id CSimpleModel::RenderCallbackProfile() const {
    return Profiler::UiCallbackModel;
}

// VERIFY: 268cc7ee auto
// OFFSET: 0x00960240
void CSimpleModel::OnFrameRender(CRenderBatch* batch, uint32_t layer) {
    this->CSimpleFrame::OnFrameRender(batch, layer);

    if (this->m_model && layer == 2) {
        batch->QueueCallback(&CSimpleModel::RenderModel, this, this->RenderCallbackProfile());
    }
}

// VERIFY: 3e188ae3 manual
// OFFSET: 0x00960280
void CSimpleModel::OnLayerUpdate(float elapsedSec) {
    this->CSimpleFrame::OnLayerUpdate(elapsedSec);

    if (this->m_model && this->m_isVisible && this->m_pendingCameraIndex == 0xFFFFFFFF) {
        this->m_model->SetAnimating(1);

        CM2Model* model = this->m_model;

        if (model->m_attachParent) {
            model->m_fFlags |= 0x80;
        } else {
            model->m_fFlags |= 0x8;
        }

        if (model->m_attachParent) {
            model->m_fFlags |= 0x20000;
        } else {
            model->m_fFlags |= 0x10000;
        }
    }

    if (!this->m_scene) {
        this->m_scene = M2CreateScene();
    }

    this->m_scene->AdvanceTime(FloatToInt64(elapsedSec * 1000.0f));
}

// VERIFY: d7661726 manual
// OFFSET: 0x00960320
void CSimpleModel::ReplaceTexture(uint32_t type, const char* fileName) {
    if (this->m_model) {
        CStatus status;
        CTexture* texture = TextureCreate(fileName, CGxTexFlags(GxTex_LinearMipNearest, 0, 0, 0, 0, 0, 1), &status, 2);
        SysMsgAdd(&status);
        this->m_model->ReplaceTexture(type, texture);
        HandleClose(reinterpret_cast<HOBJECT>(texture));
    }
}

// VERIFY: 06d1129f auto
// OFFSET: 0x00542F80
void CSimpleModel::SetPosition(const C3Vector& position) {
    this->m_position = position;
}
