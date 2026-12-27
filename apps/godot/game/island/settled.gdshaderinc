// Snow that settles on whatever faces up, and wet ground: settled.ts of Pawfire. Needs game/light.gdshaderinc before it, and
// has to be asked after `BEGIN` and once `paint` is set.

// How much snow lies on everything, and how wet it is, from 0 to 1
global uniform float snow_cover;
global uniform float wetness;

const vec3 SNOW = vec3(1.00382, 1.05133, 1.12);

// 1 above 0, with an edge as soft as a pixel
float settled_above(float value) {
	float soft = max(fwidth(value), 1e-4);
	return smoothstep(-soft, soft, value);
}
float settled_hash(vec2 p) {
	vec3 any = fract(p.xyx * 0.1031);
	any += dot(any, any.yzx + 33.33);
	return fract((any.x + any.y) * any.z);
}
float settled_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(settled_hash(cell), settled_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(settled_hash(cell + vec2(0.0, 1.0)), settled_hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// Some color with the snow on it, where it `faces` up by as much. `steep` is how steep it can still lie, from 0 for upright
// walls to 1 for only where it's flat.
vec3 snowy(vec3 color, float faces, vec3 at, float steep) {
	if (snow_cover <= 0.0) return color;
	float rough = settled_noise(at.xz * 5.0 + at.y * 3.0) * 0.22 + settled_noise(at.xz * 1.3) * 0.2;
	float least = mix(1.25, steep, snow_cover) + rough - 0.2;
	return mix(color, SNOW, settled_above(faces - least));
}

// For flat sides, such as those of a rock: `cap` is how much a corner would face up if the shape was round, for the snow to end
// at one line around it, instead of covering some of its sides and leaving out others
vec3 snow_rounded(vec3 color, vec3 at, float cap, float steep) {
	if (snow_cover <= 0.0) return color;
	// Not so rough that there are holes in it, or patches next to it
	float rough = settled_noise(at.xz * 2.6 + at.y * 1.7) * 0.3 + settled_noise(at.xz * 7.0) * 0.07;
	float least = mix(1.25, steep, snow_cover) + rough - 0.2;
	return mix(color, SNOW, settled_above(cap - least));
}

// For steep trees: snow lies on each layer of branches from the top down, by the `cap` of a corner, which is 1 up there
vec3 snow_capped(vec3 color, float faces, vec3 at, float cap) {
	if (snow_cover <= 0.0) return color;
	float rough = settled_noise(at.xz * 3.1 + at.y * 2.0) * 0.34 + settled_noise(at.xz * 8.0 - at.y * 5.0) * 0.14;
	float edge = 1.0 - snow_cover * 0.95 + rough;
	return mix(color, SNOW, settled_above(cap - edge) * step(0.0, faces));
}

// Turns plants whiter in the snow, by up to `share`, as they're too thin for it to lie on them
vec3 frosted(vec3 color, float share) { return mix(color, SNOW, smoothstep(0.35, 1.0, snow_cover) * share); }
