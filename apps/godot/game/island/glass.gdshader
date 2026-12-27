shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The glass around the lamp of a lighthouse
#include "res://game/island/glowing.gdshaderinc"

void fragment() {
	ALBEDO = unlit(vec3(1.0, 0.94118, 0.76863));
	ALPHA = 0.45 * left_in_haze(-VERTEX.z);
}
