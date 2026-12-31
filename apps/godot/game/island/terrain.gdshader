shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// The ground of an island: terrain.ts of Pawfire. All pieces are the same flat grid. The corners go up here, by the picture of
// the island's heights, and those below its edge (at y = -1) reach down, for no gaps to show between fine and coarse pieces.
// Its kinds are told apart for each pixel, so their edges stay sharp from up close.
#define LAMBERT
#include "res://game/light.gdshaderinc"
#include "res://game/island/settled.gdshaderinc"
#include "res://game/island/ground.gdshaderinc"

global uniform vec4 season;
global uniform float snow_blown;
// What becomes of green in each season, times how bright it gets, and how much of it: as for grass
uniform vec4 tints[4];
// Fires and hot springs keep the snow away, z metres around x and y
const int WARM = 7;
uniform vec3 fires[WARM];

const float SKIRT = 0.7;
// How much less snow lies where everyone walks, for the ways to be found: only patches of it are left
const float TRODDEN = 0.8;
// The same once a blizzard has blown over it for a while: just enough to still see where they are
const float BLOWN_OVER = 0.22;
// Up to how far onto the grass that goes, in metres, and how far around the edges of dirt, grass and sand those can be uneven
const float TRODDEN_UNTIL = 1.1;
const float NEAR_AN_EDGE = 0.7;

varying float sandy;
varying vec3 green;
varying vec3 spot;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	ivec2 corner = corner_at(at);
	float high = height_of(corner);
	NORMAL = normalize(vec3(
		height_of(corner - ivec2(1, 0)) - height_of(corner + ivec2(1, 0)),
		CELL * 2.0,
		height_of(corner - ivec2(0, 1)) - height_of(corner + ivec2(0, 1))));
	VERTEX.y = high + VERTEX.y * SKIRT;
	spot = vec3(at.x, VERTEX.y, at.y);
	green = vec3(1.0);
	sandy = 0.0;
	// Under water it's all the same
	if (high >= -0.3) {
		vec4 about_here = about_at(at);
		green = grass_color(at, about_here.b);
		float is_green = smoothstep(0.01, 0.06, green.g - green.r);
		float bright = dot(green, vec3(0.2126, 0.7152, 0.0722));
		for (int i = 0; i < 4; i++) green = mix(green, tints[i].rgb * bright, is_green * season[i] * tints[i].a);
		sandy = about_here.g;
	}
}

// 1 where value is above the edge, softened by a pixel
float above(float edge, float value) {
	float soft = max(fwidth(value), 1e-4);
	return smoothstep(edge - soft, edge + soft, value);
}

vec3 painted() {
	float edge = about_at(spot.xz).a;
	vec2 p = spot.xz;
	// Only seen where one kind of ground ends
	float ragged = 0.0;
	if (abs(edge) < NEAR_AN_EDGE || spot.y - sandy < NEAR_AN_EDGE) ragged = sin(p.x * 2.3 + p.y * 1.1) * 0.1 + sin(p.y * 3.1 - p.x * 1.7) * 0.1
		+ sin(p.x * 9.0 + sin(p.y * 7.0) * 1.5) * 0.035 + sin(p.y * 11.0 + sin(p.x * 8.0) * 1.5) * 0.035;
	vec3 ground = mix(DIRT, green, above(0.0, edge + ragged * 1.6));
	ground = mix(SAND, ground, above(0.0, spot.y - sandy + ragged * 0.6));
	ground = mix(WET_SAND, ground, above(SAND_WET, spot.y + ragged * 0.15));

	// White in patches that grow together, away from fires and the waves, and darker when it's wet
	ground *= 1.0 - wetness * 0.24;
	if (snow_cover > 0.0) {
		float drift = noise_at(p * 0.45) * 0.6 + noise_at(p * 1.7) * 0.28 + noise_at(p * 7.0) * 0.12;
		float bits = drift;
		float trodden = 0.0;
		if (edge < TRODDEN_UNTIL) {
			// Turned, for its squares not to show
			vec2 turned = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
			bits = noise_at(turned * 0.7) * 0.5 + noise_at(turned.yx * 1.9) * 0.35 + noise_at(turned * 5.0) * 0.15;
			trodden = 1.0 - smoothstep(-0.55, 0.45, edge + (bits - 0.5) * 1.3);
		}
		float lies = settled_above(snow_cover * 1.12 - 0.06 - mix(drift, bits, trodden) - trodden * mix(TRODDEN, BLOWN_OVER, snow_blown));
		// How far it is to the closest place without any, which only has to be right around its edge
		float warm = 1000.0;
		for (int i = 0; i < WARM; i++) {
			vec2 way = p - fires[i].xy;
			if (fires[i].z > 0.0) warm = min(warm, (dot(way, way) / fires[i].z - fires[i].z) * 0.5);
		}
		lies *= settled_above(warm + (drift - 0.5) * 1.6);
		lies *= settled_above(spot.y + (drift - 0.5) * 0.3 - 0.23);
		ground = mix(ground, SNOW * (0.93 + drift * 0.1), lies);
	}
	return ground;
}

void fragment() {
	BEGIN;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// All lights are in the same round there
	paint = painted();
#endif
}

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
void light() { if (!adds_nothing(LIGHT_IS_DIRECTIONAL, LIGHT_COLOR)) LIGHT_UP_AS(painted()); }
#else
void light() { LIGHT_UP; }
#endif
