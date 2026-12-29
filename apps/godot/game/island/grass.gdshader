shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Grass: `makeGrass` of plants.ts. There are far too many of them to find a spot for each, so they all stand in a pattern that is
// the same for every square of the island, turned another way in each. Here they find out what's at their spot: how high the
// ground is, whether grass grows there at all, and how tall and thick. INSTANCE_CUSTOM has any number each: how thick it has to
// be there for this one to grow, how tall it is, how bright, and how early it's gone in the distance.
#define LAMBERT
#define SWAY
#define GIVE_WAY
#define SAME_BEHIND
#define SEASONAL
#define FROSTED
#define FADING
#define OWN_VERTEX
#include "res://game/island/plant.gdshaderinc"
#include "res://game/island/ground.gdshaderinc"

// How far it is to what stands on the ground, from 0 to 1 for `CLEAR_REACH` metres to both sides
uniform highp sampler2D clear : filter_linear, repeat_disable;
const float CLEAR_REACH = 1.0;
// The share of all grass that there is, and how thick it would be where it's the thickest, next to the pattern
uniform float share = 1.0;
uniform float thick = 1.0;

void vertex() {
	mat4 matrix = MODEL_MATRIX;
	vec2 at = matrix[3].xz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float lush = smoothstep(0.35, 0.8, patches(vec2(at.x * 2.3 + 9.0, at.y * 2.3)));
	// Tall and thick in some places, short and thin in others
	bool grows = INSTANCE_CUSTOM.x < (0.25 + lush * 0.75) * thick && INSTANCE_CUSTOM.w < share;
	// The height comes later, and hills aren't that high
	float ends = far * mix(1.0, thins, INSTANCE_CUSTOM.w);
	grows = grows && distance(at, eye.xz) < ends;
	vec4 about_here = vec4(0.0);
	if (grows) {
		float clearance = textureLod(clear, on_map(at, vec2(textureSize(clear, 0))), 0.0).r;
		about_here = about_at(at);
		grows = about_here.a >= 0.2 && (clearance * 2.0 - 1.0) * CLEAR_REACH >= 0.02;
	}
	float high = 0.0;
	if (grows) {
		high = height_at(at);
		grows = high >= about_here.g + 0.13;
	}
	own = vec3(0.0);
	cap = 0.0;
	if (!grows) VERTEX = vec3(0.0);
	else {
		own = in_season(grass_color(at, about_here.b) * INSTANCE_CUSTOM.z, vec3(at.x, high, at.y)) * linear(color);
		float tall = INSTANCE_CUSTOM.y + lush * 0.75;
		matrix[0] *= tall;
		matrix[1] *= tall;
		matrix[2] *= tall;
		matrix[3].y = high;
		VERTEX = moved(VERTEX, VERTEX, matrix, eye) * tall;
		VERTEX.y += high;
	}
}
