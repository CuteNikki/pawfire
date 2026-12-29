shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The drawn line around a character: the same shape a little bigger and inside out. In folds it gets thinner.
//
// The far side of a shape lies behind its edge, often inside of what it touches, a paw's in a coat or a strap's in fur, and its line
// would be gone there or torn. So it's all brought forward to where the edge is: by how round it is there (CUSTOM2.x, the largest ball
// in it that touches its surface at that spot), it never gets in front of its own near side. Knitted ribs are the exception, or each would have a line.
#include "res://game/light.gdshaderinc"
#include "res://game/characters/loose_ends.gdshaderinc"
// Whether there are any lines: 1 or 0, as in the settings
global uniform float lines;
const float WIDTH = 0.011;
// Of a bell, which is so small that the usual one would be a thick ring around it
const float BELL_WIDTH = 0.0045;
// And it would be a thicker one the closer it comes
const float BELL_NEARER = 0.002;
const vec3 INK = vec3(0.02416, 0.01444, 0.02956);
// What 1 stands for in CUSTOM2.x, in metres
const float ROUNDEST = 0.05;
// How much closer to the camera than the edge it is, in metres and at most as a share of how round it is: for the line to be whole
// where something else touches it, or even sinks into it a little
const float NEARER = 0.022;
const float NEARER_SHARE = 0.4;
// The near side isn't drawn, but where lines get thinner quickly some of its small triangles turn over, and would be splinters of ink. So
// it's behind what it's the line of: by this much more where it faces the camera, in metres.
const float NEAR_SIDE_BEHIND = 0.12;
// What's around the neck has folds that lie close to each other: its line only comes this share of the way forward, and no further
const float NECKWEAR_SHARE = 0.6;
const int BODY = 0;
const int HEAD = 2;
const int NECKWEAR = 3;
const int BELL = 4;
const int HAT = 5;
const int CLOTHES = 6;
const int SLEEVES = 7;
const int BACK = 10;
// How thin a line gets in a fold is worked out for legs that hang straight down. With those that swing or spread, the folds between them
// and below the body are open, so they have a whole line: up to this height, and not where the tail lies on the body, further back than that.
const vec2 LEGS_BELOW = vec2(0.38, 0.44);
const vec2 TAIL_BEHIND = vec2(0.12, 0.16);
// And a sole is flat: seen through a foot that points away, its line would come through that if it were brought forward like the round
// edge next to it. This much is left of that, up to so far above the ground, and by how much it faces away.
const float SOLE_ROUND = 0.3;
const vec2 SOLE_UP_TO = vec2(0.012, 0.04);
const vec2 SOLE_AWAY = vec2(0.4, 0.75);
// Strips of ink along where cloth ends on something (`rim` in Pawfire's sewing.ts) are wholly in a fold. They're a little behind it, or
// they'd come through its edge as teeth.
const float STRIP_FROM = 0.95;
const float STRIP_BEHIND = 0.0015;
// Except from further away, where shapes are rough: as much of this as CUSTOM2.z says
const float ROUGH_STRIPS_NEARER = 0.014;
// Those of hats follow a plain head, and some have more where their ears begin
const float HAT_STRIP_NEARER = 0.02;
// Lines that would be thinner than this share of the usual width are gone instead of a hair
const vec2 HAIR = vec2(0.15, 0.4);
const float FOLDS_BEHIND = 0.012;
// The inside of a skirt that lies in a lap is further behind, as that's bent: it would come through the outside from further away
const float LAP_BEHIND = 0.06;
// And its outside is hardly round anymore where it bends: by how much less
const float LAP_FLAT = 0.8;
// What faced away before it was bent may face the camera now, and its line would lie on it as a patch: so it's this much further back
const float LAP_LOWER = 0.05;
// Knitted ones, but not their lower edges: ribs of sweaters, and of hats, where CUSTOM2.y is 1
const float RIBS_BEHIND = 0.045;
// Wool on a head has a line around all of it, and none between its lumps
const float WOOL_BEHIND = 0.15;
// Sleeves widen towards the shoulder, so of one that points at the camera hardly any far side is left to be a line, only strokes of it
// next to the cuff. They have one where nothing is close behind them, and the paw has its own.
const float SLEEVES_BEHIND = 0.1;

