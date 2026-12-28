shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Flames about a metre high on a sheet that faces the camera, with embers above them and smoke: fire.ts and `makeEmbers` of
// Pawfire. Tongues rise, get narrower and come off, in bands from orange on the outside to pale yellow at the core. A corner's
// color says what it's of: red is 0 for the flames, 0.5 for an ember and 1 for a puff of smoke, and green is which one of
// `COUNT` that is. Blue is 1 for those of the smoke that always goes up from a campfire.
#include "res://game/island/glowing.gdshaderinc"
#include "res://game/sky/wind.gdshaderinc"

// How far in front of their middle they are drawn, for them to lick at the wood on this side too
const float AHEAD = 0.24;
const float EMBERS = 18.0;
const float EMBER_SIZE = 0.024;
const vec3 EMBER = vec3(1.0, 0.70588, 0.35294);
const float PUFF_SIZE = 0.17;
const vec3 SMOKE = vec3(0.46667, 0.43922, 0.48627);
// How far a campfire leans over in the wind, and how far embers and steam are carried along by it on their way, in metres. Each goes with
// the wind there was when it rose, so a gust takes one after the other along instead of moving all of them at once.
const float LEANS = 0.95;
const float DRIFTS = 3.2;
const float EMBERS_OFTEN = 0.35;
// Steam from where rain or snow hisses in the embers: how long each puff of it lasts and how much later the next one begins, in
// seconds, how far out in the fire, how high, how wide, how well it covers what's behind it, and what the fire makes of its white.
// All of them have to be gone before `Hisses` can have the next one, which is half of its `EVERY` later.
const float STEAMS = 2.2;
const float STEAM_AFTER = 0.16;
const float STEAM_OUT = 0.26;
const float STEAM_HIGH = 2.9;
const float STEAM_SIZE = 0.44;
const float STEAM_COVERS = 0.5;
const vec3 STEAM_LIT = vec3(1.0, 0.82, 0.66);
const float STEAM = 2.0;
// The smoke of a campfire: how often a puff of it goes all the way up in a second, from where to where, how wide they are at both ends and
// how far they sway, in metres, how far the wind carries them, how much of their way up is left in a storm, and how well they cover
// what's behind them. Wet wood smokes more.
const float SMOKES_OFTEN = 0.15;
const vec2 SMOKE_HIGH = vec2(0.75, 5.4);
const vec2 SMOKE_WIDE = vec2(0.3, 1.5);
const float SMOKE_SWAYS = 0.22;
const float SMOKE_DRIFTS = 8.5;
// It's so light that even a breeze takes it along: 1 would be only as far as that blows
const float SMOKE_LIGHT = 0.55;
const float SMOKE_LOW = 0.45;
const float SMOKE_COVERS = 0.34;
const float SMOKE_WET = 0.16;
const vec3 SMOKE_GRAY = vec3(0.62, 0.6, 0.63);
const float WAFTS = 3.0;

// How large the flames are, and how far along each puff of smoke is, only for a tail: below 0 there are none
uniform float flames = 1.0;
uniform float smokes = -1.0;
// How much faster than a campfire they flicker
uniform float haste = 1.0;
// Whether it's a campfire, out in the wind, how low rain and snow keep it, as a share of its height, and for each fire when it last
// hissed, how much, and on which side
uniform bool is_campfire = false;
uniform float height = 1.0;
uniform vec4 hisses[8];
global uniform vec3 daylight;

varying vec2 spot;
varying flat float kind;
varying flat float beat;
varying float shows;
// How hard the wind pulls at it, and for steam how much of its time is over
varying flat float blow;

