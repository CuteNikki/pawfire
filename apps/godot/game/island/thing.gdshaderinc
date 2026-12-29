// Everything made by hand: tents, shelters, logs and whatever stands there in a season, along with the lines around it, which are
// the same shape inside out, a little bigger. Each corner has its color in CUSTOM0, and there in alpha which kind it is, for a
// whole camp to be drawn at once. Before it, `#define` what's needed:
// - CLEAR: may be between the camera and the player, and gives way to them. That costs a lot on phones.
// - CLOTH: tents, with what's printed on them.
// - LETTERS: signs, with the names of places on them.
// - FESTIVE: pictures, flags and balloons, and a pine with snow of its own.
// - LOOSE: some of it hangs, and swings in the wind. The last number in CUSTOM1 says so, after where a corner is, seen from what it
//   hangs on: see `ThingShape`.
#include "res://game/light.gdshaderinc"
#include "res://game/island/settled.gdshaderinc"
#include "res://game/island/see_through.gdshaderinc"

// What there is of each kind, in the order of KINDS in tools/bakery/things.ts: how steep snow still lies on it, or below 0 for none,
// how close to the player it gives way and how much wider, or 0 for never, and how much it shines by itself
const vec4 KINDS[26] = {
	vec4(0.5, 0.5, 0.0, 0.0), // snowy
	vec4(-1.0, 0.5, 0.0, 0.0), // bare
	vec4(0.5, 1.0, 0.0, 0.0), // snowy floor
	vec4(-1.0, 0.0, 0.0, 0.0), // stays
	vec4(0.25, 0.12, 0.0, 0.0), // sticks, ropes and flaps of a tent
	vec4(-1.0, 0.5, 0.0, 0.0), // shines
	vec4(-1.0, 0.15, 0.06, 0.0), // line
	vec4(-1.0, 1.0, 0.02, 0.0), // line floor
	vec4(-1.0, 0.05, 0.06, 0.0), // line tent
	vec4(-1.0, 0.0, 0.0, 0.0), // line stays
	vec4(-1.0, 0.5, 0.0, 0.55), // glows
	vec4(-1.0, 0.5, 0.0, 0.12), // glimmers
	vec4(0.5, 0.0, 0.0, 0.0), // snowy stays
	vec4(-1.0, 0.0, 0.0, 0.0), // coals
	vec4(0.0, 0.12, 0.0, 0.0), // cloth
	vec4(-1.0, 0.12, 0.0, 0.0), // back wall
	vec4(0.5, 0.5, 0.0, 0.0), // picture
	vec4(0.5, 0.5, 0.0, 0.12), // snowy glimmers
	vec4(-1.0, 0.5, 0.0, 0.0), // capped
	vec4(-1.0, 0.0, 0.0, 0.0), // shines stays
	vec4(-1.0, 0.5, 0.0, 0.0), // gleams
	vec4(0.5, 0.5, 0.0, 0.0), // flag
	vec4(-1.0, 0.5, 0.0, 0.0), // grin
	vec4(-1.0, 0.0, 0.0, 0.35), // ghost
	vec4(-1.0, 0.5, 0.0, 0.0), // writing
	vec4(-1.0, 1.0, 0.0, 0.0) // bare floor
};
const int SHINES = 5;
const int LINE = 6;
const int LINE_STAYS = 9;
const int COALS = 13;
const int CLOTHS = 14;
const int BACK_WALL = 15;
const int PICTURE = 16;
const int CAPPED = 18;
const int SHINES_STAYS = 19;
const int GLEAMS = 20;
const int FLAG = 21;
const int WRITING = 24;
// The widest line there is, in metres, which a corner has as 1
const float WIDEST = 0.02;
const vec3 INK = vec3(0.02415763, 0.01444384, 0.02955684);
// Lines are gone once they are thinner than this share of a pixel. Up to there they flickered, as pixels either have a black line or
// not: so from `WHOLE` pixels on, they get thinner and take on the color of wood, which most things have.
const float THINNEST = 0.35;
const float WHOLE = 1.1;
const vec3 WOOD = vec3(0.19, 0.10, 0.055);
const float USUAL_LINE = 0.011;
const vec3 HOT = vec3(1.0, 0.25415209, 0.04231141);
const vec3 COLD = vec3(0.02315337, 0.01599629, 0.01850022);
// How much a gleam on a balloon shines by itself
const float GLEAM = 0.264;

