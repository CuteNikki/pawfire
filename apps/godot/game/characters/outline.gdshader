shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The drawn line around a character: the same shape a little bigger and inside out. In folds it gets thinner.
#include "res://game/light.gdshaderinc"
#include "res://game/characters/loose_ends.gdshaderinc"
// Whether there are any lines: 1 or 0, as in the settings
global uniform float lines;
const float WIDTH = 0.011;
const vec3 INK = vec3(0.02416, 0.01444, 0.02956);

// How far behind its shape it is, in metres: the line around every little bump would show as a slit otherwise
const float BEHIND = 0.025;
// Hats have the biggest bumps, and what's around the neck is drawn closer instead
const int HEAD = 2;
const int NECKWEAR = 3;
const int HAT = 5;
// One that lies so close to the head that its line would sink into it
const int CLOSE_HAT = 9;
const float HEAD_BEHIND = 0.045;
const float HAT_BEHIND = 0.045;

void vertex() {
	int piece = int(CUSTOM0.w + 0.01) / 8;
	if (piece == NECKWEAR) VERTEX += end_blown(VERTEX, CUSTOM1.xyz, MODEL_MATRIX);
	VERTEX += NORMAL * WIDTH * (1.0 - fract(CUSTOM0.w + 0.01) / 0.9);
	float behind = piece == HAT ? HAT_BEHIND : (piece == HEAD ? HEAD_BEHIND : BEHIND);
	// Not below it, where that would be in the ground it stands or lies on
	behind *= smoothstep(-0.8, -0.3, normalize(mat3(MODEL_MATRIX) * NORMAL).y);
	if (piece == CLOSE_HAT) behind = 0.0;
	if (piece == NECKWEAR) behind = -hangs_nearer(CUSTOM1.xyz);
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 further = PROJECTION_MATRIX * (seen - vec4(0.0, 0.0, behind, 0.0));
	POSITION = PROJECTION_MATRIX * seen;
	POSITION.z = further.z / further.w * POSITION.w;
	if (lines == 0.0) POSITION = vec4(0.0);
}
void fragment() { ALBEDO = screen(mix(INK, haze_color, smoothstep(haze_near, haze_far, -VERTEX.z))); }
