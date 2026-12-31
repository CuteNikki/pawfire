shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The light that falls out of pumpkins on the ground in front of them, like that of a candle. UV is how far to the side and ahead
// a corner is, up to 1.
#include "res://game/island/glowing.gdshaderinc"
global uniform float dark;
// How much of it is left while what it comes from fades, from 0 to 1
uniform float left = 1.0;

void fragment() {
	float far = length(UV);
	float bright = dark * (0.2 + 0.02 * sin(air_time * 4.3) + 0.015 * sin(air_time * 10.3));
	float light = pow(max(0.0, 1.0 - far), 1.5) * smoothstep(0.1, 1.0, UV.y / max(far, 1e-3));
	ALBEDO = unlit(screen(vec3(1.0, 0.36, 0.06) * light * bright * left) * left_in_haze(-VERTEX.z));
}
