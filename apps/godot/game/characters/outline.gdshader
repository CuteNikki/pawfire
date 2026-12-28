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
// A body and the lower part of an arm have none of those bumps. Closer, or the line of the one is gone in pieces where the other one
// is right behind it. An arm goes on as part of the body up at its shoulder, and from its elbow on it's often right in front of a head or
// a chest, where the line has to be nearer than what's behind it. Not at cuffs, which stand off: theirs would cover the paw.
const int BODY = 0;
const int ARM = 1;
const int CLOTHES = 6;
const int SLEEVES = 7;
const float BODY_BEHIND = 0.012;
const float ARM_BEHIND = -0.045;
const float SLEEVE_BEHIND = -0.03;
const float CUFF_BEHIND = -0.004;
const vec2 ARM_FROM = vec2(-0.05, -0.11);
const vec2 SLEEVES_FROM = vec2(-0.03, -0.08);
const vec2 CUFFS_FROM = vec2(-0.09, -0.12);
const vec2 BODY_FROM = vec2(0.2, 0.26);
const vec2 TAIL_UNTIL = vec2(-0.2, -0.15);
const vec2 STRAPS = vec2(0.085, 0.115);
const float HAT_BEHIND = 0.045;

void vertex() {
	int piece = int(CUSTOM0.w + 0.01) / 8;
	if (piece == NECKWEAR) VERTEX += end_blown(VERTEX, CUSTOM1.xyz, MODEL_MATRIX);
	// A shoulder is a fold only while it's in the body, where its line is hidden anyway, and not once it's lifted out of it
	float fold = piece == ARM ? 0.0 : fract(CUSTOM0.w + 0.01) / 0.9;
	VERTEX += NORMAL * WIDTH * (1.0 - fold);
	float behind = piece == HAT ? HAT_BEHIND : (piece == HEAD ? HEAD_BEHIND : BEHIND);
	if (piece == ARM) behind = mix(BEHIND, ARM_BEHIND, smoothstep(ARM_FROM.x, ARM_FROM.y, CUSTOM1.y));
	if (piece == SLEEVES) behind = mix(mix(BEHIND, SLEEVE_BEHIND, smoothstep(SLEEVES_FROM.x, SLEEVES_FROM.y, CUSTOM1.y)), CUFF_BEHIND, smoothstep(CUFFS_FROM.x, CUFFS_FROM.y, CUSTOM1.y));
	if (piece == BODY || piece == CLOTHES) {
		float is_side = piece == BODY ? 1.0 : smoothstep(STRAPS.x, STRAPS.y, abs(CUSTOM1.x));
		behind = mix(BEHIND, BODY_BEHIND, smoothstep(BODY_FROM.x, BODY_FROM.y, CUSTOM1.y) * smoothstep(TAIL_UNTIL.x, TAIL_UNTIL.y, CUSTOM1.z) * is_side);
	}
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
