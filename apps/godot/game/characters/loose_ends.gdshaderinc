// The loose ends of what's worn around the neck, and the cloth of skirts, coats and capes, in the wind and with the steps. Both the character and the line around it need this, or they'd part.
#include "res://game/sky/wind.gdshaderinc"
global uniform float air_time;
// How much of the wind gets to this one, from 0 to 1: see `Animal.in_wind`
instance uniform float in_wind : instance_index(0) = 1.0;

// How all of that hangs right now: how far the hem swings aside and ahead, how far it's turned against the
// rest, and how much wider it is, in metres and radians. See `cloth.gd`.
instance uniform vec4 hem : instance_index(1);
// How much of it lies on the legs of someone who sits, from 0 to 1, how far ahead the left and the right leg are, from -1 to 1, and
// how easily this kind of cloth moves, from 0 to 1
instance uniform vec4 legs : instance_index(2);
// How far ahead its front is where it begins to hang and at the hem, and how far to the side its sides are at both, in metres
instance uniform vec4 cloth_around : instance_index(3);
// Where cloth that can lie in a lap begins to hang, as a plane that faces up: the x and z of its way up, how high that is now, and how
// high it is on someone who stands. All 0 without such cloth.
instance uniform vec4 waist : instance_index(6);
// How much further out what's on the back is than on bare fur, on the chest and behind, and what's around the neck, in metres. On the
// chest it's less than 0 for a cape whose clasp stays below a bow.
instance uniform vec3 back_out : instance_index(4);
// How the chest is turned against the whole character, as the x, y and z of a quaternion, and how much a cape lies on it, from 0 to 1
instance uniform vec4 back_turned : instance_index(5);
// Where the arms of someone with a cape are: their shoulders and how thick those arms are, their elbows and their paws. All 0 without one.
instance uniform vec4 left_shoulder : instance_index(7);
instance uniform vec3 left_elbow : instance_index(8);
instance uniform vec3 left_paw : instance_index(9);
instance uniform vec4 right_shoulder : instance_index(10);
instance uniform vec3 right_elbow : instance_index(11);
instance uniform vec3 right_paw : instance_index(12);
// The middle of a short tail below a cape, and how thick it is. All 0 for a long one, which gets out of the way by itself.
instance uniform vec4 short_tail : instance_index(13);
// How far the legs have moved from how they were made, from 0 to 1: see `outline.gdshaderinc`
instance uniform float legs_moved : instance_index(14);

// Where an end begins below the knot, and where it's all loose
const float KNOT = 0.44;
const float LOOSE = 0.27;
// How far it's blown aside and lifted off the chest for each 8 m/s, and the most of both, in metres
const float ENDS_ASIDE = 0.05;
const float ENDS_LIFTED = 0.045;
const float ENDS_MOST = 0.1;
// How high above the ground they lie, in metres, and how much they spread out there
const float ENDS_LIE = 0.012;
const float ENDS_SPREAD = 0.7;
// How much of what a hem does the ends do
const float ENDS_SWING = 0.7;
// Whoever lies down is this far from where they'd be standing, and has the ground in the way
const float STANDS = 0.25;
const float LIES = 0.45;

// How much closer to the camera than it is something is drawn that hangs down from the neck, in metres, for what lies under it not to
// cut into its line. Up at the head it's where it is.
const float HANGS_NEARER = 0.045;
const float HANGS_FROM = 0.44;
const float HANGS_TO = 0.475;

float hangs_nearer(vec3 rest) { return HANGS_NEARER * (1.0 - smoothstep(HANGS_FROM, HANGS_TO, rest.y)); }

vec3 turned_with_back(vec3 way) {
	return way + 2.0 * cross(back_turned.xyz, cross(back_turned.xyz, way) + sqrt(max(1.0 - dot(back_turned.xyz, back_turned.xyz), 0.0)) * way);
}

// How far from the middle of the neck begins what's in front of all clothes anyway, loops, knots and ends, and from where on none of it
// is moved in or out
const float NECK_FREE = 0.16;
const vec2 NECK_KEPT = vec2(0.185, 0.24);

// How far something around the neck is moved, for clothes to be all below or all above it
vec3 on_neck(vec3 rest) {
	float around = length(rest.xz);
	return turned_with_back(vec3(rest.x, 0.0, rest.z) / max(around, 0.01)) * back_out.z * (1.0 - smoothstep(NECK_FREE, back_out.z < 0.0 ? NECK_KEPT.x : NECK_KEPT.y, around));
}

