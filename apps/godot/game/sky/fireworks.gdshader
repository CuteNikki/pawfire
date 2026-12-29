shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;
// Rockets, the light and the smoke where they burst, and sparks with the trail each leaves on its way. Everything about one comes
// from which copy it is, and from its rocket. The mesh is a ribbon from the head of a trail to its end, see `Fireworks.make_ribbon`.
#include "res://game/sky/colors.gdshaderinc"

global uniform float haze_near;
global uniform float haze_far;

const int MOST = 48;
const int PARTS = 152;
const int SPARKS = 144;
// The others of its parts
const int ROCKET = 0;
const int FLASH = 1;
const int HALO = 2;
const int SMOKE = 3;
const int OTHERS = 8;
// Where each bursts, and when it went up
uniform vec4 spots[MOST];
// Which kind it is, how far its sparks fly, how long they glow, and which way it is from the camp
uniform vec4 looks[MOST];
// Two for each. The first one's last number says whether its sparks change from one to the other.
uniform vec4 colors[MOST * 2];
uniform float time;
uniform float strength;
uniform float share;
// 1 for those who don't want anything to flicker
uniform float calm;

// As in `Fireworks`
const int PEONY = 0;
const int CHRYSANTHEMUM = 1;
const int DOUBLE = 2;
const int WILLOW = 3;
const int CRACKLE = 4;
// For each kind: how long its trails are, in seconds, how fast the air stops its sparks, how fast they fall, and how wide they are
// in metres, with the glow around them
const vec4 WAYS[5] = {
	vec4(0.30, 2.5, 5.0, 1.5), vec4(0.62, 2.1, 5.0, 1.3), vec4(0.30, 2.5, 5.0, 1.5), vec4(1.25, 1.5, 7.5, 1.1), vec4(0.34, 2.4, 5.0, 1.2)
};
const vec3 GOLD = vec3(1.0, 0.50, 0.14);
const vec3 HOT = vec3(1.0, 0.86, 0.62);
// How long one takes to get up there, and how long its trail is, in seconds
const float RISE = 1.5;
const float RISE_TAIL = 0.45;
const float ROCKET_WIDE = 1.1;
// How big the first light, the glow in the sky and the smoke are, next to how far the sparks fly
const float FLASH_WIDE = 0.75;
const float HALO_WIDE = 1.9;
const float SMOKE_WIDE = 0.85;
// The smoke is there until so many seconds after the sparks went out, and how far the wind takes it, in m/s
const float SMOKE_STAYS = 2.0;
const vec3 DRIFTS = vec3(1.6, 0.25, 0.9);
// By how much one turns further around than the one before, for all to be spread evenly
const float GOLDEN = 2.39996;
// The part of its life in which a spark crackles, and how often it's another picture, by the second
const float CRACKLES = 0.5;
const float FLICKERS = 22.0;

// In half widths: how far behind the head, and to the side. For what's round, from its middle.
varying vec2 corner;
// 0 at the head of a trail to 1 at its end
varying float behind;
varying flat vec3 light;
// How white its middle is, how much its trail glitters, and any number for that. What's round has a negative one instead.
varying flat vec3 looks_like;

float hash(float a, float b) { return fract(sin(a * 12.9898 + b * 78.233) * 43758.5453); }

// Which way a spark flies, and how fast next to the fastest
vec3 way_of(int kind, int i, float turned) {
	float n = float(i);
	float any = hash(n, turned);
	float y = 1.0 - 2.0 * (n + 0.5) / float(SPARKS);
	vec3 way = vec3(cos(n * GOLDEN) * sqrt(1.0 - y * y), y, sin(n * GOLDEN) * sqrt(1.0 - y * y));
	// Not in lines
	way = normalize(way + (vec3(any, hash(n, turned + 1.0), hash(n, turned + 2.0)) - 0.5) * 0.16);
	if (kind == DOUBLE && i % 3 == 0) return way * mix(0.36, 0.44, any);
	if (kind == WILLOW || kind == CHRYSANTHEMUM) return way * mix(0.72, 1.0, any) + vec3(0.0, kind == WILLOW ? 0.25 : 0.0, 0.0);
	return way * mix(0.86, 1.0, any);
}

