shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;
// Flakes that each swing on their own way down
#include "res://game/sky/falling.gdshaderinc"

uniform float time;

varying flat vec3 tone;
varying vec2 corner;

void vertex() {
	vec3 seat = INSTANCE_CUSTOM.xyz;
	float t = time * (0.5 + seat.x * 0.7) + seat.z * 40.0;
	vec3 at = fall(seat, vec3(sin(t) * 0.45, 0.0, cos(t * 0.8 + seat.y * 9.0) * 0.45));
	vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
	// Never smaller than a pixel or two
	float size = max(0.035 + seat.y * seat.y * 0.05, -seen.z * 0.0024);
	shows = is_dry(at) ? 0.0 : edge(at) * smoothstep(0.4, 1.4, -seen.z) * 0.95;
	corner = VERTEX.xy * 2.0;
	// Pulled long the faster it goes by
	vec2 way = (VIEW_MATRIX * vec4(velocity, 0.0)).xy;
	float speed = length(way);
	vec2 ahead = speed > 0.0 ? way / speed : vec2(0.0, 1.0);
	float longer = 1.0 + max(0.0, speed - 2.0) * 0.4;
	seen.xy += (ahead * VERTEX.y * longer + vec2(-ahead.y, ahead.x) * VERTEX.x) * size;
	POSITION = shows > 0.0 ? PROJECTION_MATRIX * seen : vec4(2.0, 2.0, 2.0, 1.0);
	tone = unlit(screen(mix(daylight + lamplight_in_snow(at), vec3(1.0), 0.14)));
}

void fragment() {
	ALBEDO = tone;
	ALPHA = shows * (1.0 - smoothstep(0.45, 1.0, length(corner)));
}
