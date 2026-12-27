shader_type canvas_item;
// An island from above, out of a few numbers for each square metre or so: see `island_map.gd`
uniform sampler2D ground : filter_linear, repeat_disable;
// How high the numbers go, and how many metres the map and one of its pixels show
uniform float highest;
uniform float across;
uniform float spots_reach;
uniform vec3 flowers[8];
uniform int flower_count;
uniform vec3 springs[8];
uniform int spring_count;

const vec3 SHALLOW = vec3(0.549, 0.859, 0.804);
const vec3 DEEP = vec3(0.290, 0.616, 0.733);
const vec3 FAR = vec3(0.227, 0.537, 0.671);
const vec3 SAND = vec3(0.941, 0.859, 0.659);
const vec3 MEADOW = vec3(0.620, 0.780, 0.384);
const vec3 WOODS = vec3(0.408, 0.643, 0.337);
const vec3 WAY = vec3(0.816, 0.639, 0.439);
const vec3 BLOOMS = vec3(0.886, 0.643, 0.745);

// 1 within so many metres, with a smooth edge
float inside(float away, float metres) { return smoothstep(metres, -metres, away); }

void fragment() {
	vec4 here = texture(ground, UV);
	float metre = across * fwidth(UV.x);
	vec2 at = (UV - 0.5) * across;
	float height = here.r;
	float deep = smoothstep(0.45, 2.6, -height);
	vec3 sea = mix(mix(SHALLOW, DEEP, deep), FAR, smoothstep(10.0, 27.0, here.g));
	// Lit from the top left
	vec2 step = vec2(1.0 / across);
	float slope = texture(ground, UV + step).r - texture(ground, UV - step).r;
	float light = clamp(1.0 - slope * 0.16, 0.78, 1.14);
	float inland = smoothstep(8.0, 15.0, -here.g);
	float beach = 0.92 - 0.66 * inland;
	vec3 land = mix(mix(MEADOW, WOODS, here.b * 0.75), SAND, inside(height - beach, 0.04));
	for (int i = 0; i < flower_count; i++) land = mix(land, BLOOMS, inside(distance(at, flowers[i].xy) - flowers[i].z, metre));
	if (height > 0.4) land = mix(land, WAY, inside(here.a, metre));
	land *= light;
	for (int i = 0; i < spring_count; i++) land = mix(land, SHALLOW, inside(distance(at, springs[i].xy) - springs[i].z, metre));
	COLOR = vec4(mix(land, sea, inside(height, 0.03)), 1.0);
}
