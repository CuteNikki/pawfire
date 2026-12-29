// Everything that grows on an island or lies around there: what shaders of three.js were changed by in scatter.ts, seasons.ts,
// settled.ts and crowd.ts of Pawfire. Each kind of plant defines which of it there is:
// - SWAY: moves in the wind, more the higher up. - TREE: bends further in it than what is small, and its leaves flutter. - GIVE_WAY: leans aside for whoever walks through. - GROWING: how big it gets in
// each season. - SHED: loses its leaves in winter. - SEASONAL: its greens change. - FADING: gets smaller far away.
// - BURIED: gone once a blizzard has covered everything.
// - SNOWY, SNOW_ROUNDED, SNOW_CAPPED or FROSTED: what snow does to it. - CLEAR: nobody can hide behind it. - POINTED: up to its tip. - SAME_BEHIND: lit the same from
// behind, as leaves would be dark there. - FROM_ABOVE: lit like the ground, whichever way it's turned. - BOTH_SIDES_CAST: also the
// sides in the light cast shadows, which would be stripes on those themselves, if they weren't moved away from the sun for it.
#define PLANTS
#include "res://game/light.gdshaderinc"
#include "res://game/island/settled.gdshaderinc"
#ifdef CLEAR
#include "res://game/island/see_through.gdshaderinc"
#endif
#ifdef SWAY
#include "res://game/sky/wind.gdshaderinc"
#endif

#ifdef BURIED
global uniform float snow_blown;
#endif
// Seconds, for the wind
global uniform float air_time;
// How much of each season it is: spring, summer, fall and winter as x, y, z and w, together always 1
global uniform vec4 season;
// What pushes plants aside: spots, and how far
global uniform mat4 pushes_a;
global uniform mat4 pushes_b;
global uniform mat4 pushes_c;
const int PUSHES = 10;
// How far away from the camera plants give way at most, in metres
const float GIVES_WAY = 20.0;
// Copies start to shrink at this share of how far away they can be seen
const float FADES = 0.8;
const vec2 RANK = vec2(1.618, 7.236);
// In metres
const float OFF_ITSELF = 0.2;
const vec3 BRIGHTNESS = vec3(0.2126, 0.7152, 0.0722);

uniform vec3 color = vec3(1.0);
uniform float sways = 0.0;
#ifdef SWAY
// It rocks by itself, leans the way the wind blows, and rocks harder in it: each times `sways`
const float ROCKS = 0.85;
#ifdef TREE
const float LEANS = 5.5;
const float ROCKS_MORE = 1.8;
#else
const float LEANS = 2.9;
const float ROCKS_MORE = 0.9;
#endif
// Leaves flutter this far, in metres of a plant that isn't scaled, from this far around the trunk on
const float FLUTTERS = 0.035;
const vec2 TRUNK = vec2(0.25, 0.8);
#endif
// How far it leans, and how high and wide it is, in metres
uniform float gives = 0.0;
uniform float size = 1.0;
uniform vec4 sizes = vec4(1.0);
uniform float far = 1000.0;
uniform float thins = 1.0;
uniform float steep = 0.5;
uniform float frost = 0.0;
uniform float closest = 0.5;
#ifdef CLEAR
// How much of all of it is gone as the camera is in it, from 0 to 1: see game/island/out_of_branches.gd
varying flat float gone;
#endif
#ifdef SEASONAL
// What greens become: up to four colors for each season, times how bright they get, and with how much of it there is. Each plant
// gets one of the first so many.
uniform vec4 tints[16];
uniform vec4 tint_counts = vec4(1.0);
#endif

varying vec3 own;
varying float cap;
// Where snow lies: by where a corner is without any wind, or its edge would crawl over a branch that sways
#if defined(SWAY) && (defined(SNOWY) || defined(SNOW_ROUNDED) || defined(SNOW_CAPPED))
#define SNOW_SWAYS
varying vec3 rests_at;
#define SNOW_AT rests_at
#else
#define SNOW_AT stands_at
#endif

vec2 push_of(vec3 root, float reach) {
	vec2 give = vec2(0.0);
	for (int i = 0; i < PUSHES; i++) {
		vec4 push = i < 4 ? pushes_a[i] : (i < 8 ? pushes_b[i - 4] : pushes_c[i - 8]);
		vec2 away = root.xz - push.xz;
		float gap = length(away);
		// Not from high above it
		float near = (1.0 - smoothstep(0.1, reach, gap)) * (1.0 - smoothstep(0.5, 1.1, push.y - root.y));
		// Players push it aside, and what's more or less than that shakes it, each plant in its own direction
		float shake = push.w > 0.72 ? push.w - 1.0 : push.w;
		give += (away / max(gap, 0.12) * push.w + vec2(cos(root.x * 7.0), sin(root.z * 7.0)) * shake) * near;
	}
	return give;
}

#ifdef SEASONAL
vec3 in_season(vec3 before, vec3 root) {
	float lot = fract(root.x * 7.13 + root.z * 3.71);
	float green = smoothstep(0.01, 0.06, before.g - before.r);
	float bright = dot(before, BRIGHTNESS);
	for (int i = 0; i < 4; i++) {
		vec4 tint = tints[i * 4 + int(min(lot * tint_counts[i], tint_counts[i] - 1.0))];
		before = mix(before, tint.rgb * bright, green * season[i] * tint.a);
	}
	return before;
}
#endif

