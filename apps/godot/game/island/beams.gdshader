shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The two beams of a lighthouse, softer towards their sides and their end. They turn by themselves.
#include "res://game/island/glowing.gdshaderinc"
global uniform float dark;

const float LONG = 34.0;
const float BRIGHT = 0.05;
// How long they take to go around once, in seconds
const float TURNS = 14.0;

varying float along;
varying vec3 facing;

void vertex() {
	along = length(VERTEX.xz) / LONG;
	float turn = air_time / TURNS * 6.2831853;
	mat3 turned = mat3(vec3(cos(turn), 0.0, -sin(turn)), vec3(0.0, 1.0, 0.0), vec3(sin(turn), 0.0, cos(turn)));
	facing = (MODELVIEW_MATRIX * vec4(turned * NORMAL, 0.0)).xyz;
	VERTEX = dark > 0.0 ? turned * VERTEX : vec3(0.0);
}

void fragment() {
	float soft = pow(abs(dot(normalize(facing), normalize(VERTEX))), 1.6);
	ALBEDO = unlit(screen(vec3(1.0, 0.9, 0.62) * soft * pow(max(1.0 - along, 0.0), 1.7) * dark * BRIGHT) * left_in_haze(-VERTEX.z));
}
