shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, blend_add, depth_draw_never, skip_vertex_transform;
// Little lights at night. Where a copy is says where it lives, its first number when it blinks, and the next one how far it drifts.
#include "res://game/sky/colors.gdshaderinc"

global uniform float haze_near;
global uniform float haze_far;
// Where someone is, for them to go around: the closest four spots of `Rustle`
global uniform mat4 pushes_a;
uniform float time;
uniform float strength;

// How big their glow is, in metres
const float SIZE = 0.2;
const vec3 GLOW = vec3(0.95, 1.0, 0.45);
// How much room everyone has around them, and where their middle is above their feet, in metres
const float ROOM = 0.6;
const float MIDDLE = 0.5;

varying vec2 corner;
varying flat vec3 light;

void vertex() {
	float beat = MODEL_MATRIX[0].x;
	// Lights up slowly, and is out for a while in between
	float glow = smoothstep(0.1, 0.9, sin(time * 1.1 + beat * 7.0)) * strength;
	float t = time * 0.35 + beat;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(sin(t) + sin(t * 1.7), sin(t * 1.3) * 0.45, cos(t * 0.9) + cos(t * 2.1)) * 0.55 * MODEL_MATRIX[1].x;
	for (int i = 0; i < 4; i++) {
		if (pushes_a[i].w < 0.5) continue;
		vec3 away = at - pushes_a[i].xyz - vec3(0.0, MIDDLE, 0.0);
		float far = max(length(away), 0.001);
		at += away / far * max(0.0, ROOM - far);
	}
	vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
	// It gets lost in the haze instead of taking on its color
	light = GLOW * glow * (1.0 - smoothstep(haze_near, haze_far, -seen.z));
	corner = VERTEX.xy * 2.0;
	seen.xy += VERTEX.xy * SIZE;
	POSITION = glow > 0.0 ? PROJECTION_MATRIX * seen : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float away = length(corner);
	ALBEDO = unlit(screen(light * (smoothstep(0.24, 0.12, away) + pow(max(0.0, 1.0 - away), 2.2) * 0.45)));
}
