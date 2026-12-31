shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
// Other islands along the horizon, too far away for more than their outline, with a haze of their own (sky.ts)
#include "res://game/sky/colors.gdshaderinc"

global uniform float haze_far;

// From this share of the way to where nothing can be seen anymore, everything is behind them: a bit closer than they seem to stand
const float BEHIND = 0.8;

// Turns the haze they were painted with into that of now
uniform vec3 color;
uniform float opacity;
varying vec4 paint;

void vertex() {
	paint = CUSTOM0;
	// However close they're drawn, the far end of the island may be in front of them. What the haze hides isn't, such as the
	// bottom of the sea, or it would cut them off.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec4 gone = PROJECTION_MATRIX * vec4(0.0, 0.0, -haze_far * BEHIND, 1.0);
	POSITION.z = POSITION.w * gone.z / gone.w;
}

void fragment() {
	ALBEDO = unlit(screen(paint.rgb * color));
	ALPHA = paint.a * opacity;
}
