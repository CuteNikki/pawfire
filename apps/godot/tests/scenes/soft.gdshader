shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// One color, as characters are lit
#define SOFT
#include "res://game/light.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0);

void fragment() {
	BEGIN;
	rim = smoothstep(0.62, 0.68, 1.0 - max(dot(VIEW, NORMAL), 0.0)) * smoothstep(0.1, 0.5, NORMAL.y) * 0.22;
	paint = linear(color) * COLOR.rgb;
}

void light() { LIGHT_UP; }
