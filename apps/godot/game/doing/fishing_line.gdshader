shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// A fishing line from one spot to another: see `Angler._hang_line`. Its mesh is one long along x. The first axis of its place goes from
// one end to the other, and the second one is how far it hangs down in the middle. Both of its sides are worked out on the
// screen, for it to never get thinner than a pixel and to flicker.
#include "res://game/sky/colors.gdshaderinc"
global uniform vec3 daylight;
global uniform vec3 haze_color;
global uniform float haze_near;
global uniform float haze_far;
const vec3 STRING = vec3(0.90466, 0.86316, 0.77582);
const float THICK = 0.0045;
// How far over the water it stays, in metres
const float DRY = 0.01;

vec3 hangs(float part, mat4 place) {
	vec3 from = place[3].xyz;
	vec3 to = from + place[0].xyz;
	vec3 at = mix(from, to, part);
	at.y = max(min(from.y, max(to.y, DRY)), at.y - place[1].y * 4.0 * part * (1.0 - part));
	return at;
}

void vertex() {
	vec3 at = (VIEW_MATRIX * vec4(hangs(VERTEX.x, MODEL_MATRIX), 1.0)).xyz;
	vec3 before = (VIEW_MATRIX * vec4(hangs(VERTEX.x - 0.04, MODEL_MATRIX), 1.0)).xyz;
	vec3 after = (VIEW_MATRIX * vec4(hangs(VERTEX.x + 0.04, MODEL_MATRIX), 1.0)).xyz;
	float pixel = -at.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 side = cross(after - before, at);
	VERTEX = at + side / max(length(side), 1e-6) * VERTEX.y * max(THICK, pixel * 0.5);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() { ALBEDO = unlit(mix(screen(STRING * daylight), screen(haze_color), smoothstep(haze_near, haze_far, -VERTEX.z))); }