void vertex() {
	int piece = int(CUSTOM0.w + 0.01) / 8;
	if (piece == NECKWEAR) VERTEX += on_neck(CUSTOM1.xyz) + end_blown(VERTEX, CUSTOM1.xyz, MODEL_MATRIX);
	else if (piece == CLOTHES) VERTEX += cloth_moved(VERTEX, CUSTOM1.xyz, CUSTOM2.w, legs.w, MODEL_MATRIX);
	else if (piece == BODY) VERTEX += below_lap(VERTEX, CUSTOM1.xyz);
	else if (piece == BACK) VERTEX += on_back(VERTEX, NORMAL, CUSTOM1.xyz, CUSTOM2.w, MODEL_MATRIX);
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 to_eye = PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0, 0.0, 1.0) : normalize(-seen.xyz);
	vec3 out_of_it = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	float faces = dot(out_of_it, to_eye);
	float round_there = CUSTOM2.x * ROUNDEST;
	// How much of a lap this lies in
	float lap = piece == CLOTHES && CUSTOM2.w > 0.0 ? legs.x : 0.0;
	round_there *= 1.0 - LAP_FLAT * lap;
	float fold = fract(CUSTOM0.w + 0.01) / 0.9;
	if (piece == BODY) {
		fold *= 1.0 - legs_moved * (1.0 - smoothstep(LEGS_BELOW.x, LEGS_BELOW.y, CUSTOM1.y)) * (1.0 - smoothstep(TAIL_BEHIND.x, TAIL_BEHIND.y, -CUSTOM1.z));
		round_there *= 1.0 - (1.0 - SOLE_ROUND) * legs_moved * (1.0 - smoothstep(SOLE_UP_TO.x, SOLE_UP_TO.y, CUSTOM1.y)) * smoothstep(SOLE_AWAY.x, SOLE_AWAY.y, -faces);
	}
	float nearer = min(NEARER, round_there * NEARER_SHARE);
	if (piece == BELL) nearer = BELL_NEARER;
	if (piece == NECKWEAR) {
		round_there *= NECKWEAR_SHARE;
		// As if it were a little higher up, or what's far behind would come through where that begins
		nearer = hangs_nearer(CUSTOM1.xyz + vec3(0.0, 0.012, 0.0));
	}
	float is_there = smoothstep(HAIR.x, HAIR.y, 1.0 - fold);
	float thick = (1.0 - fold) * is_there;
	vec3 outwards = (out_of_it - to_eye * faces) * (piece == BELL ? BELL_WIDTH : WIDTH) * thick;
	float forward = nearer - faces * round_there - max(faces, 0.0) * NEAR_SIDE_BEHIND;
	forward = mix(-FOLDS_BEHIND - LAP_BEHIND * lap, forward, is_there);
	forward -= LAP_LOWER * lap;
	if (piece == SLEEVES) forward = -SLEEVES_BEHIND;
	else forward = mix(forward, piece == HEAD ? -WOOL_BEHIND : -RIBS_BEHIND, CUSTOM2.y);
	if (fold > STRIP_FROM) forward = piece == HAT ? HAT_STRIP_NEARER : CUSTOM2.z * ROUGH_STRIPS_NEARER - STRIP_BEHIND;
	// All of that is for someone in full size. Those who only just come or are about to leave are smaller, and so is their line.
	seen.xyz += (outwards + to_eye * forward) * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * seen;
	if (lines == 0.0) POSITION = vec4(0.0);
}
void fragment() { ALBEDO = AS_ON_SCREEN(screen(mix(INK, haze_color, smoothstep(haze_near, haze_far, -VERTEX.z)))); }
