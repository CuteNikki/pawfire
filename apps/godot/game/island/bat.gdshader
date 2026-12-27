shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Bats, whose wings flap in the shader. INSTANCE_CUSTOM is each one's own time.
#define LAMBERT
#include "res://game/light.gdshaderinc"
global uniform float air_time;
const vec3 SHINES = vec3(0.19462, 0.11444, 0.39157) * 0.5;
varying vec3 tint;

void vertex() {
	tint = CUSTOM0.rgb;
	float wing = max(0.0, abs(VERTEX.x) - 0.06);
	float lift = sin(air_time * 15.0 + INSTANCE_CUSTOM.x * 7.0) * 0.95 + 0.15;
	VERTEX.y += sin(lift) * wing;
	VERTEX.x = sign(VERTEX.x) * (min(abs(VERTEX.x), 0.06) + cos(lift) * wing);
}

void fragment() {
	BEGIN;
	paint = tint;
	glow = SHINES;
}

void light() { LIGHT_UP; }
