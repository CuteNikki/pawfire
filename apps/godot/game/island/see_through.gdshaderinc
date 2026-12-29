// Leaves out what's between the camera and the player, for them to see themselves in the woods: `seeThrough` of scatter.ts.
// `SEE_THROUGH(closest, wider)` in `fragment()` does it up to `closest` metres in front of them. Drawn lines need to clear a
// little `wider`, or they are all that's left at the edge. Usually that's 0.5 and 0, and 0.15 and 0.06 for lines. What players
// can stand on only does it further away, or they'd lose the floor around them: 1 and 0, and 1 and 0.02 for lines.
// Branches that the camera is in would still be all over the picture around that hole: all of such a plant goes, see
// game/island/out_of_branches.gd.
// It costs a lot on phones, so only what may be in the way gets a material with it: see game/island/giving_way.gd.

// Where the player's eyes are, seen from the camera, in metres: to the left, down and ahead
global uniform vec3 sight;

float hidden_at(vec3 seen_at, float closest, float wider) {
	float ahead = seen_at.z;
	// Wide enough for the player and what's around them
	float aside = length(seen_at.xy / max(ahead, 0.01) - sight.xy / max(sight.z, 0.01));
	// Holes in a surface show the line around its other side, in metres, which has to be gone by then
	float behind = wider > 0.0 ? 0.6 : 0.0;
	float hidden = (1.0 - smoothstep(0.2 + wider, 0.26 + wider, aside)) * smoothstep(closest, closest * 2.2, sight.z - ahead + behind);
	hidden = max(hidden, 1.0 - smoothstep(1.0 + wider * 5.0, 1.2 + wider * 5.0, length(seen_at) - behind));
	return wider > 0.0 ? min(hidden * 2.0, 1.0) : hidden;
}
// With a soft edge of ever fewer dots
float dots_at(vec2 at) { return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))); }
#define SEE_THROUGH(closest, wider) if (!IN_SHADOW_PASS && hidden_at(-VERTEX, closest, wider) > dots_at(FRAGCOORD.xy)) discard
