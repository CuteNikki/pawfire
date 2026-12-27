shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, blend_mix, shadows_disabled, fog_disabled;
// Clouds that take their light from the sun, the moon and the sky, and drift by slowly (clouds.ts)
#include "res://game/sky/colors.gdshaderinc"

global uniform vec3 daylight;
global uniform float aurora_strength;
uniform float time;
uniform float haze;
uniform vec3 top;
uniform vec3 middle;
uniform vec3 horizon;
uniform vec3 glow;
uniform vec3 source;

varying vec3 facing;
varying vec3 away;
varying float up;

void vertex() {
	// They billow, very slowly
	float swell = sin(time * 0.22 + VERTEX.x * 0.21 + VERTEX.z * 0.3) + sin(time * 0.16 - VERTEX.x * 0.13 + VERTEX.y * 0.4);
	// Rounder as a whole than each of the puffs, for the light to run across all of it
	facing = mat3(MODEL_MATRIX) * normalize(NORMAL + normalize(VERTEX * vec3(0.35, 1.0, 1.0) + vec3(0.0, 2.0, 0.0)) * 0.6);
	up = VERTEX.y;
	VERTEX += NORMAL * swell * 0.35;
	away = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 normal = normalize(facing);
	vec3 look = normalize(away);
	vec3 behind = mix(horizon, middle, smoothstep(0.0, 0.22, look.y));
	behind = mix(behind, top, smoothstep(0.15, 0.75, look.y));

	// From above and from where the sun or the moon is, in two soft steps
	float lit = dot(normal, source) * 0.6 + normal.y * 0.4;
	float bright = smoothstep(-0.12, 0.12, lit) * 0.6 + smoothstep(0.38, 0.62, lit) * 0.4;
	vec3 light = mix(vec3(1.0, 0.985, 0.95), glow, 0.3) * mix(daylight, vec3(1.0), 0.1 + daylight.g * 0.35);
	vec3 shade = mix(mix(middle, top, 0.45), light, 0.36);
	vec3 color = mix(shade, light, bright);
	// Thin edges glow in front of the sun
	float edge = pow(1.0 - abs(dot(normal, look)), 2.0);
	color += glow * daylight * edge * pow(max(dot(look, source), 0.0), 4.0) * 0.9;
	color += vec3(0.05, 0.42, 0.22) * aurora_strength * smoothstep(-0.2, 0.9, normal.y) * 0.45;

	// Their undersides melt into the sky
	color = mix(behind, color, 0.35 + 0.65 * smoothstep(-2.5, 9.0, up));
	ALBEDO = unlit(screen(color));
	ALPHA = 1.0 - haze;
}