// How far a corner is moved, by where it is, where it was before it was bent, and where the character is. Only ever away from the chest.
vec3 end_blown(vec3 vertex, vec3 rest, mat4 model) {
	float hangs = smoothstep(KNOT, LOOSE, rest.y) * smoothstep(0.08, 0.13, rest.z);
	if (hangs <= 0.0) return vec3(0.0);
	// Below someone on all fours it lies on the ground
	float in_ground = max(ENDS_LIE - vertex.y, 0.0) * hangs;
	float loose = hangs * (1.0 - smoothstep(STANDS, LIES, distance(vertex, rest)));
	if (loose <= 0.0) return vec3(0.0, in_ground, in_ground * ENDS_SPREAD);
	vec2 at = model[3].xz;
	float blow = blows_at(at, air_time) * in_wind;
	vec3 seen = normalize(transpose(mat3(model)) * vec3(WIND_WAY.x, 0.0, WIND_WAY.y)) * blow;
	// Everyone's at another moment, by where they are
	float flutter = sin(air_time * fits(11.0) - rest.y * 22.0 + at.x * 1.7 + at.y) + 0.5 * sin(air_time * fits(17.0) + rest.x * 25.0 + at.y * 2.3);
	float aside = seen.x * ENDS_ASIDE * (1.0 + 0.3 * flutter);
	float lifted = (abs(seen.x) * 0.5 + max(seen.z, 0.0)) * ENDS_LIFTED * (1.2 + 0.5 * flutter);
	aside += (hem.x + rest.z * hem.z) * ENDS_SWING;
	// Those of someone who runs lie on the chest, and still lift in a jump: so what swings back isn't taken off
	lifted += (max(hem.w, 0.0) + max(hem.y, 0.0)) * ENDS_SWING;
	return vec3(clamp(aside, -ENDS_MOST, ENDS_MOST), min(lifted, ENDS_MOST) * 0.4, clamp(lifted, 0.0, ENDS_MOST)) * loose + vec3(0.0, in_ground, in_ground * ENDS_SPREAD);
}

// How far a wind of 8 m/s moves the loosest hem, in metres, and how much it flutters
const float CLOTH_BLOWN = 0.07;
const float CLOTH_FLUTTERS = 0.4;
// The body is in the way of what swings inward
const float CLOTH_INWARD = 0.25;
// How much higher up a hem is for each metre that it's further out
const float CLOTH_RISES = 0.45;
// How far a leg that's all the way ahead or back pushes the hem, and lifts it, in metres
const vec2 CLOTH_KICKED = vec2(0.13, 0.05);
// In the lap of someone who sits it goes up over the feet, bends there and hangs down over the toes: where that is, seen from the side
// as how far ahead and how high, where the hem ends up, and how much of the way there the bend takes.
const vec2 LAP_BEND = vec2(0.205, 0.285);
const vec2 LAP_HEM = vec2(0.232, 0.19);
const vec2 LAP_SHARES = vec2(0.3, 0.62);
// It's where it is at the waist, sinks in between the legs, and falls to the ground beside them
const float LAP_BEGINS = 0.25;
// A leg that's raised higher than straight ahead lifts it: by this much for each radian more
const float LAP_RISES = 0.12;
const float LAP_SINKS = 0.03;
const float LAP_THICK = 0.06;
// Around the legs it has to be wider, and at its sides just as much as in front
const float LAP_WIDER = 0.045;
const vec2 LAP_WIDENS = vec2(-0.08, 0.04);
const vec2 LAP_SIDES = vec2(0.08, 0.17);
const float BETWEEN_LEGS = 0.09;
const vec2 BESIDE_LEGS = vec2(0.17, 0.25);
const vec2 LAP_FRONT = vec2(0.0, 0.1);
// It lies on the ground instead of in it, and spreads out there by as much
const float CLOTH_LIES = 0.014;
const float CLOTH_SPREADS = 0.7;

