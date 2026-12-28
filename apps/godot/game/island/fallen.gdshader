shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Leaves on the ground in fall
#define LAMBERT
#define FROM_ABOVE
#define GROWING
#define FADING
#define BURIED
#include "res://game/island/plant.gdshaderinc"