// How much each fire burns, from 0 to 1
uniform float burning[8];
// How many real pixels there are in one that people can make out, as on phones
uniform float fineness = 1.0;
// Whether there are any lines: 1 or 0, as in the settings
global uniform float lines;

varying vec3 tint;
varying flat vec4 does;
varying flat int kind;
// How much of a line is still ink
varying float inked;
#ifdef CLOTH
#include "res://game/sky/wind.gdshaderinc"
global uniform float air_time;
varying vec2 spot;
// Where a spot of the cloth is, seen from the tent, which way the tent is turned, and how hard it blows there for its shade
varying vec2 hangs;
varying flat vec3 hung;

// Half as wide as a tent is, how high, and half as deep, in metres, and how far past that its ropes go
const vec3 TENT = vec3(1.7, 2.3, 1.75);
const vec2 ROPES = vec2(0.05, 1.1);
const int BARE_TENT = 4;
const int LINE_TENT = 8;
// How far the wind presses the cloth in on its side and draws it out on the other one, how much of that comes and goes, how high
// the ripples are that run over it, and how far the ropes tremble, in metres
const float BILLOWS = 0.13;
const float BREATHES = 0.3;
const float RIPPLES = 0.05;
const float TREMBLES = 0.03;
// On calm days nobody could tell how it bulges by its shade, so it isn't worked out up to here
const float UNSEEN = 0.25;
// How much further away the lines of blown cloth are than they look, in metres: their corners aren't where the cloth has its own, and
// between them they would come through it
const float LINES_BEHIND = 0.02;

// How loose the cloth is at a spot: it's tied at its poles and pegged to the ground
float loose_at(vec2 at) { return sin(clamp(at.x / TENT.x, 0.0, 1.0) * PI) * sin(clamp(at.y / TENT.z * 0.5 + 0.5, 0.0, 1.0) * PI); }
// How far the wind pushes all of a side out of its place where it's loosest, straight away from the roof: for how hard and which way
// it blows, seen from the tent
float pushed(float side, float blow, vec2 way) { return blow * BILLOWS * (way.x * side + BREATHES * sin(air_time * fits(2.6) + side)); }
// How high the ripples stand on the cloth. They are in its shade only: where one hid the next, seen at a flat angle, there was a
// black line along it as around everything that's in front of something.
float rippled(vec2 at, float blow, vec2 way) {
	float down = clamp(at.x / TENT.x, 0.0, 1.0);
	float loose = loose_at(at);
	float ripple = sin(at.y * 4.5 * sign(way.y + 0.01) - air_time * fits(8.3) + down * 2.0) + 0.6 * sin(down * 7.0 - air_time * fits(11.0) + at.y * 1.7);
	return loose * blow * ripple * RIPPLES * (0.4 + 0.6 * loose);
}
float billow(vec2 at, float side, float blow, vec2 way) { return loose_at(at) * pushed(side, blow, way) + rippled(at, blow, way); }
// Which way a spot of the cloth faces as it bulges, in the world, for the light to show it. Its corners are too far apart for that:
// the shade had their shape.
vec3 bulged(vec3 faces) {
	const float NEXT = 0.05;
	vec3 right = vec3(hung.x, 0.0, hung.y);
	vec3 ahead = vec3(-hung.y, 0.0, hung.x);
	vec2 way = vec2(dot(right.xz, WIND_WAY), dot(ahead.xz, WIND_WAY));
	float side = sign(hangs.x);
	vec2 at = vec2(abs(hangs.x), hangs.y);
	vec2 steeper = (vec2(billow(at + vec2(NEXT, 0.0), side, hung.z, way), billow(at + vec2(0.0, NEXT), side, hung.z, way)) - billow(at, side, hung.z, way)) / NEXT;
	vec3 down_there = normalize(right * side * TENT.x - vec3(0.0, TENT.y, 0.0));
	vec3 off = right * side * TENT.y + vec3(0.0, TENT.x, 0.0);
	return normalize(faces - sign(dot(faces, off)) * (down_there * steeper.x * TENT.x / length(TENT.xy) + ahead * steeper.y));
}
#endif
#ifdef FESTIVE
#define LOOSE
#endif
#ifdef LOOSE
#include "res://game/sky/wind.gdshaderinc"
global uniform float air_time;
const float HANGS = 3.0;
#endif
#ifdef LETTERS
uniform sampler2D letters : filter_linear_mipmap_anisotropic;
const vec3 WRITTEN = vec3(0.06847817, 0.02842604, 0.01444384);
varying vec2 spot;
#endif
#ifdef FESTIVE
// Whether all of it is a tree that bends in the wind, with its foot where it is
uniform bool is_tree = false;
#ifdef CLEAR
// How much of all of it is gone as the camera is in it, from 0 to 1: see game/island/out_of_branches.gd
uniform float left_out = 0.0;
#endif
uniform sampler2DArray pictures : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 spot;

