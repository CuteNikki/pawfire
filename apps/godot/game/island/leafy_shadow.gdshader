shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Only for their shadows. Bare branches cast the shadow of bare branches.
#define SHED
#include "res://game/island/plant.gdshaderinc"
