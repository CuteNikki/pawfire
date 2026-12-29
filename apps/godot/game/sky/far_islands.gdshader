shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
// Other islands along the horizon, too far away for more than their outline, with a haze of their own (sky.ts)
#include "res://game/sky/colors.gdshaderinc"

// Turns the haze they were painted with into that of now
uniform vec3 color;
uniform float opacity;
varying vec4 paint;

void vertex() {
	paint = CUSTOM0;
	// However close they're drawn, the far end of the island may be in front of them
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = POSITION.w * mix(CLIP_SPACE_FAR, 1.0, 0.000005);
}

void fragment() {
	ALBEDO = unlit(screen(paint.rgb * color));
	ALPHA = paint.a * opacity;
}
