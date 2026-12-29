shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Bushes that may be between the camera and the player
#define SWAY
#define GIVE_WAY
#define SEASONAL
#define SAME_BEHIND
#define SNOWY
#define FADING
#define CLEAR
#define BOTH_SIDES_CAST
#include "res://game/island/plant.gdshaderinc"
