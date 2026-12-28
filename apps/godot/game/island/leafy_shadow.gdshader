shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Only for their shadows. Bare branches cast the shadow of bare branches.
#define SWAY
#define TREE
#define SHED
#define BOTH_SIDES_CAST
#include "res://game/island/plant.gdshaderinc"
