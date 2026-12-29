shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// Drops of water in the air, darker along with the day
#include "res://game/island/water.gdshaderinc"
const vec3 WET = vec3(0.73791, 0.92158, 0.90466);
void fragment() { ALBEDO = over_all(WET * daylight, -VERTEX.z); }
