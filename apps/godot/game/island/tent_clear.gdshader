shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// Tents that may be between the camera and the player: see game/island/thing.gdshaderinc
#define CLOTH
#define CLEAR
#include "res://game/island/thing.gdshaderinc"
