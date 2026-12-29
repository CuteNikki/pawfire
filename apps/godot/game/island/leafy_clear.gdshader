shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Trees with leaves that may be between the camera and the player
#define SWAY
#define TREE
#define SHED
#define SEASONAL
#define SAME_BEHIND
#define SNOWY
#define CLEAR
#define BOTH_SIDES_CAST
#include "res://game/island/plant.gdshaderinc"
