shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// The bottom of the sea where the island's own ground leaves off: the same wet sand in the same light, but it's flat and all alike,
// so all of that is worked out once
#include "res://game/sky/colors.gdshaderinc"
#include "res://game/island/ground.gdshaderinc"

global uniform vec3 sun_light;
global uniform vec3 sun_way;
global uniform vec3 air_above;
global uniform float wetness;
global uniform vec3 haze_color;
global uniform float haze_near;
global uniform float haze_far;

varying flat vec3 color;

void vertex() { color = screen(WET_SAND * (1.0 - wetness * 0.24) * (air_above + sun_light * max(sun_way.y, 0.0))); }

void fragment() { ALBEDO = unlit(mix(color, screen(haze_color), smoothstep(haze_near, haze_far, -VERTEX.z))); }
