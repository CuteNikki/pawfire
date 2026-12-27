shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;
// Rockets, their flash, and sparks as streaks of light. Everything about one comes from which copy it is, and from its rocket.
#include "res://game/sky/colors.gdshaderinc"

global uniform float haze_near;
global uniform float haze_far;

const int MOST = 10;
const int PARTS = 112;
const int SPARKS = 110;
// Where each bursts, and when it went up
uniform vec4 spots[MOST];
// Which kind it is, how far its sparks fly, how long they glow, and which way it is from the camp
uniform vec4 looks[MOST];
// Two for each
uniform vec4 colors[MOST * 2];
uniform float time;
uniform float strength;
uniform float share;

const vec3 TRAIL = vec3(1.0, 0.62396, 0.23840);
const vec3 FLASH = vec3(1.0, 0.88792, 0.68669);
// How long one takes to get up there, in seconds, and how long the light behind it and behind its sparks is
const float RISE = 1.35;
const float RISE_TAIL = 0.156;
const float TAIL = 0.165;
// How fast the air stops them, and how fast they fall
const float DRAG = 2.3;
const float FALL = 2.6;
// How wide each is, in metres
const float ROCKET_WIDE = 1.7;
const float FLASH_WIDE = 12.0;
const float SPARK_WIDE = 2.5;
// Half of the way around, by which spots on a ball get spread evenly
const float GOLDEN = 2.39996;

varying vec2 corner;
varying flat float longer;
varying flat vec3 light;

float hash(float a, float b) { return fract(sin(a * 12.9898 + b * 78.233) * 43758.5453); }

// Which way a spark flies, and how fast next to the fastest
vec3 way_of(int kind, int i, float turned) {
	vec3 right = vec3(-cos(turned), 0.0, sin(turned));
	float turn = float(i) / float(SPARKS) * TAU;
	if (kind == 3) {
		float s = sin(turn);
		return right * s * s * s + vec3(0.0, (13.0 * cos(turn) - 5.0 * cos(2.0 * turn) - 2.0 * cos(3.0 * turn) - cos(4.0 * turn)) / 16.0, 0.0);
	}
	if (kind == 2 && i % 3 != 0) return right * cos(turn) + vec3(0.0, sin(turn) * 0.45, 0.0) + cross(right, vec3(0.0, 1.0, 0.0)) * sin(turn) * 0.9;
	float y = 1.0 - 2.0 * (float(i) + 0.5) / float(SPARKS);
	float inner = kind == 2 || (kind == 1 && i % 3 == 0) ? 0.45 : 0.9 + hash(float(i), turned) * 0.1;
	return vec3(cos(float(i) * GOLDEN) * sqrt(1.0 - y * y), y, sin(float(i) * GOLDEN) * sqrt(1.0 - y * y)) * inner;
}

vec3 flown(vec3 way, float age) { return way * (1.0 - exp(-DRAG * age)) - vec3(0.0, FALL * age * age / 2.0, 0.0); }
vec3 rising(vec3 spot, float age, float sways) {
	float part = max(0.0, age / RISE);
	float aside = sin(part * 14.0 + sways) * 0.35;
	return vec3(spot.x + aside, spot.y * (1.0 - (1.0 - part) * (1.0 - part)), spot.z + aside);
}

void vertex() {
	int rocket = INSTANCE_ID / PARTS;
	int i = INSTANCE_ID % PARTS - 2;
	vec4 spot = spots[rocket];
	vec4 look = looks[rocket];
	int kind = int(look.x);
	float age = time - spot.w;
	float since = age - RISE;
	vec3 head = spot.xyz;
	vec3 end = spot.xyz;
	float bright = 0.0;
	float wide = 0.0;
	light = TRAIL;
	if (i == -2) {
		if (age > 0.0 && since < 0.0 && look.z > 0.0) bright = 0.6;
		wide = ROCKET_WIDE;
		head = rising(spot.xyz, age, spot.x);
		end = rising(spot.xyz, age - RISE_TAIL, spot.x);
	} else if (i == -1) {
		if (since > 0.0 && look.z > 0.0) bright = max(0.0, 1.0 - since * 4.0) * 0.5;
		wide = FLASH_WIDE;
		light = FLASH;
	} else if (since > 0.0 && since < look.z && hash(float(i), 1.0) <= share) {
		vec3 way = way_of(kind, i, look.w) * look.y;
		head += flown(way, since);
		end += flown(way, max(0.0, since - TAIL));
		float left = 1.0 - since / look.z;
		// They crackle at the end
		bright = min(1.0, left * 1.8) * (left < 0.45 ? 0.55 + 0.45 * sin(time * 30.0 + hash(float(i), look.w) * 57.0) : 1.0) * 1.15;
		wide = SPARK_WIDE * (0.55 + left * 0.45);
		light = colors[rocket * 2 + ((kind == 1 || kind == 2) && i % 3 == 0 ? 1 : 0)].rgb;
	}
	bright *= strength;
	vec4 from = VIEW_MATRIX * vec4(head, 1.0);
	vec4 to = VIEW_MATRIX * vec4(end, 1.0);
	light *= bright * (1.0 - smoothstep(haze_near, haze_far, -from.z));
	float radius = wide / 2.0;
	vec2 along = to.xy - from.xy;
	float far = length(along);
	along = far > 0.001 ? along / far : vec2(1.0, 0.0);
	longer = far / max(radius, 0.001);
	bool is_end = VERTEX.x > 0.0;
	// In half widths from the head, with room for the glow at both ends
	corner = vec2(is_end ? longer + 1.0 : -1.0, VERTEX.y * 2.0);
	vec4 at = is_end ? to : from;
	at.xy = from.xy * float(!is_end) + to.xy * float(is_end) + (along * (is_end ? 1.0 : -1.0) + vec2(-along.y, along.x) * corner.y) * radius;
	POSITION = bright > 0.0 ? PROJECTION_MATRIX * at : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float along = clamp(corner.x, 0.0, longer);
	float away = min(1.0, length(corner - vec2(along, 0.0)));
	// Brightest at its head
	float fades = longer > 0.0 ? 1.0 - 0.8 * smoothstep(0.0, 1.0, along / longer) : 1.0;
	ALBEDO = unlit(screen(light * fades * ((1.0 - smoothstep(0.12, 0.34, away)) * 0.9 + pow(1.0 - away, 2.6) * 0.6)));
}
