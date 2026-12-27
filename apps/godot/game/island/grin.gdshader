shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The face of the grinning tree, which lies on its bark and shines
#include "res://game/island/glowing.gdshaderinc"
uniform sampler2D face : filter_linear_mipmap;

void fragment() {
	vec4 there = texture(face, UV);
	ALBEDO = unlit(there.rgb);
	ALPHA = there.a * left_in_haze(-VERTEX.z);
}