const float FLAG_WIDE = 1.2;
// How a balloon leans over in the wind, in radians, and up to where, and what a string between two spots has in CUSTOM1.w
const float LEANS = 0.5;
const float LEANS_MOST = 0.9;
const float STRING = 2.0;
// How a flag moves in the wind: along it, up, and to its front
vec3 flying(vec2 at, float blow) {
	float loose = at.x / FLAG_WIDE;
	float wave = sin(at.x * 6.5 - air_time * fits(4.2) + at.y * 1.4) * 0.085 + sin(at.x * 3.1 - air_time * fits(2.3)) * 0.05;
	// It cracks in a storm, and hangs a little in a lull
	wave += sin(at.x * 9.5 - air_time * fits(12.6) + at.y * 2.0) * 0.06 * min(blow, 1.5);
	float hangs = 0.03 + 0.16 * exp(-blow * 6.0);
	return vec3(at.x * -0.03 - loose * hangs * 0.4, -loose * loose * hangs * 1.3 + sin(at.x * 5.0 - air_time * fits(3.4)) * 0.02 * loose, wave * pow(max(loose, 0.0), 0.8));
}
mat3 turned(vec3 by) {
	vec3 s = sin(by);
	vec3 c = cos(by);
	return mat3(vec3(c.z, s.z, 0.0), vec3(-s.z, c.z, 0.0), vec3(0.0, 0.0, 1.0)) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c.x, s.x), vec3(0.0, -s.x, c.x)) * mat3(vec3(c.y, 0.0, -s.y), vec3(0.0, 1.0, 0.0), vec3(s.y, 0.0, c.y));
}
// The top of the present that balloons are tied to
const vec3 TIED = vec3(0.0, 0.3, 0.0);
#endif

// Snow stays where it lies on what swings, see game/island/plant.gdshaderinc
#if defined(FESTIVE) || defined(LOOSE)
#define SNOW_SWAYS
varying vec3 rests_at;
#define SNOW_AT rests_at
#else
#define SNOW_AT stands_at
#endif

