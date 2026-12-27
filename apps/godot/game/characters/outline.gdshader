shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The drawn line around a character: the same shape a little bigger and inside out. In folds it gets thinner.
#include "res://game/light.gdshaderinc"
const float WIDTH = 0.011;
const vec3 INK = vec3(0.02416, 0.01444, 0.02956);

void vertex() { VERTEX += NORMAL * WIDTH * (1.0 - fract(CUSTOM0.w + 0.01) / 0.9); }
void fragment() { ALBEDO = screen(mix(INK, haze_color, smoothstep(haze_near, haze_far, -VERTEX.z))); }