// How hard it blew so many seconds ago
float carried_by(vec2 at, float ago) { return is_campfire ? blows_at(at, air_time - ago) : 0.0; }

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 up = MODEL_MATRIX[1].xyz;
	float size = length(up);
	vec3 look = normalize(CAMERA_POSITION_WORLD - middle);
	kind = COLOR.r;
	beat = middle.x * 3.7 + middle.z * 2.3;
	spot = UV;
	shows = 1.0;
	blow = is_campfire ? min(blows_at(middle.xz, air_time), 1.6) : 0.0;
	vec3 downwind = vec3(WIND_WAY.x, 0.0, WIND_WAY.y);
	if (kind < 0.25) {
		size *= flames * height;
		middle += look * size * AHEAD;
		up = normalize(normalize(up) + downwind * blow * (LEANS + 0.2 * sin(air_time * fits(5.3) + beat)));
		// Seen from above it leans back, or there'd be next to nothing of it
		up = normalize(up - look * dot(up, look) * 0.6);
		vec3 right = normalize(cross(up, look));
		VERTEX = middle + (right * VERTEX.x + up * VERTEX.y) * size;
	} else {
		vec3 at;
		float wide;
		if (kind < 0.75) {
			// Embers rise and go around in circles that get wider
			float i = COLOR.g * EMBERS;
			float age = fract(air_time * EMBERS_OFTEN + COLOR.g);
			float angle = i * 2.4 + air_time * fits(0.8);
			at = vec3(cos(angle) * 0.35 * age, 0.26 + age * 2.6, sin(angle) * 0.35 * age) + downwind * carried_by(middle.xz, age / EMBERS_OFTEN) * age * DRIFTS;
			shows = size * flames;
			wide = EMBER_SIZE;
		} else if (COLOR.b > 0.5) {
			float age = fract(air_time * SMOKES_OFTEN + COLOR.g + beat);
			float way = COLOR.g * TAU * 3.0 + beat;
			// Slower the higher it gets, as it cools down
			float risen = age * (1.5 - 0.5 * age);
			float carried = carried_by(middle.xz, age / SMOKES_OFTEN);
			float storm = smoothstep(0.15, 1.3, carried);
			at = vec3(sin(way + age * 5.0), 0.0, cos(way * 1.7 + age * 4.0)) * SMOKE_SWAYS * (0.3 + age) * (1.0 + storm);
			// It begins at the tips of the flames, wherever those are
			float from = SMOKE_HIGH.x * height * (1.0 - 0.45 * storm);
			at.y = mix(from, SMOKE_HIGH.y, risen * mix(1.0, SMOKE_LOW, storm));
			at += downwind * (blow * LEANS * from + pow(carried, SMOKE_LIGHT) * pow(age, 1.25) * SMOKE_DRIFTS);
			// Hard wind has it gone sooner
			shows = smoothstep(0.0, 0.18, age) * smoothstep(mix(1.0, 0.75, storm), mix(0.35, 0.2, storm), age) * (SMOKE_COVERS + SMOKE_WET * (1.0 - height)) * min(size, 1.0);
			wide = mix(SMOKE_WIDE.x, SMOKE_WIDE.y, sqrt(age)) * 2.0;
			kind = WAFTS;
			beat += COLOR.g * 40.0;
			blow = age;
		} else if (is_campfire) {
			vec4 hiss = hisses[INSTANCE_ID];
			float i = COLOR.g * 5.0;
			float age = (air_time - hiss.x - i * STEAM_AFTER) / STEAMS;
			float side = hiss.z + (i - 2.0) * 0.35;
			at = vec3(sin(side), 0.0, cos(side)) * STEAM_OUT * (1.0 + age * 0.5) + vec3(sin(i * 2.1 + age * 3.0) * 0.13, 0.12 + age * STEAM_HIGH * (0.6 + 0.2 * i), 0.0);
			at += downwind * carried_by(middle.xz, max(age, 0.0) * STEAMS) * pow(max(age, 0.0), 1.4) * DRIFTS;
			shows = age > 0.0 && age < 1.0 ? smoothstep(0.0, 0.1, age) * smoothstep(1.0, 0.25, age) * STEAM_COVERS * (0.5 + 0.5 * hiss.y) * step(0.01, hiss.y) * min(size, 1.0) : 0.0;
			wide = STEAM_SIZE * (0.45 + age * 1.3) * (0.7 + 0.3 * hiss.y) * 2.0;
			kind = STEAM;
			beat += i * 5.0;
			blow = age;
		} else {
			float i = COLOR.g * 5.0;
			float age = (smokes + 0.2 - i * 0.14) / 0.9;
			at = vec3(sin(i * 2.1 + age * 3.0) * 0.05, 0.06 + age * 0.55, cos(i * 2.6) * 0.03);
			shows = age > 0.0 && age < 1.0 ? 0.75 * (1.0 - age) : 0.0;
			wide = PUFF_SIZE * (0.7 + age * 1.2);
		}
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), look));
		VERTEX = shows > 0.0 ? middle + at + (right * VERTEX.x + cross(look, right) * VERTEX.y) * wide : vec3(0.0);
	}
	VERTEX = (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	vec3 at = fract(p.xyx * 0.1031);
	at += dot(at, at.yzx + 33.33);
	return fract((at.x + at.y) * at.z);
}
float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}
// How far inside a flame of some size this is, below 0 outside of it
float flame(float size, float speed) {
	float time = air_time * haste + beat;
	vec2 at = vec2(spot.x, spot.y / size);
	float up = clamp(at.y, 0.0, 1.0);
	float rising = noise(vec2(at.x * 2.4 + 7.0, at.y * 2.6 - time * speed)) - 0.5;
	float fine = noise(vec2(at.x * 5.5, at.y * 5.0 - time * speed * 1.7)) - 0.5;
	// It sways more the higher up it is
	float x = at.x / size + (rising * 0.75 + fine * 0.45) * up + sin(time * 1.9 + at.y * 3.0) * 0.07 * up;
	// The wind tears at it
	x += (sin(time * 9.1 - at.y * 7.0) * 0.1 + (fine + rising) * 0.35) * blow * up;
	// Round at the bottom, widest low down, and pointed at the top, with tongues of different heights next to each other
	float wide = 0.58 * sqrt(smoothstep(0.01, 0.2, at.y)) * pow(max(0.0, 1.0 - up), 0.85);
	wide += (noise(vec2(at.x * 4.0 + 3.0, at.y * 1.6 - time * speed * 0.9)) - 0.5) * 0.42 * smoothstep(0.1, 0.55, up) * (1.0 - up * 0.6);
	// Nothing at all past its ends, and less and less towards its top, for a tongue there to have a tip instead of being cut off
	float past = max(0.0, at.y - 0.55) / 0.45;
	return wide - abs(x) - past * past * 0.5 - (1.0 - smoothstep(0.0, 0.03, at.y)) * 0.3;
}
float inside(float value) {
	float soft = max(fwidth(value), 1e-4);
	return smoothstep(-soft, soft, value);
}