// Where a corner is after the wind, and how wide the line there is. Of what stands closer than a pixel, nothing is left.
void vertex() {
	kind = int(CUSTOM0.a + 0.5);
	inked = 1.0;
	does = KINDS[kind];
	tint = CUSTOM0.rgb;
#ifdef SNOW_SWAYS
	rests_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
#ifdef CLOTH
	spot = UV;
	vec3 blown = vec3(0.0);
	float behind = 0.0;
	hung = vec3(0.0);
	if (wind > 0.0 && (kind == CLOTHS || kind == LINE_TENT || kind == BARE_TENT || kind == BACK_WALL)) {
		vec3 middle = MODEL_MATRIX[3].xyz;
		float blow = blows_at(middle.xz, air_time);
		// Which way it blows, seen from the tent
		vec2 way = vec2(dot(MODEL_MATRIX[0].xz, WIND_WAY), dot(MODEL_MATRIX[2].xz, WIND_WAY));
		if (abs(VERTEX.z) > TENT.z + ROPES.x) {
			float part = clamp((abs(VERTEX.z) - TENT.z - ROPES.x) / (ROPES.y - ROPES.x), 0.0, 1.0);
			float beat = sign(VERTEX.x) * 1.3 + sign(VERTEX.z) * 2.1;
			blown = vec3(way.x + sin(air_time * fits(13.0) + beat), 0.3 * sin(air_time * fits(9.7) + beat), way.y) * sin(part * PI) * TREMBLES * blow;
		} else if (kind == BACK_WALL) {
			float up = clamp(VERTEX.y / TENT.y, 0.0, 1.0);
			float loose = sin(up * PI) * max(0.0, 1.0 - abs(VERTEX.x) / max(TENT.x * (1.0 - up), 0.05));
			blown.z = loose * pushed(1.0, blow, way.yx);
		} else {
			float side = sign(VERTEX.x);
			vec2 at = vec2(abs(VERTEX.x), VERTEX.z);
			float out_by = loose_at(at) * pushed(side, blow, way);
			vec3 off = normalize(vec3(side * TENT.y, TENT.x, 0.0));
			blown = off * out_by;
			if (kind == LINE_TENT) behind = LINES_BEHIND * blow * sqrt(max(loose_at(at), 0.0));
			if (kind == CLOTHS) {
				hangs = VERTEX.xz;
				hung = vec3(normalize(MODEL_MATRIX[0].xz), max(blow - UNSEEN, 0.0));
			}
		}
	}
#endif
#ifdef LETTERS
	spot = UV;
#endif
#ifdef FESTIVE
	spot = UV;
	if (kind == PICTURE) tint.r += INSTANCE_CUSTOM.x;
	if (is_tree) {
		vec3 by = tree_blown(MODEL_MATRIX[3].xz, VERTEX.y * length(MODEL_MATRIX[1].xyz), air_time);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * by / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	} else if (INSTANCE_CUSTOM.y > 0.0) {
		// Copies that hang so far below something, which is so high up in a tree
		vec3 top = MODEL_MATRIX[3].xyz + normalize(MODEL_MATRIX[1].xyz) * INSTANCE_CUSTOM.y;
		vec3 by = hung_blown(top, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - top, air_time) + tree_blown(top.xz, INSTANCE_CUSTOM.z, air_time);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * by;
	}
	if (kind == FLAG) {
		vec3 front = NORMAL * CUSTOM1.z;
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), front));
		// As hard as at its pole, for all of it
		float blow = blows_at((MODEL_MATRIX * vec4(VERTEX - right * CUSTOM1.x, 1.0)).xz, air_time);
		vec3 by = flying(CUSTOM1.xy, blow);
		float along = (flying(CUSTOM1.xy + vec2(0.01, 0.0), blow).z - by.z) * 100.0;
		float up = (flying(CUSTOM1.xy + vec2(0.0, 0.01), blow).z - by.z) * 100.0;
		VERTEX += right * by.x + vec3(0.0, by.y, 0.0) + front * by.z;
		NORMAL = normalize(front - right * along - vec3(0.0, up, 0.0)) * CUSTOM1.z;
	} else if (CUSTOM1.w > HANGS - 0.5) {
		// Below
	} else if (CUSTOM1.w > STRING - 0.5) {
		VERTEX += string_blown(VERTEX.xz, CUSTOM1.x, air_time);
	} else if (CUSTOM1.w > 0.5 && CUSTOM1.x * CUSTOM1.x + CUSTOM1.y * CUSTOM1.y > 0.0) {
		// A balloon. Shapes without these numbers have 0, 0, 0 and 1 here.
		float i = CUSTOM1.z;
		float blow = min(blows_at(MODEL_MATRIX[3].xz, air_time), 2.0);
		vec2 lean = vec2(dot(MODEL_MATRIX[0].xz, WIND_WAY), dot(MODEL_MATRIX[2].xz, WIND_WAY)) / length(MODEL_MATRIX[1].xyz) * min(blow * (LEANS + 0.16 * sin(air_time * fits(5.2) + i * 1.9)), LEANS_MOST);
		mat3 sways = turned(vec3(CUSTOM1.y + lean.y + sin(air_time * fits(0.9) + i * 1.7) * 0.05, sin(air_time * fits(0.35) + i * 2.1) * 0.35, -CUSTOM1.x - lean.x + sin(air_time * fits(0.7) + i * 2.6) * 0.06));
		VERTEX = sways * (VERTEX - TIED) + TIED;
		NORMAL = sways * NORMAL;
	}
