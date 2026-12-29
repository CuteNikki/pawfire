shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// Buoys, which bob on the waves, each in its own time: `Buoys` of Pawfire
#define ONE_ROUND
#include "res://game/light.gdshaderinc"
global uniform float air_time;

varying vec3 tint;

void vertex() {
	tint = CUSTOM0.rgb;
	float beat = INSTANCE_CUSTOM.x;
	float side = sin(air_time * 1.1 + beat) * 0.13;
	float ahead = cos(air_time * 0.9 + beat) * 0.13;
	mat3 leans = mat3(vec3(cos(ahead), sin(ahead), 0.0), vec3(-sin(ahead), cos(ahead), 0.0), vec3(0.0, 0.0, 1.0)) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(side), sin(side)), vec3(0.0, -sin(side), cos(side)));
	VERTEX = leans * VERTEX + vec3(0.0, 0.02 + sin(air_time * 1.3 + beat) * 0.05, 0.0);
	NORMAL = leans * NORMAL;
}

void fragment() {
	BEGIN;
	paint = tint;
}

void light() { LIGHT_UP; }