// How far a corner of cloth is moved, where `down` is how far it is on the way to the hem, and `moves` how easily it does, both from 0 to 1
vec3 cloth_moved(vec3 vertex, vec3 rest, float down, float moves, mat4 model) {
	if (down <= 0.0) return vec3(0.0);
	float loose = pow(down, 1.4) * moves * (1.0 - smoothstep(STANDS, LIES, distance(vertex, rest))) * (1.0 - legs.x);
	vec2 out_there = rest.xz / max(length(rest.xz), 0.01);
	vec2 at = model[3].xz;
	vec3 blown = transpose(mat3(model)) * vec3(WIND_WAY.x, 0.0, WIND_WAY.y);
	float blow = blows_at(at, air_time) * in_wind;
	// Waves run around the hem, higher ones the more it moves. Everyone's at another moment, by where they are.
	float around = atan(rest.x, rest.z);
	float wave = sin(around * 5.0 + air_time * fits(7.0) + at.x * 1.7 + at.y) * 0.6 + sin(around * 3.0 - air_time * fits(4.3) + at.y * 2.3) * 0.4;
	vec2 aside = hem.xy + normalize(blown.xz) * blow * CLOTH_BLOWN;
	aside += out_there * (hem.w + wave * length(aside) * CLOTH_FLUTTERS) + vec2(rest.z, -rest.x) * hem.z;
	aside -= out_there * min(dot(aside, out_there), 0.0) * (1.0 - CLOTH_INWARD);
	vec3 by = vec3(aside.x, max(dot(aside, out_there), 0.0) * CLOTH_RISES, aside.y) * loose;
	float leg = mix(legs.z, legs.y, smoothstep(-0.12, 0.12, rest.x));
	float kick = max(min(leg, 1.0) * out_there.y, 0.0) * down * (1.0 - legs.x);
	by += vec3(0.0, CLOTH_KICKED.y, CLOTH_KICKED.x * sign(out_there.y)) * kick;
	if (legs.x > 0.0) {
		// How far it is above the cloth itself, for buttons and hems to stay on it
		vec2 around_there = mix(cloth_around.xz, cloth_around.yw, down);
		float across = rest.x / max(around_there.y, 0.01);
		float above = clamp(rest.z - around_there.x * sqrt(max(1.0 - across * across, 0.0)), -LAP_THICK, LAP_THICK);
		float bends = smoothstep(LAP_SHARES.x, LAP_SHARES.y, down);
		vec2 to = mix(vec2(mix(cloth_around.x, LAP_BEND.x, min(down / LAP_SHARES.x, 1.0)), LAP_BEND.y), LAP_HEM, bends * bends * (down - LAP_SHARES.x) / (1.0 - LAP_SHARES.x));
		to += normalize(vec2(bends, 1.0 - bends * 0.8)) * above;
		to.y += max(leg - 1.0, 0.0) * LAP_RISES * min(down / LAP_SHARES.x, 1.0);
		to.y -= LAP_SINKS * (1.0 - smoothstep(0.0, BETWEEN_LEGS, abs(rest.x)));
		float lies = smoothstep(0.0, LAP_BEGINS, down) * legs.x;
		float front = smoothstep(LAP_FRONT.x, LAP_FRONT.y, rest.z) * lies;
		by.zy += (to - vertex.zy) * front * (1.0 - smoothstep(BESIDE_LEGS.x, BESIDE_LEGS.y, abs(rest.x)));
		by.x += sign(rest.x) * smoothstep(LAP_SIDES.x, LAP_SIDES.y, abs(rest.x)) * smoothstep(LAP_WIDENS.x, LAP_WIDENS.y, rest.z) * LAP_WIDER * lies;
		float sunk = max(CLOTH_LIES - vertex.y - by.y, 0.0) * legs.x;
		by += vec3(out_there.x * CLOTH_SPREADS, 1.0, out_there.y * CLOTH_SPREADS) * sunk;
	}
	return by;
}

// Feet of someone who sits are higher up than the waist of what they wear, and in the fold where that rises over them they'd come
// through. So whatever is below the waist of someone who stands stays below it, where cloth hides it: from how much of a lap on, and how
// far below. Tails are behind, and soles nearly keep their shape.
const float GIVES_WAY = 0.12;
const float BELOW_WAIST = 0.012;
const float TAILS = -0.1;
const vec2 SOLES = vec2(-0.005, 0.03);

vec3 below_lap(vec3 vertex, vec3 rest) {
	// What's above the waist is the belly
	if (legs.x <= 0.0 || rest.y >= waist.w || rest.z < TAILS) return vec3(0.0);
	vec3 up = vec3(waist.x, sqrt(1.0 - dot(waist.xy, waist.xy)), waist.y);
	float over = max(dot(vertex, up) - waist.z + BELOW_WAIST, 0.0) * smoothstep(SOLES.x, SOLES.y, rest.y);
	return -up * over * min(legs.x / GIVES_WAY, 1.0);
}

