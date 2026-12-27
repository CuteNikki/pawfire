shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Water that stays on the ground when it pours: puddles.ts of Pawfire. UV says where in its puddle a corner is, and CUSTOM0 what
// kind of puddle it is: two numbers for its bays, and how late it fills up.
#include "res://game/island/water.gdshaderinc"

global uniform float puddles;
global uniform float snow_cover;
global uniform float rain;
const vec3 MUD = vec3(0.25415, 0.11697, 0.03955);
const vec3 WOOD = vec3(0.26636, 0.12214, 0.05448);
const int SUNK = 8;
// Long, thin things that lie in puddles, from x and y to z and w, and how well each of them can be seen
uniform vec4 sticks[SUNK];
uniform float shown[SUNK];
// How thick those look down there, and how deep they lie at most, in metres
const float THICK = 0.017;
const float SUNK_DEEP = 0.014;
const float FILLS = 0.5;

varying vec2 at;
varying vec3 bays;
varying vec3 place;

void vertex() {
	at = UV;
	bays = CUSTOM0.xyz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Over the ground, however far away
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00004 * POSITION.w;
}

float rim(float angle, vec3 kind) {
	return 1.0 + 0.17 * sin(angle * 2.0 + kind.x * TAU) + 0.1 * sin(angle * 3.0 + kind.y * TAU) + 0.05 * sin(angle * 5.0 + kind.x * TAU * 3.0);
}
// Rings of drops, one after the other in every square. `soft` is how soft their edges are.
float rings(vec2 p, float shift, float soft) {
	vec2 cell = floor(p);
	vec3 any = fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(113.5, 271.9))) + shift) * 43758.5453);
	float turn = air_time * (0.9 + any.z * 0.6) + any.x * 7.0;
	float age = fract(turn);
	// Another place each time
	vec2 middle = 0.5 + (fract(any.xy * 57.0 + floor(turn) * vec2(0.37, 0.71)) - 0.5) * 0.45;
	float ring = 1.0 - smoothstep(0.0, soft + 0.02, abs(length(p - cell - middle) - age * 0.27));
	return ring * (1.0 - age) * step(any.y, rain);
}
// How much of a spot on the ground is covered by sticks, with edges this soft
float covered(vec2 spot, float soft) {
	float most = 0.0;
	for (int i = 0; i < SUNK; i++) {
		if (shown[i] <= 0.0) continue;
		vec2 along = sticks[i].zw - sticks[i].xy;
		vec2 from = spot - sticks[i].xy;
		float part = clamp(dot(from, along) / dot(along, along), 0.0, 1.0);
		most = max(most, shown[i] * (1.0 - smoothstep(THICK - soft, THICK + soft, length(from - along * part))));
	}
	return most;
}

void fragment() {
	float level = puddles * (1.0 - snow_cover);
	float late = bays.z * (1.0 - FILLS);
	float full = sqrt(smoothstep(late, late + FILLS, level));
	float far = length(at) / rim(atan(at.y, at.x), bays);
	float inside = full - far;
	float soft = fwidth(far) + 0.004;
	float water = smoothstep(-soft, soft, inside);
	// The ground around it is darker, up to where it was a moment ago
	float damp = smoothstep(-0.2, -0.02, inside) * step(0.01, full) * 0.3;
	float ring_soft = max(length(dFdx(place.xz)), length(dFdy(place.xz)));
	float pixel = length(fwidth(place.xz)) * 0.5;
	if (max(water, damp) < 0.01) discard;

	vec3 view = normalize(CAMERA_POSITION_WORLD - place);
	// The flatter someone looks at it, the more of the sky is in it, and from above it's the wet ground
	float shine = mix(0.1, 0.9, pow(1.0 - clamp(view.y, 0.0, 1.0), 2.2));
	vec3 sky = mirror * vec3(0.62, 0.86, 1.08);
	// Deeper in two steps, as the sea is
	float deep = 0.5 * smoothstep(0.16 - soft, 0.16 + soft, inside) + 0.5 * smoothstep(0.42 - soft, 0.42 + soft, inside);
	vec3 ground = MUD * daylight * mix(0.5, 0.24, deep);
	// Water bends what's in it, more the deeper it is, and everything wavers in the rain
	float down = min(SUNK_DEEP, max(0.0, inside) * 0.03);
	vec2 bent = -view.xz / max(view.y, 0.35);
	vec2 waves = sin(place.zx * vec2(31.0, 27.0) + air_time * vec2(5.1, 4.3)) * (0.001 + 0.0025 * rain) * smoothstep(0.0, 0.1, inside);
	float stick = covered(place.xz + bent * down + waves, 0.003 + pixel);
	float under = covered(place.xz + bent * (down + 0.012) + waves + vec2(0.012, 0.008), 0.014 + pixel);
	ground *= 1.0 - 0.5 * under;
	ground = mix(ground, WOOD * daylight * (1.05 - 0.25 * deep), stick);
	vec3 color = mix(ground, sky, shine * (1.0 - 0.7 * stick)) * (1.0 - 0.3 * under * (1.0 - stick));
	float line = smoothstep(0.02, 0.035, inside) * (1.0 - smoothstep(0.05, 0.065, inside));
	color = mix(color, mix(mirror, daylight, 0.5), line * 0.4 * (1.0 - 0.75 * stick));
	if (rain > 0.0) {
		float drops = rings(place.xz * 3.2, 0.0, ring_soft * 3.2 + 0.015) + rings(place.xz * 4.3 + 17.0, 3.0, ring_soft * 4.3 + 0.015);
		color = mix(color, mix(mirror, daylight, 0.7), min(1.0, drops) * 0.6);
	}
	// Nobody sees them from further away
	float shows = 1.0 - smoothstep(38.0, 52.0, distance(CAMERA_POSITION_WORLD, place));
	ALBEDO = over_all(mix(MUD * daylight * 0.45, color, water), -VERTEX.z);
	ALPHA = max(water * 0.94, damp) * shows;
}
