#pragma once
namespace wxl::grass::environment { struct Values; }
namespace Liquid {class CMaterialSettings;}
// Returns true only when native fog may be replaced for this world frame.
bool WxlBeginVisualWorld(bool underwater,const float* target=nullptr);
void WxlCaptureVisualCamera();
#if defined(WOWDECOMP_LINUX)
namespace wxl::atmosphere { struct PlayerLantern; struct CorpseLightList; struct SpellLightList; }
const wxl::atmosphere::PlayerLantern& WxlFrameLantern();
const wxl::atmosphere::CorpseLightList& WxlFrameCorpseLights();
float WxlSurfaceWetness();
bool WxlTerrainShadows();
float WxlFootprintStrength();
const float* WxlSurfaceCloud();
const wxl::atmosphere::SpellLightList& WxlFrameSpellLights();
#endif
void WxlFinishVisualWorld();
#if defined(WOWDECOMP_LINUX)
// SMAA, bloom, sharpening and colour grading on the finished world (WxlWorldImage). Begin runs before the world is
// drawn; ordinaryWorld means no underwater, drunk, death or other special screen effect. It returns true when
// enhanced bloom stands in for the stock glow this frame.
bool WxlBeginWorldImage(bool ordinaryWorld);
void WxlApplyWorldImage();
#endif
// Draws the glare and the fog once the liquid pass is done, then fits the stock fog
// the see-through M2 batches use (TransparentFog). No-op unless it can run this frame.
void WxlBeginTransparentFog();
// True when WxlBeginTransparentFog already drew this frame's glare.
bool WxlGlareDrawn();
void WxlBeginModernWater();
void WxlTagModernWater(const Liquid::CMaterialSettings* settings);
void WxlEndModernWater();
void WxlReleaseModernVisuals();
#if defined(WOWDECOMP_LINUX)
void WxlBeginSoftParticles();
void WxlEndSoftParticles();
const char* WxlSoftParticleStatus();
void WxlSetAtmosphereOptions(const wxl::grass::environment::Values& values);
bool WxlAtmosphereSupported();
// Floating unit names are drawn from each model's draw callback, inside the scene, so the night composite and
// its halo would read them. While night effects are on they are queued here and drawn after the composite.
class PLAYERNAMEDESC;
bool WxlDeferPlayerName(PLAYERNAMEDESC* desc);
void WxlDrawDeferredPlayerNames();
const char* WxlAtmosphereStatus();
#endif
