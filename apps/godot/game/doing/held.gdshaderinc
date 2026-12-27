// What characters hold, along with the line around it, which is the same shape inside out, a little bigger. CUSTOM0 has the
// number of a corner's color, which kind of the ones below it is, and two more numbers. Before it, `#define` what's needed:
// - ROD: bends and slides out.
// - CATCH: has a skin, or shoelaces.
// - DROPPED: lies around, and parts of it may be in a puddle.
#include "res://game/light.gdshaderinc"

const int PLAIN = 0;
const int INSIDE = 1;
const int LINE = 2;
const int SKIN = 3;
const int LACE = 4;
const int LACE_LINE = 5;
const vec3 INK = vec3(0.02415763, 0.01444384, 0.02955684);

// All linear
uniform vec3 palette[12];
// How wide the line is, in the size of the shape
uniform float line = 0.0066;
// Whether there are any lines: 1 or 0, as in the settings
global uniform float lines;
// What the fire did to it, outside and where it was bitten into, and how much it shines by itself
uniform vec3 browned = vec3(1.0);
uniform vec3 browned_inside = vec3(1.0);
uniform vec3 gleams = vec3(0.0);

varying flat vec3 tint;
varying flat int kind;

#ifdef ROD
// The same numbers as in game/doing/fishing_rod.gd
const int PARTS = 9;
const int PER_SLIDE = 3;
const float PART = 1.15 / 9.0;
// How far it's bent, and how far the two pieces that slide out of the first one are out, from 0 to 1
uniform float bend = 0.0;
uniform vec2 slid = vec2(1.0);
#endif

#ifdef DROPPED
// How far some spots along it are in a puddle, in metres, or below 0, from `ends.x` to `ends.y` along z. What's further in than
// this is up to the water there, which shows it.
const int SPOTS = 9;
const float SHOWN = 0.035;
uniform float wet[9];
uniform vec2 ends = vec2(0.0, 1.0);
varying float into;
#endif

#ifdef CATCH
const vec3 DOWN = vec3(0.0, -1.0, 0.0);
// Which skin it has: see `skin_color`, or below 0 for its picture
uniform int skin = 0;
uniform sampler2D picture : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform float air_time;
// Which way shoelaces hang out of the shoe, seen from that, and where their ends swing to, in metres
uniform vec3 laces_out = vec3(0.0, 1.0, 0.0);
uniform vec3 laces_swing = vec3(0.0);
varying vec2 place;

// 1 where a value is above an edge, softened by a pixel
float above(float value, float edge) {
	float soft = max(fwidth(value) * 0.7, 1e-5);
	return smoothstep(edge - soft, edge + soft, value);
}
// The color of a spot on a skin, from -1 at its tail to 1 at its mouth, and from -1 at its belly to 1: SHAPES in catches.ts
vec3 skin_color(float along, float up) {
	vec3 a = palette[0];
	vec3 b = palette[1];
	vec3 c = palette[2];
	if (skin < 0) return linear(texture(picture, vec2(along, up) * 0.5 + 0.5).rgb);
	if (skin == 0) return mix(mix(c, b, above(up, 0.05)), a, above(up, 0.35)); // minnow
	if (skin == 1) return mix(c, mix(b, a, above(sin(along * 11.0 + 0.8), 0.45)), above(up, -0.45)); // perch
	if (skin == 2) return mix(c, mix(b, a, above(sin(along * 17.0 + up * 4.0), 0.3)), above(up, 0.1)); // mackerel
	if (skin == 3) { // clownfish: three white bands that bulge towards its mouth
		float bent = along + up * up * 0.16;
		float band = min(min(abs(bent - 0.42), abs(bent + 0.18) - 0.03), abs(bent + 0.74));
		return mix(b, mix(c, a, above(band, 0.135)), above(band, 0.09));
	}
	if (skin == 4) return mix(c, mix(b, a, above(sin(along * 9.0) * sin(up * 9.0), 0.55)), above(up, -0.2)); // pufferfish
	if (skin == 5) return mix(mix(c, b, above(up, 0.02)), a, above(up, 0.15)); // tuna
	return mix(c, mix(b, a, above(sin(along * 14.0) * sin(up * 12.0), 0.4)), above(up, -0.4)); // goldfish
}

