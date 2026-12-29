shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Pines that may be between the camera and the player
#define SWAY
#define TREE
#define SNOW_CAPPED
#define CLEAR
#define POINTED
#define BOTH_SIDES_CAST
#include "res://game/island/plant.gdshaderinc"
