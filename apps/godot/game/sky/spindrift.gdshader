shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;
// Loose snow that a blizzard chases along: long veils right above the ground that go up and down with it, thicker in the gusts
#include "res://game/sky/falling.gdshaderinc"
#include "res://game/sky/wind.gdshaderinc"
#include "res://game/island/ground.gdshaderinc"

global uniform float air_time;
global uniform float haze_near;
global uniform float haze_far;

// How long and how high a veil is, in metres, how wide it still is for someone who looks along the wind, how far away it has to be
// from the camera, and how well it covers what's behind it
const vec2 LONG = vec2(3.0, 6.5);
const vec2 HIGH = vec2(0.35, 0.95);
const float WIDE = 1.6;
const vec2 AWAY = vec2(1.6, 4.0);
const float COVERS = 0.5;

varying vec2 spot;
varying flat float beat;
varying flat vec3 tone;

void vertex() {
	vec3 seat = INSTANCE_CUSTOM.xyz;
	vec2 middle = fall(seat, vec3(0.0)).xz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 along = vec3(WIND_WAY.x, 0.0, WIND_WAY.y);
	along *= mix(LONG.x, LONG.y, seat.y) * (dot(along, right) < 0.0 ? -1.0 : 1.0);
	vec3 at = vec3(middle.x, 0.0, middle.y) + (along + right * WIDE) * VERTEX.x;
	float ground = height_at(at.xz);
	at.y = ground + (VERTEX.y + 0.5) * mix(HIGH.x, HIGH.y, fract(seat.y * 7.0));
	vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
	// Not over the water, and under no roof
	bool is_gone = height_at(middle) < 0.1 || is_dry(vec3(middle.x, height_at(middle) + 0.1, middle.y));
	shows = is_gone ? 0.0 : edge(vec3(middle.x, 0.0, middle.y)) * smoothstep(AWAY.x, AWAY.y, -seen.z) * (1.0 - smoothstep(haze_near, haze_far, -seen.z)) * (0.25 + 0.9 * gust_at(middle, air_time)) * COVERS;
	spot = vec2(VERTEX.x * 2.0, VERTEX.y + 0.5);
	beat = seat.x * 60.0;
	POSITION = is_gone ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * seen;
	tone = unlit(screen(mix(daylight, vec3(1.0), 0.14)));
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

void fragment() {
	// Drawn out along the wind, and torn into strands towards its top
	float strands = noise(vec2(spot.x * 1.6 + beat, spot.y * 7.0 + beat)) * 0.65 + noise(vec2(spot.x * 4.0 + beat, spot.y * 17.0)) * 0.35;
	float ends = 1.0 - spot.x * spot.x;
	float high = smoothstep(0.0, 0.12, spot.y) * (1.0 - spot.y);
	ALBEDO = tone;
	ALPHA = shows * ends * ends * high * smoothstep(0.15 + spot.y * 0.4, 0.85, strands) * 1.6;
}
