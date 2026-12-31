shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Water that stays on the ground when it pours, which looks like that of the sea and the hot springs, only shallower. UV says where in its puddle a corner is, and CUSTOM0 what
// kind of puddle it is: two numbers for its bays, and how late it fills up.
#include "res://game/island/water.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"

global uniform float puddles;
global uniform float snow_cover;
global uniform float rain;
const vec3 MUD = vec3(0.25415, 0.11697, 0.03955);
// How many metres deeper it gets with every metre from its edge, for its color
const float SLOPE = 0.55;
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
// What fires and lamps add to what's white on it
varying vec3 lit;

void vertex() {
	at = UV;
	bays = CUSTOM0.xyz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lit = lamplight_in_water(place);
	// Over the ground, however far away
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00004 * 0.5 * (1.0 - CLIP_SPACE_FAR) * POSITION.w;
}

float rim(float angle, vec3 kind) {
	return 1.0 + 0.17 * sin(angle * 2.0 + kind.x * TAU) + 0.1 * sin(angle * 3.0 + kind.y * TAU) + 0.05 * sin(angle * 5.0 + kind.x * TAU * 3.0);
}
// Rings of drops, one after the other in every square, each of them 1 wide. `soft` is how soft their edges are.
float rings(vec2 p, float shift, float soft) {
	vec2 cell = floor(p);
	vec3 any = fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(113.5, 271.9))) + shift) * 43758.5453);
	if (any.y > rain) return 0.0;
	float turn = air_time * (0.75 + any.z * 0.5) + any.x * 7.0;
	float age = fract(turn);
	// Another place each time
	vec2 middle = 0.5 + (fract(any.xy * 57.0 + floor(turn) * vec2(0.37, 0.71)) - 0.5) * 0.35;
	float around = 0.02 + 0.3 * sqrt(age);
	float ring = 1.0 - smoothstep(0.0, soft + 0.02 * (1.0 - age * 0.6), abs(length(p - cell - middle) - around));
	return ring * (1.0 - age);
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
	float away = -VERTEX.z;
	float ripple = noise_at(place.xz * 1.6 + air_time * 0.25) + noise_at(place.xz * 2.6 - air_time * 0.2);
	float under = max(0.0, inside) * SLOPE;
	vec3 color = mix(SHALLOW, DEEP, smoothstep(0.02, 0.62, under + (ripple - 1.0) * 0.06) * 0.8);
	float glint = noise_at(vec2(place.x * 1.7 + air_time * 0.16, place.z * 6.5 - air_time * 0.2));
	color = mix(color, FOAM, smoothstep(0.78, 0.83, glint) * 0.4 * smoothstep(0.06, 0.12, inside) * (1.0 - smoothstep(20.0, 45.0, away)));
	float ends = inside + (ripple - 1.0) * 0.022;
	float edge = 1.0 - smoothstep(0.04 - soft, 0.04 + soft, ends);
	float white = edge;
	if (rain > 0.0) white = max(white, min(1.0, rings(place.xz * 2.1, 0.0, ring_soft * 2.1) + rings(place.xz * 3.1 + 17.0, 3.0, ring_soft * 3.1)) * 0.8);
	color = mix(under_clouds(color), FOAM, white) * daylight + FOAM * lit * white;
	color += aurora_in(place, CAMERA_POSITION_WORLD) * (1.0 - white);
	float thick = max(white, smoothstep(0.0, 0.35, under) * 0.3 + 0.5);
	// Water bends what's in it, more the deeper it is, and everything wavers in the rain
	float down = min(SUNK_DEEP, max(0.0, inside) * 0.03);
	vec2 bent = -view.xz / max(view.y, 0.35);
	vec2 waves = sin(place.zx * vec2(31.0, 27.0) + air_time * vec2(5.1, 4.3)) * (0.001 + 0.0025 * rain) * smoothstep(0.0, 0.1, inside);
	float stick = covered(place.xz + bent * down + waves, 0.003 + pixel) * (1.0 - white);
	float shade = covered(place.xz + bent * (down + 0.012) + waves + vec2(0.012, 0.008), 0.014 + pixel) * (1.0 - white);
	color = mix(color * (1.0 - 0.35 * shade), mix(WOOD * daylight, color, 0.3), stick);
	thick = max(thick, stick * 0.95);
	// Nobody sees them from further away
	float shows = 1.0 - smoothstep(38.0, 52.0, distance(CAMERA_POSITION_WORLD, place));
	ALBEDO = over_all(mix(MUD * daylight * 0.45, color, water), -VERTEX.z);
	ALPHA = max(water * thick, damp) * shows;
}
