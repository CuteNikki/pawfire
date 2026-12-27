// What the ground is like at a spot, for itself and for the grass on it: ground.ts, and `patches`, `grassColor` and `sandLine` of
// Pawfire. All of it is worked out from pictures with a pixel for every corner of the island's squares, so that nothing has to be
// made for the corners of the ground itself.

const float CELL = 0.5;
const float FAR_FROM_HERE = -1000.0;

// Heights, how far it is to bare ground, and how far to the coast, below 0 on land
uniform highp sampler2D heights : filter_nearest, repeat_disable;
uniform highp sampler2D bare : filter_linear, repeat_disable;
uniform highp sampler2D coast : filter_linear, repeat_disable;
// Half the width of the island's square
uniform float half_wide = 152.0;
// The beach that a way leads to, or somewhere far away
uniform vec2 strand = vec2(-1000.0);
uniform int strand_seed = 0;
// Where the woods are: what moves their pattern, and where they begin
uniform vec2 wood_shift = vec2(0.0);
uniform float wood_from = 0.0;

const vec3 SAND = vec3(0.86316, 0.69387, 0.37124);
const vec3 WET_SAND = vec3(0.62396, 0.44520, 0.20156);
const vec3 DIRT = vec3(0.58408, 0.32314, 0.13563);
const vec3 GRASS = vec3(0.21223, 0.47353, 0.10702);
const vec3 MEADOW = vec3(0.36625, 0.58408, 0.12214);
const vec3 SHADE = vec3(0.14127, 0.38133, 0.09306);
// Below these heights there's sand, in metres. Rivers only have a thin line of it.
const float SAND_COAST = 0.92;
const float SAND_RIVER = 0.26;
const float SAND_WET = 0.12;
const vec3 STRAND = vec3(8.0, 17.0, 9.0);
const float STRAND_LUMPS = 6.0;

// Where a spot is on a picture with a pixel for each corner of squares: `bare` has one for each corner, and `coast` half as many
vec2 on_map(vec2 at, vec2 pixels) { return at / (2.0 * half_wide) * (pixels - 1.0) / pixels + 0.5; }
float bare_at(vec2 at) { return textureLod(bare, on_map(at, vec2(textureSize(bare, 0))), 0.0).r; }
float coast_at(vec2 at) { return textureLod(coast, on_map(at, vec2(textureSize(coast, 0))), 0.0).r; }
ivec2 corner_at(vec2 at) { return clamp(ivec2(round((at + half_wide) / CELL)), ivec2(0), textureSize(heights, 0) - 1); }
float height_of(ivec2 corner) { return texelFetch(heights, clamp(corner, ivec2(0), textureSize(heights, 0) - 1), 0).r; }

// How high the ground is anywhere, on the two triangles that each square is drawn as
float height_at(vec2 at) {
	vec2 grid = (at + half_wide) / CELL;
	vec2 cell = floor(grid);
	vec2 f = grid - cell;
	ivec2 corner = ivec2(cell);
	float right = height_of(corner + ivec2(1, 0));
	float below = height_of(corner + ivec2(0, 1));
	if (f.x + f.y <= 1.0) {
		float first = height_of(corner);
		return first + f.x * (right - first) + f.y * (below - first);
	}
	float last = height_of(corner + ivec2(1, 1));
	return last + (1.0 - f.x) * (below - last) + (1.0 - f.y) * (right - last);
}

// The same noise as in packages/shared/src/noise.ts
float land_hash(uint seed, ivec2 cell) {
	uint h = (uint(cell.x) * 0x27d4eb2du) ^ (uint(cell.y) * 0x165667b1u) ^ seed;
	h = (h ^ (h >> 15u)) * 0x2c1b3c6du;
	h = (h ^ (h >> 12u)) * 0x297a2d39u;
	return float(h ^ (h >> 15u)) / 4294967296.0;
}
float land_noise(uint seed, vec2 at) {
	ivec2 cell = ivec2(floor(at));
	vec2 f = at - floor(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(land_hash(seed, cell), land_hash(seed, cell + ivec2(1, 0)), f.x),
		mix(land_hash(seed, cell + ivec2(0, 1)), land_hash(seed, cell + ivec2(1, 1)), f.x), f.y);
}
float on_strand(vec2 at) {
	float away = distance(at, strand);
	if (away > STRAND.y + STRAND.z) return 0.0;
	return 1.0 - smoothstep(STRAND.x, STRAND.y, away + (land_noise(uint(strand_seed), at / STRAND_LUMPS) - 0.5) * STRAND.z);
}

// Below this height there's sand at a spot
float sand_line(vec2 at, float from_coast) {
	return mix(SAND_COAST, SAND_RIVER, smoothstep(8.0, 15.0, -from_coast) * (1.0 - on_strand(at)));
}

// Between 0 and 1, in soft patches a few metres wide
float patches(vec2 at) {
	return (sin(at.x * 0.21 + sin(at.y * 0.17) * 1.7) + sin(at.y * 0.26 + sin(at.x * 0.13) * 2.1)) / 4.0 + 0.5;
}
// How deep in the woods a spot is: 1 among the trees, 0 out in a clearing
float woods_at(vec2 at) {
	at += wood_shift;
	float wave = sin(at.x * 0.19 + sin(at.y * 0.11 + 1.0) * 1.6) + sin(at.y * 0.17 + sin(at.x * 0.14) * 1.5 + 2.0);
	return smoothstep(wood_from - 0.35, wood_from + 0.45, wave);
}
vec3 grass_color(vec2 at) { return mix(mix(GRASS, MEADOW, patches(at)), SHADE, woods_at(at) * 0.6); }