// What's on the back lies on the clothes below it, whatever those are: this far away from the middle of the chest
const vec3 BACK_MIDDLE = vec3(0.0, 0.38, 0.0);
const float BACK_BEHIND = 0.1;
// Between which heights the collar of a cape begins
const vec2 COLLAR = vec2(0.45, 0.475);
// How far to the side the clasp of a cape ends that stays below a bow, and from where on its collar is moved out
const vec2 CLASP = vec2(0.05, 0.1);
// On someone who lies down a cape falls onto the back: this far around the middle, and by how much of the way there
const float CAPE_LIES = 0.197;
const float CAPE_FLAT = 0.85;
// A cape hangs behind the arms and a short tail, whatever those do: it goes back from them, and a little aside the further aside it is, and rises with that.
// It's laid over an arm like a tent, this many times as wide as it's thick, and only so far below its collar.
const float CAPE_ASIDE = 1.2;
const float CAPE_RISES = 0.3;
const float TENT = 1.3;
const vec2 CAPE_FREE = vec2(0.03, 0.2);
// Its outside stays this far out of its inside, and by a share of how far it's laid over an arm, or that would come through it
const vec2 CAPE_THICK = vec2(0.014, 0.2);
const float CAPE_OUTSIDE = 0.3;

// How far a spot has to go in a direction to be behind one half of an arm, which is so thick, or less than 0 where it is already
float behind_half(vec3 at, vec3 way, vec3 from, vec3 to, float thick) {
	vec3 there = at - from;
	vec3 along = to - from;
	float deep = dot(there, way);
	float longer = dot(along, way);
	vec3 aside = there - way * deep;
	vec3 along_aside = along - way * longer;
	float wide = 2.0 * thick * TENT;
	// The spot of it that's furthest out from here
	float share = clamp((longer * wide * 0.5 + dot(aside, along_aside)) / max(dot(along_aside, along_aside), 1e-6), 0.0, 1.0);
	vec3 off = aside - along_aside * share;
	return longer * share - deep + thick - dot(off, off) / wide;
}

vec3 behind_arms(vec3 at, vec3 facing, float down, vec3 way) {
	float far = max(
		max(behind_half(at, way, left_shoulder.xyz, left_elbow, left_shoulder.w), behind_half(at, way, left_elbow, left_paw, left_shoulder.w)),
		max(behind_half(at, way, right_shoulder.xyz, right_elbow, right_shoulder.w), behind_half(at, way, right_elbow, right_paw, right_shoulder.w)));
	if (short_tail.w > 0.0) far = max(far, behind_half(at, way, short_tail.xyz, short_tail.xyz, short_tail.w));
	far += (CAPE_THICK.x + CAPE_THICK.y * max(far, 0.0)) * smoothstep(-CAPE_OUTSIDE, CAPE_OUTSIDE, dot(facing, way));
	far = max(far, 0.0) * smoothstep(CAPE_FREE.x, CAPE_FREE.y, down);
	return way * far + vec3(0.0, far * CAPE_RISES, 0.0);
}

// A cape hangs as loosely as cloth can
vec3 on_back(vec3 vertex, vec3 facing, vec3 rest, float down, mat4 model) {
	vec3 out_there = normalize(rest - BACK_MIDDLE);
	float behind = smoothstep(0.0, BACK_BEHIND, -rest.z);
	// What isn't moved out in front has something tied over its collar, which stays below that all around
	if (back_out.x == 0.0) behind *= 1.0 - smoothstep(COLLAR.x, COLLAR.y, rest.y);
	float chest = back_out.x < 0.0 ? -back_out.x * smoothstep(CLASP.x, CLASP.y, abs(rest.x)) : back_out.x;
	vec3 by = out_there * mix(chest, back_out.y, behind);
	if (down > 0.0) {
		float around = length(rest.xz);
		by.xz -= rest.xz / max(around, 0.01) * max(around - CAPE_LIES, 0.0) * CAPE_FLAT * back_turned.w;
	}
	vec3 moved = turned_with_back(by) + cloth_moved(vertex, rest, down, 1.0, model);
	if (down > 0.0 && left_shoulder.w > 0.0) moved += behind_arms(vertex + moved, facing, down, turned_with_back(normalize(vec3(rest.x * CAPE_ASIDE, 0.0, -1.0))));
	return moved;
}
