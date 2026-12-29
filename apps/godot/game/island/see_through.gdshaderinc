// Leaves out what's between the camera and the player, for them to see themselves in the woods: `seeThrough` of scatter.ts.
// `SEE_THROUGH(closest, wider)` in `fragment()` does it up to `closest` metres in front of them. Drawn lines need to clear a
// little `wider`, or they are all that's left at the edge. Usually that's 0.5 and 0, and 0.15 and 0.06 for lines. What players
// can stand on only does it further away, or they'd lose the floor around them: 1 and 0, and 1 and 0.02 for lines.
// Branches that the camera is in would still be all over the picture around that hole: all of such a plant goes, see
// game/island/out_of_branches.gd.
// What's `POINTED`, as pines are, has a hole that goes on up to its tip. Round treetops would be torn apart by that.
// It costs a lot on phones, so only what may be in the way gets a material with it: see game/island/giving_way.gd.

// Where the player's eyes are, seen from the camera, in metres: to the left, down and ahead
global uniform vec3 sight;
// How much less what's above them counts there, for the hole to be as much higher
const float UP_TO_TIP = 0.3;

float hidden_at(vec3 seen_at, float closest, float wider) {
	float ahead = seen_at.z;
	// Wide enough for the player and what's around them
	vec2 off = seen_at.xy / max(ahead, 0.01) - sight.xy / max(sight.z, 0.01);
#ifdef POINTED
	// Its tip would be left in the sky above the hole
	if (off.y < 0.0) off.y *= UP_TO_TIP;
#endif
	float aside = length(off);
	// Holes in a surface show the line around its other side, in metres, which has to be gone by then
	float behind = wider > 0.0 ? 0.6 : 0.0;
	float hidden = (1.0 - smoothstep(0.2 + wider, 0.26 + wider, aside)) * smoothstep(closest, closest * 2.2, sight.z - ahead + behind);
	hidden = max(hidden, 1.0 - smoothstep(1.0 + wider * 5.0, 1.2 + wider * 5.0, length(seen_at) - behind));
	return wider > 0.0 ? min(hidden * 2.0, 1.0) : hidden;
}
// What's right in front of a face goes as well, however close, such as a post, but only there: what's beside someone stays, up to so
// many metres from the middle of their face. Lines need to go first.
const vec2 FACE = vec2(0.42, 0.58);
const vec2 IN_FRONT = vec2(0.12, 0.05);
// Only what's above this, seen from the eyes, in metres, is nothing that players stand on: upright sides from the first one on, and
// all of it from the second. The eyes of those who lie down are 0.42 above the floor, and bridges go up from there.
const vec2 STANDS_ON = vec2(-0.32, -0.22);
const float UPRIGHT = 0.6;
// `high` is where it is, seen from the eyes, and `faces` how far up it faces
float in_face(vec3 seen_at, float wider, float high, float faces) {
	float ahead = seen_at.z;
	float aside = (length(seen_at.xy / max(ahead, 0.01) - sight.xy / max(sight.z, 0.01)) - wider) * sight.z;
	float from_there = wider > 0.0 ? IN_FRONT.y : IN_FRONT.x;
	float from = abs(faces) < UPRIGHT ? STANDS_ON.x : STANDS_ON.y;
	return (1.0 - smoothstep(FACE.x, FACE.y, aside)) * smoothstep(from_there, from_there * 2.2, sight.z - ahead) * smoothstep(from, from + 0.1, high);
}

// With a soft edge of ever fewer dots
float dots_at(vec2 at) { return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))); }
#define SEE_THROUGH(closest, wider) if (!IN_SHADOW_PASS && hidden_at(-VERTEX, closest, wider) > dots_at(FRAGCOORD.xy)) discard
// The same for what may be right in front of a face. `at` is where it is in the world.
#define SEE_THROUGH_AT(closest, wider, at) if (!IN_SHADOW_PASS && max(hidden_at(-VERTEX, closest, wider), in_face(-VERTEX, wider, (at).y - (INV_VIEW_MATRIX * vec4(-sight, 1.0)).y, dot(NORMAL, VIEW_MATRIX[1].xyz))) > dots_at(FRAGCOORD.xy)) discard