vec3 flown(vec3 way, float age, vec4 how) {
	float slowed = (1.0 - exp(-how.y * age)) / how.y;
	return way * slowed * how.y - vec3(0.0, how.z * (age - slowed) / how.y, 0.0);
}
vec3 rising(vec3 spot, float age) {
	float left = 1.0 - clamp(age / RISE, 0.0, 1.0);
	float aside = sin(left * 9.0 + spot.x) * 0.5 * left;
	return vec3(spot.x + aside, spot.y * (1.0 - left * left), spot.z + aside);
}

void vertex() {
	int rocket = INSTANCE_ID / PARTS;
	int part = INSTANCE_ID % PARTS;
	int i = part - OTHERS;
	vec4 spot = spots[rocket];
	vec4 look = looks[rocket];
	vec3 own = colors[rocket * 2].rgb;
	int kind = int(look.x);
	float since = time - spot.w - RISE;
	behind = VERTEX.x;
	float bright = 0.0;
	float wide = 0.0;
	bool is_round = false;
	light = GOLD;
	looks_like = vec3(0.6, 0.8, float(part));
	vec3 head = spot.xyz;
	vec3 here = head;
	// Where it was a moment before that, which is the way the ribbon goes
	vec3 before = here;
	if (part == ROCKET) {
		float age = since + RISE;
		if (age > 0.0 && since < 0.0) bright = 0.8 * smoothstep(0.0, 0.3, age);
		wide = ROCKET_WIDE;
		head = rising(spot.xyz, age);
		here = rising(spot.xyz, age - RISE_TAIL * behind);
		before = rising(spot.xyz, age - RISE_TAIL * behind - 0.03);
	} else if (i < 0) {
		is_round = true;
		if (since > 0.0) {
			float left = max(0.0, 1.0 - since / look.z);
			if (part == FLASH) {
				bright = exp(-since * 9.0) * mix(0.7, 0.3, calm);
				wide = look.y * FLASH_WIDE * (1.0 + since * 2.0);
				light = mix(own, HOT, 0.75);
			} else if (part == HALO) {
				bright = 0.085 * left * left * min(1.0, since * mix(12.0, 3.0, calm));
				wide = look.y * HALO_WIDE;
				light = own;
				here.y -= since * 1.5;
			} else {
				// Lit up by its sparks as long as they glow
				float n = float(part);
				float stays = clamp(1.0 - since / (look.z + SMOKE_STAYS), 0.0, 1.0);
				vec3 aside = vec3(hash(n, look.w), hash(n, look.w + 3.0), hash(n, look.w + 5.0)) - 0.5;
				bright = smoothstep(0.1, 1.2, since) * stays * (0.006 + 0.016 * left);
				wide = look.y * SMOKE_WIDE * (1.0 + since * 0.16) * (0.8 + 0.5 * hash(n, look.w + 9.0));
				here += aside * look.y * 1.5 * (1.0 - exp(-since * 2.0)) + DRIFTS * since;
				light = mix(own, vec3(0.75, 0.72, 0.8), 0.55);
			}
		}
	} else {
		float n = float(i);
		// Each goes out in its own time
		float lasts = look.z * mix(0.72, 1.0, hash(n, look.w + 7.0));
		if (since > 0.0 && since < lasts && hash(n, 1.0) <= share) {
			vec4 how = WAYS[kind];
			vec3 way = way_of(kind, i, look.w) * look.y;
			bool is_inner = kind == DOUBLE && i % 3 == 0;
			float then = max(0.0, since - how.x * behind);
			head += flown(way, since, how);
			here += flown(way, then, how);
			before += flown(way, then - 0.03, how);
			float left = 1.0 - since / lasts;
			vec4 other = colors[rocket * 2 + 1];
			light = is_inner ? other.rgb : mix(own, other.rgb, other.a * smoothstep(0.35, 0.55, since / lasts));
			// White-hot at first
			float heat = exp(-since * 3.5);
			light = mix(light, HOT, heat * 0.8);
			// All of them are in one spot at first, which would be nothing but white
			bright = min(1.0, left * 2.2) * 1.35 * mix(0.07, 1.0, smoothstep(0.0, 0.42, since));
			wide = how.w * (0.72 + left * 0.28) * mix(0.55, 1.0, smoothstep(0.0, 0.3, since));
			looks_like = vec3(0.45 + 0.4 * heat, 0.0, n);
			if (kind == WILLOW) { looks_like.y = 0.95; bright *= 0.9; }
			if (kind == CHRYSANTHEMUM) looks_like.y = 0.45;
			if (kind == CRACKLE && left < CRACKLES) {
				// Falls apart into little lights that go on and off
				float turn = floor(time * FLICKERS);
				float on = step(0.62, hash(n + turn * 0.37, look.w));
				bright = mix(on * 2.6, 0.7, calm) * min(1.0, left * 4.0);
				light = mix(HOT, light, 0.25);
				vec3 aside = vec3(hash(n, turn), hash(n, turn + 11.0), hash(n, turn + 23.0)) - 0.5;
				aside *= 3.0 * (1.0 - left / CRACKLES) * (1.0 - calm);
				here += aside;
				before += aside;
				head += aside;
				// Dots without a trail
				bright *= 1.0 - 0.9 * behind;
				wide *= 1.5;
			}
		}
	}
	bright *= strength;
	vec4 at = VIEW_MATRIX * vec4(here, 1.0);
	light *= bright * (1.0 - smoothstep(haze_near, haze_far, -at.z));
	float radius = wide / 2.0;
	if (is_round) {
		looks_like = vec3(0.0, 0.0, -1.0);
		corner = vec2(VERTEX.z > 0.5 ? -1.0 : behind * 2.0 - 1.0, VERTEX.y);
		at.xy += corner * radius;
	} else {
		vec4 from = VIEW_MATRIX * vec4(head, 1.0);
		vec2 along = (at - VIEW_MATRIX * vec4(before, 1.0)).xy;
		float far = length(along);
		along = far > 0.0001 ? along / far : vec2(0.0, 1.0);
		// Thinner towards its end
		float thin = 1.0 - 0.7 * behind;
		// The first row of the ribbon is in front of the head, for its glow
		corner = vec2(VERTEX.z > 0.5 ? -1.0 : length(at.xy - from.xy) / max(radius, 0.001), VERTEX.y);
		at.xy += (along * VERTEX.z + vec2(-along.y, along.x) * VERTEX.y * thin) * radius;
	}
	POSITION = bright > 0.001 ? PROJECTION_MATRIX * at : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec3 color;
	if (looks_like.z < 0.0) {
		float away = max(0.0, 1.0 - length(corner));
		color = light * away * away * (3.0 - 2.0 * away);
	} else {
		float side = abs(corner.y);
		float at_head = max(0.0, 1.0 - length(corner));
		// The trail: a fine line with a bit of glow, that burns out behind the head
		float fades = (1.0 - behind) * (1.0 - behind) * step(0.0, corner.x);
		float line = (1.0 - smoothstep(0.05, 0.36, side)) + 0.22 * (1.0 - side) * (1.0 - side);
		float cell = floor(corner.x * 1.6);
		float glitters = mix(1.0, 0.25 + 1.9 * pow(hash(cell, looks_like.z), 3.0), looks_like.y * smoothstep(0.04, 0.3, behind));
		float core = 1.0 - smoothstep(0.1, 0.42, length(corner));
		color = light * (line * fades * 0.75 * glitters + at_head * at_head * 0.55 + core * 0.7);
		color += vec3(dot(light, vec3(0.4))) * looks_like.x * core;
	}
	ALBEDO = unlit(screen(color));
}
