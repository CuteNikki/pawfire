shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// The dots and the ring that show where the player's snowball would go: light with a dark edge, for one of them to stand out from
// snow, sand, grass and dirt, by day and at night
#include "res://game/sky/colors.gdshaderinc"
global uniform vec3 daylight;
const vec3 CORE = vec3(1.0, 0.87137, 0.65837);
const vec3 EDGE = vec3(0.04374, 0.01938, 0.01444);
// Where the edge begins, as how much something faces the camera there
const vec2 EDGED = vec2(0.45, 0.65);
// It's no part of the world, so it stays bright at night, but for this much of it
const float DARKENS = 0.35;

void fragment() {
	ALBEDO = unlit(screen(mix(EDGE, CORE * mix(vec3(1.0), daylight, DARKENS), smoothstep(EDGED.x, EDGED.y, dot(NORMAL, VIEW)))));
	ALPHA = 0.9;
}
