shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// Little hearts that rise from the ground on Valentine's, get there and away again. INSTANCE_CUSTOM is how long each one lasts in
// seconds, when it begins, and how big it is.
#include "res://game/light.gdshaderinc"
#include "res://game/sky/wind.gdshaderinc"
global uniform float air_time;
const float HIGH = 5.5;
// How far the wind takes them until they are gone, for how hard it blows, in metres
const float DRIFTS = 2.0;
const vec3 SHINES = vec3(1.0, 0.11444, 0.25415) * 0.35;

void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz;
	float part = fract(air_time * fits(TAU / INSTANCE_CUSTOM.x) / TAU + INSTANCE_CUSTOM.y);
	float time = air_time + INSTANCE_CUSTOM.y * 40.0;
	float size = INSTANCE_CUSTOM.z * min(1.0, part * 8.0) * min(1.0, (1.0 - part) * 3.0);
	float turn = time * fits(0.7);
	float tips = sin(time * fits(1.1)) * 0.2;
	mat3 turned = mat3(vec3(cos(turn), 0.0, -sin(turn)), vec3(0.0, 1.0, 0.0), vec3(sin(turn), 0.0, cos(turn))) * mat3(vec3(cos(tips), sin(tips), 0.0), vec3(-sin(tips), cos(tips), 0.0), vec3(0.0, 0.0, 1.0));
	VERTEX = turned * VERTEX * size + vec3(sin(time * fits(0.8)) * 0.25, 0.15 + part * HIGH, cos(time * fits(0.6)) * 0.25);
	VERTEX.xz += WIND_WAY * part * part * DRIFTS * blows_at(spot.xz, air_time);
	NORMAL = turned * NORMAL;
}

void fragment() {
	BEGIN;
	paint = COLOR.rgb;
	glow = SHINES;
}

void light() { LIGHT_UP; }
