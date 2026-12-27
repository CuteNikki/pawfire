shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// The usual paint: one color, times the linear ones that corners have
#include "res://game/light.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0);

void fragment() {
	BEGIN;
	paint = linear(color) * COLOR.rgb;
}

void light() { LIGHT_UP; }
