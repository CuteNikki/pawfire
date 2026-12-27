shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The glow in the air around a lantern or a torch, on a sheet that faces the camera
#include "res://game/sky/colors.gdshaderinc"
global uniform float haze_near;
global uniform float haze_far;
const vec3 GLOW = vec3(1.0, 0.61569, 0.25882);
const float BRIGHT = 0.34;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float out_by = length(UV - 0.5) * 2.0;
	float shows = out_by < 0.35 ? mix(1.0, 0.38, out_by / 0.35) : 0.38 * max(0.0, 1.0 - (out_by - 0.35) / 0.65);
	ALBEDO = unlit(GLOW);
	ALPHA = shows * BRIGHT * (1.0 - smoothstep(haze_near, haze_far, -VERTEX.z));
}
