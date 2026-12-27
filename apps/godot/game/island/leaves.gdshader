shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Ferns and reeds, lit like the ground they stand on
#define LAMBERT
#define SWAY
#define GIVE_WAY
#define SAME_BEHIND
#define SEASONAL
#define GROWING
#define FROSTED
#define FADING
#include "res://game/island/plant.gdshaderinc"
