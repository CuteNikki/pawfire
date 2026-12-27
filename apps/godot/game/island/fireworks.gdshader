shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Rockets, their sparks and the tails of those. One copy is one rocket: its basis has how far its sparks fly in x of its first
// column, and which way is to the right for whoever is at the camp as the third. INSTANCE_CUSTOM is how long ago it went up in
// seconds, how long its sparks glow, what it looks like, and a number of its own. Its color is that of most sparks, and alpha
// picks that of the others. A corner's UV2 is which spark it's of, and which part of its tail.
#include "res://game/island/glowing.gdshaderinc"
global uniform float dark;

const float RISES = 1.35;
const float SPARKS = 110.0;
const float TAIL = 4.0;
const float BEHIND = 0.055;
const float DRAG = 2.3;
const float FALLS = 2.6;
const vec3 COLORS[6] = { vec3(1.0, 0.42327, 0.02416), vec3(1.0, 0.04667, 0.10702), vec3(0.04667, 0.33716, 1.0), vec3(0.09306, 0.72306, 0.12214), vec3(0.45079, 0.10702, 1.0), vec3(1.0, 0.71569, 0.33245) };
// What the looks of a rocket are, by its number
const int DOUBLE = 1;
const int RING = 2;
const int HEART = 3;

varying vec2 spot;
varying flat vec3 shines;

float any_of(float i) { return fract(sin(i * 12.9898) * 43758.5453); }

vec3 way_of(int looks, float i, vec3 right) {
	float share = i / SPARKS;
	float turn = share * 6.2831853;
	bool is_third = int(i) % 3 == 0;
	if (looks == HEART) {
		float s = sin(turn);
		return right * s * s * s + vec3(0.0, (13.0 * cos(turn) - 5.0 * cos(2.0 * turn) - 2.0 * cos(3.0 * turn) - cos(4.0 * turn)) / 16.0, 0.0);
	}
	if (looks == RING && !is_third) return right * cos(turn) + vec3(0.0, sin(turn) * 0.45, 0.0) + cross(right, vec3(0.0, 1.0, 0.0)) * sin(turn) * 0.9;
	// Evenly in all directions
	float y = 1.0 - 2.0 * ((i + 0.5) / SPARKS);
	float around = i * 2.3999632;
	float inner = looks == RING || (looks == DOUBLE && is_third) ? 0.45 : 0.9 + any_of(i) * 0.1;
	return vec3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y)) * inner;
}

void vertex() {
	vec3 burst = MODEL_MATRIX[3].xyz;
	float reach = length(MODEL_MATRIX[0].xyz);
	vec3 right = normalize(MODEL_MATRIX[2].xyz);
	float time = INSTANCE_CUSTOM.x;
	float glows = INSTANCE_CUSTOM.y;
	int looks = int(INSTANCE_CUSTOM.z + 0.5);
	float i = UV2.x;
	float k = UV2.y;
	float bright = 0.0;
	float size = 0.0;
	vec3 at = burst;
	vec3 color = COLOR.rgb;
	if (time < RISES) {
		// Slower and slower the higher it gets
		float n = i * TAIL + k;
		if (n < 14.0 && time > 0.0) {
			float part = max(0.0, (time - n * 0.012) / RISES);
			float sways = sin(part * 14.0 + INSTANCE_CUSTOM.w) * 0.35;
			at = vec3(burst.x + sways, burst.y * (1.0 - (1.0 - part) * (1.0 - part)), burst.z + sways);
			color = vec3(1.0, 0.62396, 0.23840);
			bright = (1.0 - n / 14.0) * 0.6;
			size = 1.7 - n * 0.08;
		}
	} else {
		float since = time - RISES;
		float age = since - k * BEHIND;
		if (age >= 0.0 && since < glows) {
			float left = 1.0 - age / glows;
			at += way_of(looks, i, right) * reach * (1.0 - exp(-DRAG * age)) - vec3(0.0, FALLS * age * age / 2.0, 0.0);
			if ((looks == DOUBLE || looks == RING) && int(i) % 3 == 0) color = COLORS[int(COLOR.a * 6.0) % 6];
			// They crackle at the end
			float flickers = left < 0.45 ? 0.55 + 0.45 * sin(air_time * 30.0 + any_of(i + 7.0) * 57.0) : 1.0;
			bright = min(1.0, left * 1.8) * flickers * (k > 0.5 ? 0.4 * (1.0 - k / TAIL) : 1.15);
			size = 2.5 * (0.55 + left * 0.45) * (1.0 - k * 0.13);
		}
	}
	bright *= smoothstep(0.2, 0.6, dark);
	shines = color * bright;
	spot = VERTEX.xy;
	VERTEX = bright > 0.01 ? (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.xy * size * 0.5, 0.0) : vec3(0.0);
}

void fragment() {
	float away = min(1.0, length(spot));
	float core = 1.0 - smoothstep(0.12, 0.34, away);
	ALBEDO = unlit(screen(shines * (core * 0.9 + pow(1.0 - away, 2.6) * 0.6)) * left_in_haze(-VERTEX.z));
}
