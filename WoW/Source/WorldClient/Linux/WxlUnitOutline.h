#ifndef WOW_SOURCE_WORLDCLIENT_LINUX_WXLUNITOUTLINE_H
#define WOW_SOURCE_WORLDCLIENT_LINUX_WXLUNITOUTLINE_H

// Native port of the supplied wxl-unit-outline (reaction-coloured silhouette outline, facing chevrons and the
// frontal-cone/ring danger guide on the target and mouseover units). The facing and outline options come from the
// control bridge and the combat-readability bridge, and everything is off until one of them asks for it.

// Installs the per-frame hook once startup has finished; does nothing under Safe graphics. The renderer is built
// and model batches are watched only while something is switched on.
void WxlUnitOutlineInstall();
// Leaving a world drops the masks and target list.
void WxlUnitOutlineWorldLeave();

#endif