#endif
#ifdef LOOSE
	if (CUSTOM1.w > HANGS - 0.5) {
		vec3 from = mat3(MODEL_MATRIX) * CUSTOM1.xyz;
		vec3 by = hung_blown((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - from, from, air_time);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * by / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	}
#endif
	if (kind >= LINE && kind <= LINE_STAYS) {
		float away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
		float pixel = 2.0 * away * fineness / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		// Back in the thing itself: other corners of the same triangle may still be close enough
		inked = smoothstep(THINNEST, WHOLE, USUAL_LINE / pixel);
		VERTEX += NORMAL * CUSTOM0.r * WIDEST * inked;
		// Nothing is left of a triangle with all of its corners in one spot
		if (lines == 0.0) VERTEX = vec3(0.0);
	}
#ifdef CLOTH
	// Its shadow is that of cloth without any wind, so Godot has to look for that where it would hang then
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX + blown, 1.0);
	POSITION = PROJECTION_MATRIX * seen;
	if (behind > 0.0) {
		vec4 further = PROJECTION_MATRIX * (seen - vec4(0.0, 0.0, behind, 0.0));
		POSITION.z = further.z / further.w * POSITION.w;
	}
#endif
}

#ifdef CLOTH
// Canvas, seam, trim and patch of each tent: see STYLES in tent.ts of Pawfire
const vec3 CANVAS[4] = { vec3(0.822786, 0.672443, 0.401978), vec3(0.291771, 0.391572, 0.226966), vec3(0.693872, 0.351533, 0.132868), vec3(0.386429, 0.502886, 0.552011) };
const vec3 SEAM[4] = { vec3(0.552011, 0.391572, 0.187821), vec3(0.165132, 0.238398, 0.114435), vec3(0.462077, 0.205079, 0.059511), vec3(0.212231, 0.313989, 0.361307) };
const vec3 TRIM[4] = { vec3(0.479320, 0.116971, 0.068478), vec3(0.822786, 0.693872, 0.434154), vec3(0.114435, 0.212231, 0.238398), vec3(0.584078, 0.254152, 0.084376) };
const vec3 PATCH[4] = { vec3(0.274677, 0.381326, 0.201556), vec3(0.693872, 0.323143, 0.104616), vec3(0.863157, 0.693872, 0.391572), vec3(0.806952, 0.651406, 0.371238) };
const vec3 STITCH = vec3(0.964686, 0.896269, 0.760525);

// How much of a pixel this wide is within `half` of the middle of a line
float drawn(float away, float half_wide, float pixel) { return clamp((half_wide - abs(away)) / max(pixel, 0.001) + 0.5, 0.0, 1.0) * min(1.0, half_wide * 2.0 / max(pixel, 0.001)); }
// Stitches so long along a line, with one every `every`: all the same once they are too small to see
float dashed(float along, float on, float every, float pixel) {
	float at = abs(mod(along, every) - on * 0.5);
	at = min(at, every - at);
	return mix(clamp((on * 0.5 - at) / max(pixel, 0.001) + 0.5, 0.0, 1.0), on / every, smoothstep(every * 0.3, every * 0.8, pixel));
}
// The strips of canvas, a band along the ridge and the ground, and where it was mended, on a sheet of 2048 by 1024
vec3 printed(int style, vec2 uv) {
	vec2 at = vec2(uv.x * 2048.0, (1.0 - uv.y) * 1024.0);
	vec2 pixel = max(fwidth(at), 0.001);
	vec3 color = CANVAS[style];
	float seam = 0.0;
	float row = clamp(floor(at.y / 256.0 + 0.5), 1.0, 3.0) * 256.0;
	seam = drawn(at.y - row, 2.5, pixel.y);
	seam = max(seam, max(drawn(at.y - row + 13.0, 1.5, pixel.y), drawn(at.y - row - 13.0, 1.5, pixel.y)) * dashed(at.x + 1.5, 15.0, 22.0, pixel.x));
	color = mix(color, SEAM[style], seam);
	float side = abs(uv.x - 0.5) * 2048.0;
	float trim = max(drawn(side, 0.035 * 2048.0, pixel.x), clamp((side - 0.45 * 2048.0) / pixel.x + 0.5, 0.0, 1.0));
	color = mix(color, TRIM[style], trim);
	float stitch = max(drawn(side - 0.028 * 2048.0, 1.5, pixel.x), drawn(side - 0.457 * 2048.0, 1.5, pixel.x)) * dashed(at.y, 14.0, 25.0, pixel.y);
	color = mix(color, CANVAS[style], stitch);
	// A patch over a hole
	vec2 from = at - vec2((style % 2 == 0 ? 0.27 : 0.76) * 2048.0, 0.63 * 1024.0);
	vec2 turn = vec2(cos(0.16), sin(0.16));
	from = vec2(from.x * turn.x + from.y * turn.y, from.y * turn.x - from.x * turn.y);
	vec2 half_size = vec2(39.0, 50.7);
	float soft = max(pixel.x, pixel.y);
	vec2 inside = clamp((half_size - abs(from)) / soft + 0.5, 0.0, 1.0);
	color = mix(color, PATCH[style], inside.x * inside.y);
	vec2 frame = half_size - 7.0;
	bool is_within = abs(from.x) < frame.x + 2.0 && abs(from.y) < frame.y + 2.0;
	float edge = max(drawn(abs(from.x) - frame.x, 2.0, soft) * dashed(from.y, 10.0, 19.0, soft), drawn(abs(from.y) - frame.y, 2.0, soft) * dashed(from.x, 10.0, 19.0, soft));
	return mix(color, STITCH, is_within ? edge : 0.0);
}
// How close to a line from one spot to another
float to_line(vec2 at, vec2 from, vec2 to) {
	vec2 way = to - from;
	return length(at - from - way * clamp(dot(at - from, way) / dot(way, way), 0.0, 1.0));
}
// The wall at the back, laced up in the middle, on a sheet of 512 by 512
vec3 laced(int style, vec2 uv) {
	vec2 at = vec2(uv.x, 1.0 - uv.y) * 512.0;
	float soft = max(max(fwidth(at.x), fwidth(at.y)), 0.001);
	float line = max(drawn(at.x - 256.0, 2.0, soft), drawn(at.y - 470.0, 2.0, soft));
	if (at.y > 146.0 && at.y < 480.0) {
		vec2 one = vec2(at.x - 256.0, mod(at.y - 150.0, 34.0));
		line = max(line, drawn(min(to_line(one, vec2(-12.0, 0.0), vec2(12.0, 17.0)), to_line(one, vec2(12.0, 0.0), vec2(-12.0, 17.0))), 2.0, soft));
	}
	return mix(CANVAS[style], SEAM[style], line);
}
#endif

