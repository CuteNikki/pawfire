// For what shines by itself, such as flames and small lights: sheets that face the camera, lost in the haze instead of taking
// its color, which would only make them brighter
global uniform float air_time;
global uniform float haze_near;
global uniform float haze_far;
#include "res://game/sky/colors.gdshaderinc"

vec3 linear_of(vec3 on_screen) { return mix(on_screen / 12.92, pow((on_screen + 0.055) / 1.055, vec3(2.4)), step(0.04045, on_screen)); }
float left_in_haze(float away) { return 1.0 - smoothstep(haze_near, haze_far, away); }