// All of what happens to a corner, in the space of its copy. `eye` is where the camera of the picture is, also for shadows.
vec3 moved(vec3 corner, vec3 back, mat4 matrix, vec3 eye) {
	vec3 root = matrix[3].xyz;
#ifdef SWAY
	float blow = blows_at(root.xz, air_time);
	float rock = sin(air_time * fits(1.6) + root.x * 0.35 + root.z * 0.25) + 0.4 * sin(air_time * fits(3.7) + root.x);
	float aside = sin(air_time * fits(2.3) + root.x * 0.6 - root.z * 0.45);
	vec2 pushed = WIND_WAY * (rock * ROCKS + blow * (LEANS + rock * ROCKS_MORE)) + vec2(-WIND_WAY.y, WIND_WAY.x) * aside * (ROCKS * 0.4 + blow * ROCKS_MORE);
	pushed *= sways * corner.y * corner.y;
#ifdef TREE
	pushed += vec2(sin(air_time * fits(9.0) + dot(corner, vec3(7.0, 5.0, 3.0))), cos(air_time * fits(7.7) + dot(corner, vec3(4.0, 6.0, 8.0)))) * FLUTTERS * blow * smoothstep(TRUNK.x, TRUNK.y, length(corner.xz));
#endif
	// The wind doesn't turn along with the plant, which only gets as far over as it's long
	vec3 bent = corner + vec3(dot(matrix[0].xz, pushed), 0.0, dot(matrix[2].xz, pushed)) / length(matrix[1].xyz);
	corner = bent * (length(corner) / max(length(bent), 1e-4));
#endif
#ifdef SHED
	corner = mix(corner, back, season.w);
#endif
#ifdef GROWING
	corner *= dot(season, sizes);
#endif
#ifdef GIVE_WAY
	// Nobody sees it from far away
	if (distance(root.xz, eye.xz) < GIVES_WAY) {
		vec2 give = push_of(root, 0.7 + size * 0.5);
		// Its root stays where it is
		float height = (matrix * vec4(corner, 1.0)).y - root.y;
		give *= gives / max(1.0, length(give)) * max(0.0, height) / size;
		vec3 lean = vec3(give.x, -0.35 * length(give), give.y);
		// Into the copy's own turn and scale
		corner += transpose(mat3(matrix)) * lean / dot(matrix[1].xyz, matrix[1].xyz);
	}
#endif
#ifdef FROSTED
	if (frost > 0.0) corner.y *= 1.0 - snow_cover * 0.55;
#endif
#ifdef BURIED
	// Nothing so flat is still seen once a blizzard has blown over it
	corner *= 1.0 - smoothstep(0.3, 0.8, snow_blown);
#endif
#ifdef FADING
	float ends = far * mix(1.0, thins, fract(dot(root.xz, RANK)));
	corner *= 1.0 - smoothstep(ends * FADES, ends, distance(root, eye));
#endif
	return corner;
}

#ifndef OWN_VERTEX
void vertex() {
	own = CUSTOM0.rgb * COLOR.rgb;
	cap = CUSTOM0.a;
#ifdef SNOW_SWAYS
	rests_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
#ifdef SEASONAL
	own = in_season(own, MODEL_MATRIX[3].xyz);
#endif
	own *= linear(color);
#ifdef SHED
	VERTEX = moved(VERTEX, CUSTOM1.xyz, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
#else
	VERTEX = moved(VERTEX, VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
#endif
#ifdef FROM_ABOVE
	NORMAL = vec3(0.0, 1.0, 0.0);
#endif
#ifdef BOTH_SIDES_CAST
	if (IN_SHADOW_PASS) VERTEX -= transpose(mat3(MODEL_MATRIX)) * sun_way * OFF_ITSELF / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
#endif
#ifdef CLEAR
	// Its shadow stays
	gone = IN_SHADOW_PASS ? 0.0 : 1.0 - COLOR.a;
	if (gone >= 1.0) VERTEX = vec3(0.0);
#endif
}
#endif

void fragment() {
#ifdef CLEAR
	SEE_THROUGH_AT(closest, 0.0, INV_VIEW_MATRIX * vec4(VERTEX, 1.0));
	if (gone > dots_at(FRAGCOORD.xy)) discard;
#endif
	BEGIN;
#if defined(SAME_BEHIND) || defined(FROM_ABOVE)
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
#endif
	paint = own;
	if (snow_cover > 0.0) {
		float faces = dot(NORMAL, VIEW_MATRIX[1].xyz);
#ifdef SNOWY
		paint = snowy(paint, faces, SNOW_AT, steep);
#endif
#ifdef SNOW_ROUNDED
		paint = snow_rounded(paint, SNOW_AT, cap, steep);
#endif
#ifdef SNOW_CAPPED
		paint = snow_capped(paint, faces, SNOW_AT, cap);
#endif
#ifdef FROSTED
		paint = frosted(paint, frost);
#endif
	}
}

void light() { LIGHT_UP; }
