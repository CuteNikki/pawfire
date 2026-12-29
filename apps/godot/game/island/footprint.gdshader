shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, blend_mix, depth_draw_never;
// Paw prints, which fade by themselves: footprints.ts of Pawfire. INSTANCE_CUSTOM has when one was made, how long it lasts, and
// how well it shows. Lit like the ground, whichever way it's turned.
#define LAMBERT
#define ONE_ROUND
#include "res://game/light.gdshaderinc"
uniform float time;
// The share of its time that a print takes to fade
const float FADING = 0.45;
varying float shows;

void vertex() {
	float age = (time - INSTANCE_CUSTOM.x) / INSTANCE_CUSTOM.y;
	shows = INSTANCE_CUSTOM.z * (1.0 - smoothstep(1.0 - FADING, 1.0, age));
	// Nothing left to draw
	if (age >= 1.0) VERTEX = vec3(0.0);
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00003 * 0.5 * (1.0 - CLIP_SPACE_FAR) * POSITION.w;
}

void fragment() {
	BEGIN;
	paint = COLOR.rgb;
	ALPHA = shows;
}

void light() { LIGHT_UP; }
