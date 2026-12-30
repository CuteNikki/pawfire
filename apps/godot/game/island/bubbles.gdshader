shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Bubbles on a hot spring: each comes up, grows, bursts and leaves a little ring, and then the next one comes up close by. All of it goes
// by the shared clock, so everyone sees the same. INSTANCE_CUSTOM is when each one comes up, how big it gets and how long it takes.
// UV.x is 0 for the square with the bubble, which looks at the camera, and 1 for the one with its ring, which lies on the water.
#include "res://game/island/water.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"
#include "res://game/sky/wind.gdshaderinc"

// When it bursts, as a part of its time, and until when its ring is gone, as after that there's nothing for a while
const float BURSTS = 0.42;
const float ENDS = 0.8;
// How far from its place it may come up, in metres
const float STRAYS = 0.3;
// How much further out its ring gets
const float SPREADS = 2.6;
// How wide the ring's line is, and that around a bubble, as a part of how big those are
const float LINE = 0.09;
const float EDGE = 0.16;

varying vec2 spot;
varying flat vec3 high;
varying flat float shows;
varying flat float is_ring;
// What fires and lamps add to it
varying flat vec3 lit;

vec2 chance(float number) { return fract(sin(vec2(number * 12.9898, number * 78.233)) * 43758.5453) - 0.5; }

void vertex() {
	float turn = air_time * fits(TAU / INSTANCE_CUSTOM.z) / TAU + INSTANCE_CUSTOM.x;
	float age = fract(turn);
	vec2 off = chance(floor(turn) + INSTANCE_CUSTOM.x * 91.0) * 2.0 * STRAYS;
	is_ring = UV.x;
	spot = VERTEX.xz;
	high = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(off.x, 0.0, off.y);
	lit = lamplight_in_water(at);
	float big = INSTANCE_CUSTOM.y;
	if (is_ring < 0.5) {
		// It trembles before it bursts
		float trembles = 1.0 + 0.06 * sin(age * 160.0) * smoothstep(BURSTS * 0.6, BURSTS, age);
		shows = 1.0 - step(BURSTS, age);
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(spot * big * smoothstep(0.0, BURSTS * 0.75, age) * vec2(trembles, 1.0 / trembles), 0.0);
	} else {
		float part = clamp((age - BURSTS) / (ENDS - BURSTS), 0.0, 1.0);
		shows = step(BURSTS, age) * (1.0 - part);
		VERTEX = (VIEW_MATRIX * vec4(at + VERTEX * big * mix(0.9, SPREADS, 1.0 - (1.0 - part) * (1.0 - part)), 1.0)).xyz;
	}
	POSITION = shows > 0.0 ? PROJECTION_MATRIX * vec4(VERTEX, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float away = length(spot);
	float soft = max(fwidth(away), 1e-4);
	float white;
	if (is_ring > 0.5) {
		white = 0.6 * (1.0 - smoothstep(LINE - soft, LINE + soft, abs(away - 1.0 + LINE + soft)));
	} else {
		// The half of a ball that's above the water: clear in the middle, bright where it ends, with a spot of light on top
		vec3 out_there = vec3(spot, sqrt(max(0.0, 1.0 - away * away)));
		float above = dot(out_there, normalize(high));
		float inside = min(1.0 - away, above);
		float rim = 1.0 - smoothstep(EDGE * 0.5, EDGE + soft, inside);
		float glint = 1.0 - smoothstep(0.16, 0.2 + soft, length(spot - vec2(-0.32, 0.5)));
		white = max(mix(0.14, 0.75, rim), glint) * smoothstep(-soft, soft, inside);
	}
	ALBEDO = over_all(under_clouds(FOAM) * (daylight + lit), -VERTEX.z);
	ALPHA = white * shows * (1.0 - smoothstep(18.0, 30.0, -VERTEX.z));
}
