shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// The dots and the ring that show where the player's snowball would go: light with a dark edge, for one of them to stand out from
// snow, sand, grass and dirt, by day and at night
#include "res://game/sky/colors.gdshaderinc"
global uniform vec3 daylight;
// How thick a dot or the ring's own round is, from its middle, in metres, and whether it's the ring
uniform float radius = 0.034;
uniform bool is_ring = false;
const vec3 CORE = vec3(1.0, 0.87137, 0.65837);
const vec3 EDGE = vec3(0.04374, 0.01938, 0.01444);
// How much of the radius the edge takes, but never less than so many of the pixels that are drawn. Half of the pixels are left out in
// lower quality, and either of the two colors would vanish. The whole radius has at least this many of them.
const float EDGED = 0.2;
const float EDGE_PIXELS = 1.1;
const float PIXELS = 2.4;
// It's no part of the world, so it stays bright at night, but for this much of it
const float DARKENS = 0.35;

// Which way the ring goes here, nothing for dots, and where the edge begins and how large a pixel is as a share of the radius
varying vec3 along;
varying vec2 edge;

void vertex() {
	float scale = length(MODEL_MATRIX[0].xyz);
	float pixel = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float drawn = max(radius * scale, PIXELS * pixel);
	along = is_ring ? normalize(mat3(MODELVIEW_MATRIX) * vec3(VERTEX.z, 0.0, -VERTEX.x)) : vec3(0.0);
	float thicker = drawn / scale - radius;
	VERTEX += NORMAL * thicker;
	// It lies on the ground, however thick it is
	if (is_ring) VERTEX.y += thicker;
	edge = vec2(1.0 - max(EDGED, EDGE_PIXELS * pixel / drawn), pixel / drawn);
}

void fragment() {
	// Seen from the side of the ring's round, wherever the camera is
	vec3 eye = normalize(VIEW - along * dot(VIEW, along));
	float facing = dot(NORMAL, eye);
	float from_middle = sqrt(max(0.0, 1.0 - facing * facing));
	float is_edge = smoothstep(edge.x - edge.y * 0.5, edge.x + edge.y * 0.5, from_middle);
	ALBEDO = unlit(screen(mix(CORE * mix(vec3(1.0), daylight, DARKENS), EDGE, is_edge)));
	ALPHA = 0.9;
}
