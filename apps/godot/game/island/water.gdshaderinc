// What the sea and other waters are drawn with, for all of them to look alike: water.ts and the mirror of aurora.ts of Pawfire.
// For `unshaded` shaders. Colors are linear until `over_all`, which gives the color on the screen.

// What's left of the colors that no light falls on, and what still water shows of the sky, both linear
global uniform vec3 daylight;
global uniform vec3 mirror;
// How much of the sky is covered, from 0 to 1
global uniform float overcast;
global uniform float aurora_time;
global uniform float aurora_strength;
global uniform float air_time;
global uniform vec3 haze_color;
global uniform float haze_near;
global uniform float haze_far;

const vec3 SHALLOW = vec3(0.21223, 0.71569, 0.59720);
const vec3 DEEP = vec3(0.02843, 0.27468, 0.42327);
const vec3 FOAM = vec3(0.93011, 1.0, 0.96469);

vec3 screen(vec3 color) {
	vec3 all = max(color, 0.0);
	return mix(all * 12.92, pow(all, vec3(0.41666)) * 1.055 - 0.055, step(0.0031308, all));
}
float haze_at(float away) { return smoothstep(haze_near, haze_far, away); }
// The color on the screen of something this far ahead
vec3 over_all(vec3 color, float away) { return mix(screen(color), screen(haze_color), haze_at(away)); }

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

// How far the curtains of northern lights go to either side, in metres
const float AURORA_REACH = 1900.0;
// Whole numbers, as fractions get rounded differently on both sides of a cell, which shows as a hard line
float aurora_hash(int n) {
	uint any = uint(n) * 1597334677u;
	any = (any ^ (any >> 15u)) * 3812015801u;
	return float(any >> 8u) / 16777216.0;
}
float aurora_noise(float at) {
	float f = fract(at);
	int cell = int(floor(at));
	return mix(aurora_hash(cell), aurora_hash(cell + 1), f * f * (3.0 - 2.0 * f));
}
// How far to the side its folds take it
float aurora_fold(float x, float seed) {
	float t = aurora_time * 0.1;
	return sin(x * 0.0058 + seed + t * 0.5) * 58.0 + sin(x * 0.0171 + seed * 2.0 - t * 0.8) * 12.0 + sin(x * 0.047 + seed + t * 1.3) * 2.0;
}
// Its light at a spot along it, in metres, and from 0 at its lower edge to 1 at the top. Rays finer than `blur` run together.
vec3 aurora_curtain(float x, float up, float seed, float blur) {
	// Nothing of it is left above its top, that far below its edge, and past its ends
	if (up > 1.0 || up < -0.6 || abs(x) > AURORA_REACH) return vec3(0.0);
	float t = aurora_time;
	float shift = seed * 37.0 + 5000.0;
	float fine = blur >= 4.0 ? 0.5 : mix(aurora_noise((x + shift) * 0.24 + t * 0.35), 0.5, smoothstep(1.0, 4.0, blur));
	float rays = mix(aurora_noise((x + shift) * 0.075 - t * 0.12), 0.5, smoothstep(4.0, 14.0, blur));
	// Parts of it light up while others fade, and now and then a wave of light runs along
	float parts = smoothstep(0.22, 0.75, aurora_noise((x + shift) * 0.0042 - t * 0.035));
	float wave = pow(aurora_noise((x + shift) * 0.011 + t * 0.3), 3.0);
	// Each ray ends at its own height
	float height = up / (0.45 + rays * 0.55);
	float body = pow(max(0.0, 1.0 - height), 1.7) * smoothstep(0.0, 0.05, up);
	float edge = exp(-abs(up - 0.045) * 26.0);
	float halo = exp(-abs(up) * 9.0) * 0.16;

	// Green at the bottom, over teal to violet, and rose in some places
	float rose = smoothstep(0.35, 0.7, aurora_noise((x + shift) * 0.0031 + t * 0.02 + 40.0));
	vec3 high = mix(vec3(0.30, 0.16, 0.95), vec3(0.95, 0.18, 0.62), rose);
	vec3 color = mix(vec3(0.06, 0.95, 0.16), vec3(0.03, 0.62, 0.45), smoothstep(0.1, 0.4, height));
	color = mix(color, high, smoothstep(0.25, 0.75, height));
	vec3 light = color * body * (0.35 + rays * 0.45 + fine * 0.4);
	light += mix(vec3(0.38, 1.0, 0.36), vec3(1.0, 0.42, 0.62), min(1.0, wave * 2.0) * rose) * edge * (0.25 + fine * 0.35);
	light += vec3(0.05, 0.75, 0.25) * halo;
	return light * (0.12 + parts * 0.88) * (0.8 + wave * 1.3) * (1.0 - smoothstep(AURORA_REACH * 0.55, AURORA_REACH, abs(x)));
}
// How far to the side of the camera each curtain hangs, how high above it, how tall it is, its seed, and how bright
vec3 aurora_from(vec3 look) {
	const vec4 CURTAINS[4] = { vec4(-640.0, 112.0, 210.0, 0.0), vec4(-270.0, 104.0, 165.0, 4.7), vec4(-60.0, 118.0, 150.0, 9.1), vec4(190.0, 122.0, 170.0, 14.3) };
	const vec4 LIGHTS = vec4(0.8, 0.85, 0.6, 0.5);
	vec3 light = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 one = CURTAINS[i];
		if (look.z * one.x <= 0.0) continue;
		float away = one.x / look.z;
		away = max(0.0, (one.x + aurora_fold(away * look.x, one.w)) / look.z);
		light += aurora_curtain(away * look.x, (away * look.y - one.y) / one.z, one.w, 8.0) * LIGHTS[i];
	}
	return light * aurora_strength;
}
// Northern lights in the water, seen from `eye`. Waves pull them apart, up and down more than to the sides.
vec3 aurora_in(vec3 spot, vec3 eye) {
	if (aurora_strength <= 0.0) return vec3(0.0);
	vec3 look = normalize(spot - eye);
	vec2 tilt = vec2(water_noise(spot.xz * vec2(0.6, 1.9) + air_time * 0.5), water_noise(spot.xz * vec2(0.5, 2.6) - air_time * 0.4)) - 0.5;
	vec3 mirrored = vec3(look.x + tilt.x * 0.12, abs(look.y) + 0.12 + tilt.y * 0.34, look.z);
	return aurora_from(mirrored) * 0.5 * (1.0 - smoothstep(0.1, 0.9, abs(look.y)) * 0.7);
}
