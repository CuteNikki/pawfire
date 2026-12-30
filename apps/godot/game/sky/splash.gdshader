shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, depth_draw_never, skip_vertex_transform;
// A little ring where a drop lands. Its place is that of the copy, whose first column says how wide it gets, and when it began.
#include "res://game/sky/colors.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"

global uniform vec3 daylight;
uniform float time;
// In seconds
uniform float takes = 0.38;

varying flat vec3 tone;
varying vec2 corner;
varying flat float part;

void vertex() {
	corner = VERTEX.xz;
	part = (time - MODEL_MATRIX[0].y) / takes;
	vec3 at = MODEL_MATRIX[3].xyz + VERTEX * MODEL_MATRIX[0].x;
	POSITION = part < 1.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
	tone = unlit(screen(mix(daylight + lamplight_in_water(MODEL_MATRIX[3].xyz), vec3(1.0), 0.15)));
}

void fragment() {
	float away = length(corner);
	float edge = 0.25 + part * 0.7;
	ALBEDO = tone;
	ALPHA = smoothstep(edge - 0.22, edge - 0.08, away) * (1.0 - smoothstep(edge - 0.02, edge + 0.05, away)) * (1.0 - part) * 0.9;
}
