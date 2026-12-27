// What the ground is like at a spot, for itself and for the grass on it: ground.ts, and `patches`, `grassColor` and `sandLine` of
// Pawfire. All of it is worked out from pictures with a pixel for every corner of the island's squares, so that nothing has to be
// made for the corners of the ground itself.

const float CELL = 0.5;
const float FAR_FROM_HERE = -1000.0;

// Heights, how far it is to bare ground, and about each spot how far it is to the coast, below 0 on land, below which height there's
// sand in metres, and how deep in the woods it is, from 0 to 1
uniform highp sampler2D heights : filter_nearest, repeat_disable;
uniform highp sampler2D bare : filter_linear, repeat_disable;
uniform highp sampler2D about : filter_linear, repeat_disable;
// Half the width of the island's square
uniform float half_wide = 152.0;
const vec3 SAND = vec3(0.86316, 0.69387, 0.37124);
const vec3 WET_SAND = vec3(0.62396, 0.44520, 0.20156);
const vec3 DIRT = vec3(0.58408, 0.32314, 0.13563);
const vec3 GRASS = vec3(0.21223, 0.47353, 0.10702);
const vec3 MEADOW = vec3(0.36625, 0.58408, 0.12214);
const vec3 SHADE = vec3(0.14127, 0.38133, 0.09306);
const float SAND_WET = 0.12;

// Where a spot is on a picture with a pixel for each corner of squares: `bare` has one for each corner, and `about` half as many
vec2 on_map(vec2 at, vec2 pixels) { return at / (2.0 * half_wide) * (pixels - 1.0) / pixels + 0.5; }
float bare_at(vec2 at) { return textureLod(bare, on_map(at, vec2(textureSize(bare, 0))), 0.0).r; }
vec3 about_at(vec2 at) { return textureLod(about, on_map(at, vec2(textureSize(about, 0))), 0.0).rgb; }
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

// Between 0 and 1, in soft patches a few metres wide
float patches(vec2 at) {
	return (sin(at.x * 0.21 + sin(at.y * 0.17) * 1.7) + sin(at.y * 0.26 + sin(at.x * 0.13) * 2.1)) / 4.0 + 0.5;
}
vec3 grass_color(vec2 at, float woods) { return mix(mix(GRASS, MEADOW, patches(at)), SHADE, woods * 0.6); }
