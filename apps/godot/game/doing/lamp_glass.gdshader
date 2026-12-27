shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The glass of a lantern, over the flame in it
#include "res://game/sky/colors.gdshaderinc"
global uniform vec3 haze_color;
global uniform float haze_near;
global uniform float haze_far;
const vec3 GLASS = vec3(1.0, 0.81176, 0.43922);

void fragment() {
	ALBEDO = unlit(mix(GLASS, screen(haze_color), smoothstep(haze_near, haze_far, -VERTEX.z)));
	ALPHA = 0.42;
}
