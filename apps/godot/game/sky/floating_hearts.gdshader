shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// Little hearts that rise, turn and sway. The first column of a copy's place says when it began, how long it lasts and how big it
// is, and the second how far along it is in its swaying.
#include "res://game/light.gdshaderinc"

#include "res://game/sky/wind.gdshaderinc"
global uniform float air_time;
uniform float time;
const float HIGH = 5.5;
// How far the wind takes them until they are gone, for how hard it blows, in metres
const float DRIFTS = 2.0;
const vec3 GLOW = vec3(1.0, 0.11444, 0.25415) * 0.35;

void vertex() {
	vec3 says = MODEL_MATRIX[0].xyz;
	float part = clamp((time - says.x) / says.y, 0.0, 1.0);
	float t = time + MODEL_MATRIX[1].x;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(sin(t * 0.8) * 0.25, 0.15 + part * HIGH, cos(t * 0.6) * 0.25);
	at.xz += WIND_WAY * part * part * DRIFTS * blows_at(MODEL_MATRIX[3].xz, air_time);
	// It gets there and away again
	float size = says.z * min(1.0, part * 8.0) * min(1.0, (1.0 - part) * 3.0);
	float turn = t * 0.7;
	float tilt = sin(t * 1.1) * 0.2;
	mat3 turned = mat3(vec3(cos(turn), 0.0, -sin(turn)), vec3(0.0, 1.0, 0.0), vec3(sin(turn), 0.0, cos(turn)))
		* mat3(vec3(cos(tilt), sin(tilt), 0.0), vec3(-sin(tilt), cos(tilt), 0.0), vec3(0.0, 0.0, 1.0));
	VERTEX = (VIEW_MATRIX * vec4(at + turned * VERTEX * size, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * turned * NORMAL;
}

void fragment() {
	BEGIN;
	paint = COLOR.rgb;
	glow = GLOW;
}

void light() { LIGHT_UP; }
