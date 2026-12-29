shader_type canvas_item;
// An island from above, out of a few numbers for each square metre or so: see `island_map.gd`
uniform sampler2D heights : filter_linear, repeat_disable;
// The third number is how deep in the woods it is, and the last how far it is to bare ground
uniform sampler2D about : filter_linear, repeat_disable;
// How far it is to the coast
uniform sampler2D coast : filter_linear, repeat_disable;
// How many metres the map shows
uniform float across;
uniform vec3 flowers[8];
uniform int flower_count;
uniform vec3 springs[8];
uniform int spring_count;
// How much of each season it is: spring, summer, fall and winter
global uniform vec4 season;

const vec3 SHALLOW = vec3(0.549, 0.859, 0.804);
const vec3 DEEP = vec3(0.290, 0.616, 0.733);
const vec3 FAR = vec3(0.227, 0.537, 0.671);
const vec3 SAND = vec3(0.941, 0.859, 0.659);
// By the season, with snow in winter
const vec3 MEADOW[4] = { vec3(0.667, 0.851, 0.420), vec3(0.620, 0.780, 0.384), vec3(0.706, 0.690, 0.322), vec3(0.937, 0.953, 0.976) };
const vec3 WOODS[4] = { vec3(0.459, 0.722, 0.365), vec3(0.408, 0.643, 0.337), vec3(0.545, 0.545, 0.255), vec3(0.796, 0.855, 0.906) };
const vec3 WAY = vec3(0.816, 0.639, 0.439);
const vec3 BLOOMS = vec3(0.886, 0.643, 0.745);
// How much there's left of the flowers in each season
const vec4 BLOOMING = vec4(1.0, 1.0, 0.65, 0.0);

vec3 by_season(vec3 colors[4]) { return colors[0] * season.x + colors[1] * season.y + colors[2] * season.z + colors[3] * season.w; }

// 1 within so many metres, with a smooth edge
float inside(float away, float metres) { return smoothstep(metres, -metres, away); }

// The first and the last of their numbers are at the edges
vec4 at_spot(sampler2D numbers, vec2 uv) {
	vec2 count = vec2(textureSize(numbers, 0));
	return textureLod(numbers, (uv * (count - 1.0) + 0.5) / count, 0.0);
}

void fragment() {
	vec4 here = at_spot(about, UV);
	float shore = at_spot(coast, UV).r;
	float metre = across * fwidth(UV.x);
	vec2 at = (UV - 0.5) * across;
	float height = at_spot(heights, UV).r;
	float deep = smoothstep(0.45, 2.6, -height);
	vec3 sea = mix(mix(SHALLOW, DEEP, deep), FAR, smoothstep(10.0, 27.0, shore));
	// Lit from the top left
	vec2 step = vec2(1.0 / across);
	float slope = at_spot(heights, UV + step).r - at_spot(heights, UV - step).r;
	float light = clamp(1.0 - slope * 0.16, 0.78, 1.14);
	float inland = smoothstep(8.0, 15.0, -shore);
	float beach = 0.92 - 0.66 * inland;
	vec3 land = mix(mix(by_season(MEADOW), by_season(WOODS), here.b * 0.75), SAND, inside(height - beach, 0.04));
	for (int i = 0; i < flower_count; i++) land = mix(land, BLOOMS, inside(distance(at, flowers[i].xy) - flowers[i].z, metre) * dot(BLOOMING, season));
	if (height > 0.4) land = mix(land, WAY, inside(here.a, metre));
	land *= light;
	for (int i = 0; i < spring_count; i++) land = mix(land, SHALLOW, inside(distance(at, springs[i].xy) - springs[i].z, metre));
	COLOR = vec4(mix(land, sea, inside(height, 0.03)), 1.0);
}
