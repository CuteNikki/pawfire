shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, depth_draw_never, skip_vertex_transform;
// Puffs of dust as round spots that face the camera. The columns of a copy's place say how it began, as particles.gd writes them:
// how fast it goes, then when it began, how long it lasts and how big it is. They are as far in front as if they were balls, or the
// ground would cut them off in a straight line.
#define LAMBERT
#define ONE_ROUND
#define IN_THE_AIR
#include "res://game/light.gdshaderinc"

uniform float time;
const float SLOWS = 4.5;
const float THICK = 0.75;

varying vec2 corner;

void vertex() {
	vec3 when = MODEL_MATRIX[1].xyz;
	float age = time - when.x;
	float part = age / when.y;
	corner = VERTEX.xy * 2.0;
	in_air = 1.0;
	stays_green = green_of(COLOR.rgb);
	if (part < 0.0 || part >= 1.0) POSITION = vec4(0.0, 0.0, 2.0, 1.0);
	else {
		vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - exp(-SLOWS * age)) / SLOWS;
		// Out quickly, and then slowly less and less
		float size = when.z * min(1.0, 0.4 + part * 4.0) * (1.0 - part * part);
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(corner * size, 0.0);
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
		vec4 front = PROJECTION_MATRIX * vec4(VERTEX + vec3(0.0, 0.0, size), 1.0);
		POSITION.z = front.z / front.w * POSITION.w;
	}
	NORMAL = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
}

void fragment() {
	BEGIN;
	NORMAL = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	paint = COLOR.rgb;
	ALPHA = THICK * smoothstep(1.0, 0.9, length(corner));
}

void light() { LIGHT_UP; }
