shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;
// Drops as thin streaks along the way they fall
#include "res://game/sky/falling.gdshaderinc"

const vec3 WATER = vec3(0.8, 0.88, 0.95);
const vec3 GRAY = vec3(0.7);
// Half as wide as a streak is, and what a pixel takes a metre away, in metres
const float WIDE = 0.009;
const float PIXEL = 0.0011;

varying flat vec3 tone;

void vertex() {
	vec3 seat = INSTANCE_CUSTOM.xyz;
	vec3 at = fall(seat, vec3(0.0));
	tone = unlit(screen(mix(WATER * (daylight + lamplight(at)), GRAY, 0.12)));
	vec3 along = normalize(velocity);
	vec3 look = at - CAMERA_POSITION_WORLD;
	float far = length(look);
	// Never thinner than a pixel, only fainter
	float wide = max(WIDE, far * PIXEL);
	shows = is_dry(at) ? 0.0 : edge(at) * min(1.0, WIDE / wide + 0.25) * smoothstep(0.6, 1.8, far) * 0.62;
	vec3 across = normalize(cross(along, look));
	at += along * VERTEX.y * (0.5 + seat.x * 0.35) + across * VERTEX.x * wide;
	POSITION = shows > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	ALBEDO = tone;
	ALPHA = shows * smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.8, UV.y);
}