void fragment() {
	if (kind > STEAM - 0.5) {
		// Curls that come apart, instead of a ball
		float curls = noise(spot * 2.2 + vec2(beat, -blow * 3.0)) * 0.6 + noise(spot * 5.0 + vec2(beat, -blow * 5.0)) * 0.4;
		float soft = 1.0 - min(1.0, dot(spot, spot));
		bool wafts = kind > WAFTS - 0.5;
		// The fire shines on what's right above it
		vec3 lit = wafts ? max(daylight, STEAM_LIT * mix(0.6, 0.12, smoothstep(0.0, 0.5, blow))) * SMOKE_GRAY : mix(max(daylight, STEAM_LIT * (0.75 - 0.45 * blow)), vec3(1.0), 0.3);
		ALBEDO = unlit(screen(lit));
		ALPHA = shows * smoothstep(0.0, 0.75, soft - (1.0 - curls) * (0.25 + 0.5 * blow)) * left_in_haze(-VERTEX.z);
	} else if (kind > 0.25) {
		bool is_ember = kind < 0.75;
		float round_edge = inside(1.0 - length(spot));
		ALBEDO = unlit(is_ember ? EMBER : screen(linear_of(SMOKE) * daylight));
		ALPHA = round_edge * shows * left_in_haze(-VERTEX.z);
	} else {
		float outer = inside(flame(0.95, 1.5));
		if (outer <= 0.0) discard;
		// The outer half of the bands goes along with the flame in the middle
		float core = flame(0.5, 1.2);
		vec3 color = mix(vec3(0.91, 0.32, 0.12), vec3(0.98, 0.5, 0.16), smoothstep(0.75, 0.1, spot.y));
		color = mix(color, vec3(1.0, 0.67, 0.22), inside(flame(0.72, 1.35)));
		color = mix(color, vec3(1.0, 0.86, 0.42), inside(core));
		color = mix(color, vec3(1.0, 0.97, 0.78), inside(core - 0.2 - spot.y * 0.5));
		ALBEDO = unlit(color);
		ALPHA = outer * 0.95 * left_in_haze(-VERTEX.z);
	}
}
