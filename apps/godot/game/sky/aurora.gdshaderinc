// What northern lights look like, for the sky and for water that has them in a mirror (aurora.ts). Linear colors.
global uniform float aurora_time;
global uniform float aurora_strength;

// How far the curtains go to either side, in metres
const float AURORA_REACH = 1900.0;
const int CURTAINS = 4;
// Each one: how far to the side of the camera it hangs, how high above it, how tall it is, in metres, and any number, and then
// how bright it is
const vec4 CURTAIN[4] = { vec4(-640.0, 112.0, 210.0, 0.0), vec4(-270.0, 104.0, 165.0, 4.7), vec4(-60.0, 118.0, 150.0, 9.1), vec4(190.0, 122.0, 170.0, 14.3) };
const float CURTAIN_LIGHT[4] = { 0.8, 0.85, 0.6, 0.5 };
// A mirror shows nothing of them this close to the way they run, and all of it from there on, as a share of the way ahead: their folds are
// too narrow from there, and would be single lines
const vec2 ALONG = vec2(0.11, 0.28);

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
	float patches = smoothstep(0.22, 0.75, aurora_noise((x + shift) * 0.0042 - t * 0.035));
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
	return light * (0.12 + patches * 0.88) * (0.8 + wave * 1.3) * (1.0 - smoothstep(AURORA_REACH * 0.55, AURORA_REACH, abs(x)));
}
// For what has the aurora in a mirror: its light from the way that looks, by where it meets each curtain
vec3 aurora_from(vec3 look) {
	float faces = smoothstep(ALONG.x, ALONG.y, abs(look.z) / length(look.xz));
	vec3 light = vec3(0.0);
	if (faces <= 0.0) return light;
	for (int i = 0; i < CURTAINS; i++) {
		vec4 curtain = CURTAIN[i];
		if (look.z * curtain.x <= 0.0) continue;
		float away = curtain.x / look.z;
		away = max(0.0, (curtain.x + aurora_fold(away * look.x, curtain.w)) / look.z);
		light += aurora_curtain(away * look.x, (away * look.y - curtain.y) / curtain.z, curtain.w, 8.0) * CURTAIN_LIGHT[i];
	}
	return light * faces * aurora_strength;
}
