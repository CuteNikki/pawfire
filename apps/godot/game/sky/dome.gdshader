shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
// Everything behind everything else: the sky with the sun, the moon, stars, thin veils of ice, a cover of clouds, a rainbow, and
// clouds that light up in a storm. One triangle over the whole picture, once everything solid is drawn (sky.ts). It writes how
// far away it is, as nothing solid would do without that.
#include "res://game/sky/colors.gdshaderinc"

uniform vec3 top;
uniform vec3 middle;
uniform vec3 horizon;
uniform vec3 glow;
uniform vec3 sun;
uniform vec3 moon;
uniform float darkness;
uniform float time;
uniform float overcast;
uniform float haze;
uniform float bolt;
uniform float flash;
uniform vec3 struck;
uniform float rainbow;
uniform vec3 bow;

// How far it is from the middle of the rainbow to its outer edge, and how wide it is, in radians
const float REACH = 0.5;
const float WIDE = 0.1;
// Its colors from the outside to the inside
const vec3 COLORS[6] = {
	vec3(0.9, 0.12, 0.14), vec3(1.0, 0.42, 0.08), vec3(1.0, 0.8, 0.12), vec3(0.2, 0.72, 0.25), vec3(0.12, 0.42, 0.95), vec3(0.45, 0.2, 0.8)
};

varying highp vec3 direction;

void vertex() {
	// As far away as anything can be
	POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR, 1.0);
	vec4 seen = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.5, 1.0);
	direction = mat3(INV_VIEW_MATRIX) * (seen.xyz / -seen.z);
}

// One in a few cells has a star, somewhere in it
float stars(vec3 look) {
	vec3 at = look * 70.0;
	vec3 cell = floor(at);
	vec3 any = fract(sin(vec3(dot(cell, vec3(127.1, 311.7, 74.7)), dot(cell, vec3(269.5, 183.3, 246.1)), dot(cell, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
	if (any.x > 0.07) return 0.0;
	float size = 0.07 + any.y * any.y * 0.16;
	vec3 center = 0.25 + fract(any * 57.0) * 0.5;
	float near = 1.0 - smoothstep(size * 0.4, size, length(at - cell - center));
	return near * (0.75 + 0.25 * sin(time * (1.0 + any.z * 2.0) + any.y * 40.0));
}
float hash(vec2 p) {
	vec3 any = fract(p.xyx * 0.1031);
	any += dot(any, any.yzx + 33.33);
	return fract((any.x + any.y) * any.z);
}
float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}
// Thin veils of ice high above the clouds, drawn out by the wind
float wisps(vec3 look) {
	// There are none this low
	if (look.y < 0.06) return 0.0;
	vec2 at = look.xz / (look.y + 0.12) + time * 0.0016;
	at += (noise(at * 1.1) - 0.5) * vec2(0.3, 0.22);
	float strands = noise(at * vec2(1.1, 5.0)) * 0.5 + noise(at * vec2(2.6, 13.0) + 7.0) * 0.3 + noise(at * vec2(6.0, 31.0)) * 0.2;
	return smoothstep(0.4, 0.95, strands) * smoothstep(0.42, 0.75, noise(at * 0.8 + 3.0)) * smoothstep(0.06, 0.3, look.y);
}
// A cover of clouds from one side to the other: how thick it is, and how bright
vec2 cover(vec3 look) {
	vec2 at = look.xz / (max(look.y, 0.0) + 0.2) * 1.3 + time * 0.012;
	at += (noise(at * 0.9) - 0.5) * 0.5;
	float heaps = noise(at) * 0.5 + noise(at * 2.3 + 5.0) * 0.28 + noise(at * 5.1 - time * 0.02) * 0.15 + noise(at * 11.0) * 0.07;
	return vec2(smoothstep(0.98 - overcast * 1.05, 1.22 - overcast * 1.05, heaps), heaps);
}
// The color of the rainbow from the outside, at 0, to the inside, at 1
vec3 spectrum(float at) {
	float place = clamp(at, 0.0, 1.0) * 5.0;
	int first = int(min(4.0, floor(place)));
	return mix(COLORS[first], COLORS[first + 1], smoothstep(0.2, 0.8, place - float(first)));
}

void fragment() {
	vec3 look = normalize(direction);
	vec3 color = mix(horizon, middle, smoothstep(0.0, 0.22, look.y));
	color = mix(color, top, smoothstep(0.15, 0.75, look.y));
	// Barely there at night
	vec3 veil = mix(mix(vec3(1.0), glow, 0.35), horizon, smoothstep(0.4, 1.0, darkness));
	color = mix(color, veil, wisps(look) * mix(0.5, 0.3, darkness));
	float near = max(dot(look, sun), 0.0);
	vec3 bright = mix(glow, vec3(1.0, 0.95, 0.8), 0.6);
	color = mix(color, bright, (smoothstep(0.9975, 0.998, near) + pow(near, 24.0) * 0.35) * (1.0 - smoothstep(0.7, 1.0, darkness)));

	float night = smoothstep(0.35, 1.0, darkness);
	if (night > 0.0) {
		color += stars(look) * night * smoothstep(0.02, 0.3, look.y) * vec3(0.95, 0.97, 1.0);
		float beside = max(dot(look, moon), 0.0);
		color += pow(beside, 60.0) * 0.16 * night * vec3(0.75, 0.85, 1.0);
		// Seen from the moon: to its right, and up
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon));
		vec2 spot = vec2(dot(look, right), dot(look, cross(moon, right))) / 0.055;
		float full = (1.0 - smoothstep(0.97, 1.0, length(spot))) * step(0.0, dot(look, moon));
		float shade = 1.0 - smoothstep(0.86, 0.9, length(spot - vec2(0.42, 0.16)));
		float craters = 1.0 - smoothstep(0.13, 0.15, length(spot + vec2(0.62, 0.1)));
		craters += 1.0 - smoothstep(0.08, 0.1, length(spot + vec2(0.45, -0.52)));
		craters += 1.0 - smoothstep(0.06, 0.08, length(spot + vec2(0.4, 0.62)));
		vec3 face = mix(vec3(1.0, 0.97, 0.86), vec3(0.88, 0.86, 0.82), min(1.0, craters));
		color = mix(color, mix(face, color * 1.25, shade), full * night);
	}
	if (rainbow > 0.001) {
		float at = (REACH - acos(clamp(dot(look, bow), -1.0, 1.0))) / WIDE;
		float there = smoothstep(-0.12, 0.12, at) * (1.0 - smoothstep(0.88, 1.15, at));
		color = mix(color, spectrum(at), there * rainbow * smoothstep(-0.01, 0.1, look.y));
	}
	vec2 clouds = overcast > 0.001 || bolt > 0.0 ? cover(look) : vec2(0.0);
	if (overcast > 0.001) {
		vec3 grey = mix(middle, horizon, 0.45) * (0.62 + clouds.y * 0.72);
		color = mix(color, grey, clouds.x * smoothstep(-0.02, 0.22, look.y));
	}
	color = mix(color, horizon, haze * (1.0 - smoothstep(0.1, 1.0, look.y) * 0.45));
	if (bolt > 0.0) {
		// The clouds light up from within, most of all where it is
		float close = pow(max(dot(look, struck), 0.0), 9.0);
		color += vec3(0.62, 0.64, 0.8) * (flash * 0.4 + bolt * close * clouds.y * clouds.y * 1.7);
	}
	ALBEDO = unlit(screen(color));
}
