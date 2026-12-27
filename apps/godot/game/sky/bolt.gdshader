shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lightning between the clouds and the sea, which fades to both sides (sky.ts)
#include "res://game/sky/colors.gdshaderinc"
uniform float opacity;
const vec3 COLOR_OF_IT = vec3(0.913725, 0.921569, 1.0);

void fragment() {
	ALBEDO = unlit(COLOR_OF_IT);
	ALPHA = COLOR.a * opacity;
}