// Where a shoelace is so far from its beginning, in metres: over the edge of the shoe, and then down
vec3 hangs(vec3 from, vec3 out_of, float far, float long_all, float beat) {
	float part = far / long_all;
	float over = 0.06 * (1.0 - exp(-far * 22.0));
	vec3 flutter = vec3(sin(beat - part * 9.0), 0.0, cos(beat * 1.1 - part * 9.0)) * length(laces_swing) * 0.12 * part;
	vec3 to_side = laces_swing * part * part + flutter;
	return from + out_of * over + DOWN * max(far - over * 0.5 - length(to_side) * 0.3, 0.0) + to_side;
}
#endif

void vertex() {
	kind = int(CUSTOM0.g + 0.5);
	tint = palette[int(CUSTOM0.r + 0.5)];
	if (kind == LINE) VERTEX += NORMAL * line;
#ifdef DROPPED
	float along = clamp((VERTEX.z - ends.x) / (ends.y - ends.x), 0.0, 1.0) * float(SPOTS - 1);
	int before = min(int(along), SPOTS - 2);
	into = mix(wet[before], wet[before + 1], along - float(before));
#endif
#ifdef CATCH
	place = CUSTOM0.ba;
	if (kind == LACE || kind == LACE_LINE) {
		float size = length(MODEL_MATRIX[0].xyz);
		vec3 from = (MODEL_MATRIX * vec4(CUSTOM1.xyz, 1.0)).xyz;
		vec3 out_of = normalize(mat3(MODEL_MATRIX) * laces_out);
		float far = CUSTOM0.a * size;
		float beat = air_time * 11.0 + CUSTOM0.b * 2.0;
		vec3 at = hangs(from, out_of, far, 0.6 * size, beat);
		vec3 way = normalize(hangs(from, out_of, far + 0.01, 0.6 * size, beat) - at);
		vec3 side = normalize(cross(way, vec3(0.6, 0.1, 0.8)));
		vec3 facing = side * NORMAL.x + cross(way, side) * NORMAL.z;
		at += facing * (CUSTOM1.a + (kind == LACE_LINE ? line : 0.0)) * size;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
		NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * facing);
	}
#endif
#ifdef ROD
	// Piece by piece, more and more of the bend towards the tip. Those that are still inside of another one are thinner.
	int own = int(CUSTOM0.b + 0.5);
	vec2 middle = vec2(0.0);
	float turned = 0.0;
	float thick = 1.0;
	for (int i = 1; i <= own; i++) {
		float out_by = i < PER_SLIDE ? 1.0 : (i < PER_SLIDE * 2 ? slid.x : slid.y);
		if (i % PER_SLIDE == 0) thick *= 0.6 + 0.4 * out_by;
		middle += vec2(-sin(turned), cos(turned)) * PART * out_by;
		turned += bend * 6.0 * float(i) / float(PARTS * (PARTS - 1));
	}
	float s = sin(turned);
	float c = cos(turned);
	VERTEX.xy *= thick;
	VERTEX.yz = middle + vec2(VERTEX.y * c - VERTEX.z * s, VERTEX.y * s + VERTEX.z * c);
	NORMAL.yz = vec2(NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
#endif
	if (lines == 0.0 && (kind == LINE || kind == LACE_LINE)) VERTEX = vec3(0.0);
}

void fragment() {
#ifdef DROPPED
	if (into > SHOWN) discard;
#endif
	BEGIN;
	if (kind == LINE || kind == LACE_LINE) {
		paint = vec3(0.0);
		glow = INK;
	} else {
		paint = tint;
#ifdef CATCH
		if (kind == SKIN) paint = skin_color(place.x, place.y);
#endif
		paint *= kind == INSIDE ? browned_inside : browned;
		glow = gleams;
	}
}

void light() { LIGHT_UP; }
