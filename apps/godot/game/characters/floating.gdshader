shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 color : source_color;
instance uniform float covers = 1.0;
void fragment() {
	ALBEDO = color;
	ALPHA = covers;
}
