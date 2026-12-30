// What rain and snow have in common: a box around the player that repeats, where each drop or flake has its own place, and roofs
// that keep them out. The rest of the numbers are from precipitation.gd.
#include "res://game/sky/colors.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"

global uniform vec3 daylight;

uniform vec3 box = vec3(24.0, 13.0, 24.0);
uniform vec3 center;
uniform vec3 fallen;
uniform vec3 velocity;
const int ROOFS = 6;
uniform int roof_count = 0;
// Where they are and how they are turned, half as wide and as deep as they are with how high they are in the middle and at their
// edges, and whether they go down to the sides, to the front, or all around
uniform vec4 roofs[ROOFS];
uniform vec4 sizes[ROOFS];
uniform float falls[ROOFS];

varying float shows;

vec3 fall(vec3 seat, vec3 extra) { return center + mod(seat * box + fallen + extra - center, box) - box * 0.5; }

bool is_dry(vec3 at) {
	if (at.y < 0.0) return true;
	for (int i = 0; i < roof_count; i++) {
		vec2 away = at.xz - roofs[i].xz;
		float s = sin(roofs[i].w);
		float c = cos(roofs[i].w);
		vec2 part = abs(vec2(away.x * c - away.y * s, away.x * s + away.y * c)) / sizes[i].xy;
		float edge = falls[i] > 1.5 ? length(part) : max(part.x, part.y);
		if (edge > 1.0) continue;
		float down = falls[i] > 1.5 ? edge : (falls[i] > 0.5 ? part.y : part.x);
		if (at.y - roofs[i].y < mix(sizes[i].z, sizes[i].w, down)) return true;
	}
	return false;
}

// Thin at the edges of the box, so nobody sees where it ends
float edge(vec3 at) { return 1.0 - smoothstep(0.32, 0.5, length((at - center).xz) / box.x); }
