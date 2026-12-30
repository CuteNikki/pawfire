shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Small lights that shine by themselves and twinkle a little, each in its own time, with a soft glow around them that's added to
// what's behind: fairy-lights.ts of Pawfire. Both are on one sheet that faces the camera. A copy's color is that of the light,
// and INSTANCE_CUSTOM is the size of the bulb and of its glow in metres, when it twinkles, and which way it only shines, as a turn
// around y, or -10 for all ways. The size of the glow is below 0 for those that never make way for the player.
#include "res://game/island/glowing.gdshaderinc"
#include "res://game/island/see_through.gdshaderinc"
#include "res://game/sky/wind.gdshaderinc"
global uniform float dark;

// How much of their glow is left by day
const float BY_DAY = 0.14;
const float HANGS = 3.0;
const float BENDS = 4.0;
// How much of it is left right in front of the camera, and from how far away on it's all there, in metres. A few glows on top of each
// other there would be one white spot.
const float BY_CAMERA = 0.12;
const float ALL_FROM = 4.0;
// How much of what's behind it a glow covers, as a share of how bright it is. If it were only added to that, all of those on a string that's
// seen along its way would be one white spot.
const float COVERS = 0.6;
// Bulbs are a little taller than wide
const float TALL = 1.25;
// How far the trees around the lighthouse stand from its lamp, in metres
const float PAST_TREES = 6.0;

varying vec2 spot;
varying flat vec3 bulb;
varying flat vec3 glow;
varying flat float core;
varying flat float left_there;
varying flat float tall;
varying flat float in_haze;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	// How far the wind may take it is where it would be turned, along with what it moves with and where that is: see fairy_lights.gd
	float loose = MODEL_MATRIX[1].x;
	if (loose > 0.0) at += string_blown(at.xz, loose, air_time);
	float how = MODEL_MATRIX[1].y;
	vec3 from = MODEL_MATRIX[0].xyz;
	if (how > BENDS - 0.5) at += tree_blown((at - from).xz, from.y, air_time);
	else if (how > HANGS - 0.5) at += hung_blown(at - from, from, air_time);
	vec3 middle = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float bulb_size = INSTANCE_CUSTOM.x;
	float wide = max(abs(INSTANCE_CUSTOM.y) * 0.5, bulb_size * TALL);
	float shown = INSTANCE_CUSTOM.y < 0.0 ? 1.0 : 1.0 - hidden_at(-middle, 0.5, 0.0);
	// Those on a tree go along with it
	shown *= COLOR.a;
	left_there = shown;
	// Next to that is how far away its glow can still be seen in any haze, in metres, or 0 if it's lost in there like everything else
	in_haze = 1.0 - smoothstep(haze_near, max(haze_far, MODEL_MATRIX[2].x), -middle.z);
	vec3 way = normalize(CAMERA_POSITION_WORLD - at);
	// From above, they are as round as they are wide
	tall = sqrt(mix(TALL * TALL, 1.0, way.y * way.y));
	core = bulb_size / wide;
	spot = VERTEX.xy;
	float beat = INSTANCE_CUSTOM.z;
	vec3 color = COLOR.rgb;
	bulb = color * (0.86 + 0.24 * sin(air_time * fits(1.7) + beat));
	glow = color * mix(BY_DAY, 1.0, dark) * (0.8 + 0.3 * sin(air_time * fits(1.7) + beat)) * shown * 0.5;
	glow *= mix(BY_CAMERA, 1.0, smoothstep(0.5, ALL_FROM, -middle.z));
	if (INSTANCE_CUSTOM.w > -9.0) {
		// Less and less from the side
		glow *= smoothstep(0.45, 0.95, dot(vec3(sin(INSTANCE_CUSTOM.w), 0.0, cos(INSTANCE_CUSTOM.w)), way));
	}
	// In front of its bulb, and of what that is in, which would hide half of it
	float ahead = 0.15;
	// Where fog has swallowed that, and the trees next to it, they would only be holes in the glow
	if (MODEL_MATRIX[2].x > 0.0) ahead = mix(ahead, PAST_TREES, pow(1.0 - left_in_haze(-middle.z), 3.0));
	middle *= 1.0 - ahead / max(0.5, -middle.z);
	VERTEX = shown > 0.0 ? middle + vec3(VERTEX.xy * wide, 0.0) : vec3(0.0);
}

void fragment() {
	float away = length(spot);
	vec3 around = screen(glow * pow(max(1.0 - away, 0.0), 2.4)) * in_haze;
	float soft = max(fwidth(away), 1e-4);
	float inside = 1.0 - smoothstep(core - soft, core + soft, length(spot * vec2(1.0, 1.0 / tall)));
	inside *= core > 0.0 ? left_there * left_in_haze(-VERTEX.z) : 0.0;
	ALBEDO = unlit(min(around + screen(bulb) * inside, 1.0));
	ALPHA = max(inside, max(around.r, max(around.g, around.b)) * COVERS);
}
