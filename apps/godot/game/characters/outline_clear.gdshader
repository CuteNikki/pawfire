shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The drawn line around a character that the camera is about to be in: see game/characters/outline.gdshaderinc
#define CLEAR
#include "res://game/characters/outline.gdshaderinc"
