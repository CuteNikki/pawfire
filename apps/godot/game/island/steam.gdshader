shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Steam above a hot spring: puffs that rise, drift away and get bigger until they are gone. INSTANCE_CUSTOM is when each one rises.
#include "res://game/island/glowing.gdshaderinc"
#include "res://game/sky/wind.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"
global uniform vec3 daylight;

// This many times until the clock starts over
const float LASTS = 7200.0 / 1108.0;
const float HIGH = 2.4;
// How far it drifts until it's gone, even without any wind, and how much further for how hard that blew when it rose, in metres
const float CALM_DRIFT = 0.5;
const float DRIFTS = 5.0;

varying vec2 spot;
varying flat float shows;
varying flat vec3 tone;

void vertex() {
	float beat = INSTANCE_CUSTOM.x;
	float age = fract(air_time / LASTS + beat);
	vec3 at = MODEL_MATRIX[3].xyz;
	at.y += 0.1 + age * HIGH;
	at.x += sin(air_time * fits(0.5) + beat * 40.0) * 0.25 * age;
	at.z += cos(air_time * fits(0.4) + beat * 30.0) * 0.25 * age;
	at.xz += WIND_WAY * pow(age, 1.5) * (CALM_DRIFT + DRIFTS * blows_at(at.xz, air_time - age * LASTS));
	tone = unlit(screen(mix(daylight + lamplight(at), vec3(1.0), 0.25)));
	vec3 middle = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	// Not right in front of someone's eyes
	shows = smoothstep(0.0, 0.18, age) * pow(1.0 - age, 1.4) * smoothstep(0.8, 2.4, -middle.z) * left_in_haze(-middle.z);
	spot = VERTEX.xy;
	VERTEX = shows > 0.0 ? middle + vec3(VERTEX.xy * (0.35 + age * 0.75), 0.0) : vec3(0.0);
}

void fragment() {
	float away = min(1.0, length(spot));
	float soft = 1.0 - away * away;
	ALBEDO = tone;
	ALPHA = shows * soft * soft * 0.36;
}