void fragment() {
	BEGIN;
#ifdef CLEAR
	if (does.y > 0.0) SEE_THROUGH_AT(does.y, does.z, stands_at);
#ifdef FESTIVE
	if (left_out > dots_at(FRAGCOORD.xy)) discard;
#endif
#endif
	if (kind >= LINE && kind <= LINE_STAYS) {
		paint = WOOD * (1.0 - inked);
		glow = INK * inked;
	} else if (kind == SHINES || kind == SHINES_STAYS) {
		paint = vec3(0.0);
		glow = tint;
	} else if (kind == COALS) {
		paint = vec3(0.0);
		glow = mix(COLD, HOT, burning[int(tint.r + 0.5)]);
	} else {
		paint = tint;
		glow = tint * does.w;
#ifdef CLOTH
		if (kind == CLOTHS) paint = printed(int(tint.r + 0.5), spot);
		if (kind == BACK_WALL) paint = laced(int(tint.r + 0.5), spot);
#endif
#ifdef LETTERS
		if (kind == WRITING) paint = mix(tint, WRITTEN, texture(letters, spot).r);
#endif
#ifdef FESTIVE
		if (kind == PICTURE) {
			// Alpha is how much light gets through a skin, up to 0.6, and 1 where there's a hole in it
			vec4 seen_there = texture(pictures, vec3(spot, floor(tint.r + 0.5)));
			paint = linear(seen_there.rgb);
			glow = mix(linear(vec3(1.0, 0.4157, 0.0784) * min(1.0, seen_there.a / 0.6)), paint, smoothstep(0.65, 0.95, seen_there.a)) * 0.75;
		}
		if (kind == GLEAMS) glow = vec3(GLEAM);
#endif
		if (snow_cover > 0.0) {
			float faces = dot(normalize(NORMAL), VIEW_MATRIX[1].xyz);
			if (does.x >= 0.0) paint = snowy(paint, faces, SNOW_AT, does.x);
#ifdef FESTIVE
			if (kind == CAPPED) paint = snow_capped(paint, faces, SNOW_AT, spot.x);
#endif
		}
#ifdef CLOTH
		if (kind == CLOTHS && hung.z > 0.0) NORMAL = mat3(VIEW_MATRIX) * bulged(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
#endif
	}
}

void light() { LIGHT_UP; }
