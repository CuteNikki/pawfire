shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// Drops of water in the air, darker along with the day, and bright next to a fire
#include "res://game/island/water.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"
const vec3 WET = vec3(0.73791, 0.92158, 0.90466);
varying flat vec3 wet;
void vertex() { wet = WET * (daylight + lamplight_in_water(MODEL_MATRIX[3].xyz)); }
void fragment() { ALBEDO = over_all(wet, -VERTEX.z); }
