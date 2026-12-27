// What the sea and other waters are drawn with, for all of them to look alike: water.ts and the mirror of aurora.ts of Pawfire.
// For `unshaded` shaders. Colors are linear until `over_all`.

// What's left of the colors that no light falls on, and what still water shows of the sky, both linear
global uniform vec3 daylight;
global uniform vec3 mirror;
// How much of the sky is covered, from 0 to 1
global uniform float overcast;
global uniform float air_time;
global uniform vec3 haze_color;
global uniform float haze_near;
global uniform float haze_far;

const vec3 SHALLOW = vec3(0.21223, 0.71569, 0.59720);
const vec3 DEEP = vec3(0.02843, 0.27468, 0.42327);
const vec3 FOAM = vec3(0.93011, 1.0, 0.96469);

#include "res://game/sky/colors.gdshaderinc"
#include "res://game/sky/aurora.gdshaderinc"
float haze_at(float away) { return smoothstep(haze_near, haze_far, away); }
// The `ALBEDO` of something this far ahead
vec3 over_all(vec3 color, float away) { return unlit(mix(screen(color), screen(haze_color), haze_at(away))); }

// Made of nothing but fractions, as a sine isn't the same on both sides of a cell
float water_hash(vec2 p) {
	vec3 any = fract(p.xyx * 0.1031);
	any += dot(any, any.yzx + 33.33);
	return fract((any.x + any.y) * any.z);
}
float water_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(water_hash(cell), water_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(water_hash(cell + vec2(0.0, 1.0)), water_hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// It's only as blue as the sky
vec3 under_clouds(vec3 color) { return mix(color, dot(color, vec3(0.25, 0.55, 0.2)) * vec3(0.8, 1.0, 1.12), overcast * 0.6); }

// Northern lights in the water, seen from `eye`. Waves pull them apart, up and down more than to the sides.
vec3 aurora_in(vec3 spot, vec3 eye) {
	if (aurora_strength <= 0.0) return vec3(0.0);
	vec3 look = normalize(spot - eye);
	vec2 tilt = vec2(water_noise(spot.xz * vec2(0.6, 1.9) + air_time * 0.5), water_noise(spot.xz * vec2(0.5, 2.6) - air_time * 0.4)) - 0.5;
	vec3 mirrored = vec3(look.x + tilt.x * 0.12, abs(look.y) + 0.12 + tilt.y * 0.34, look.z);
	return aurora_from(mirrored) * 0.5 * (1.0 - smoothstep(0.1, 0.9, abs(look.y)) * 0.7);
}
