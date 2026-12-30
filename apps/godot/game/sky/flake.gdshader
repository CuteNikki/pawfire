shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled, skip_vertex_transform;
// Leaves, petals, blades of grass and grains that fly, land and lie there for a while. The columns of a copy's place say how it
// began, as particles.gd writes them: how fast it goes, then when it began, after how long it lands and which way it faces, then
// how far over it is, how fast it tumbles, and which kind of thing it is with its size.
#define LAMBERT
#define ONE_ROUND
#define IN_THE_AIR
#include "res://game/light.gdshaderinc"

uniform float time;

// As KINDS in particles.gd: how quickly it stops in the air, how fast it falls in the end, how long it lies there
const vec3 FLIES[] = { vec3(0.6, 6.0, 0.1), vec3(3.2, 1.5, 1.2), vec3(3.4, 0.5, 2.5), vec3(2.4, 0.48, 7.0) };
const vec3 SIZES[] = { vec3(0.045, 0.08, 0.045), vec3(0.06, 0.05, 0.24), vec3(0.09, 0.08, 0.12), vec3(0.14, 0.13, 0.22) };
#include "res://game/sky/wind.gdshaderinc"
const float SHRINKS = 0.6;
const float GROWS = 0.25;
// How long it takes until it's as bright as the ground it lies on, in seconds
const float SETTLES = 0.3;
// Leaves and petals go from side to side on their way down: how fast, how far in metres, and how far over they lean
const float SWINGS = 2.6;
const float ASIDE = 0.24;
const float LEANS = 0.9;
// They get smaller from this far away on until there's nothing left of them, in metres: no further than trees lose any
const vec2 TOO_FAR = vec2(13.0, 20.0);

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 when = MODEL_MATRIX[1].xyz;
	vec3 turns = MODEL_MATRIX[2].xyz;
	int kind = int(turns.z);
	vec3 flies = FLIES[kind];
	bool floats = kind > 1;
	float age = time - when.x;
	float flown = min(age, when.y);
	float rested = age - flown;
	in_air = 1.0 - min(1.0, rested / SETTLES);
	stays_green = in_air * green_of(COLOR.rgb);
	float left = min(1.0, 1.0 - (rested - flies.z) / SHRINKS);
	if (age < 0.0 || left <= 0.0) VERTEX = vec3(0.0, 0.0, 1e4);
	else {
		// The wind takes it along as fast as when it began
		vec3 goes = vec3(WIND_WAY.x * COLOR.a, -flies.y, WIND_WAY.y * COLOR.a);
		float slowed = 1.0 - exp(-flies.x * flown);
		vec3 at = MODEL_MATRIX[3].xyz + goes * flown + (speed - goes) * slowed / flies.x;
		float yaw = when.z;
		float pitch = turns.x + turns.y * flown;
		if (floats) {
			float swing = SWINGS * flown + yaw;
			at.xz += vec2(cos(yaw), sin(yaw)) * sin(swing) * ASIDE * slowed;
			pitch = cos(swing) * LEANS;
			yaw += turns.y * 0.12 * flown;
		}
		// Down flat, on whichever side is closer
		if (rested > 0.0) pitch = mix(pitch, round(pitch / PI) * PI, 1.0 - exp(-10.0 * rested));
		vec3 spot = VERTEX * SIZES[kind] * fract(turns.z) * 2.0 * left * (floats ? min(1.0, age / GROWS) : 1.0);
		spot.yz = vec2(spot.y * cos(pitch) - spot.z * sin(pitch), spot.y * sin(pitch) + spot.z * cos(pitch));
		spot.xz = vec2(spot.x * cos(yaw) + spot.z * sin(yaw), spot.z * cos(yaw) - spot.x * sin(yaw));
		spot *= 1.0 - smoothstep(TOO_FAR.x, TOO_FAR.y, distance(at, CAMERA_POSITION_WORLD));
		VERTEX = (VIEW_MATRIX * vec4(at + spot, 1.0)).xyz;
	}
	NORMAL = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
}

void fragment() {
	BEGIN;
	// Lit like the ground, whichever way it's turned
	NORMAL = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	paint = COLOR.rgb;
}

void light() { LIGHT_UP; }
