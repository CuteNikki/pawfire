shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The warm water of a hot spring: the sea, only smaller and calmer.
#include "res://game/island/water.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"

// Up to how far from its middle it's as deep as it gets, from where on there's none of it anymore, and how deep that is, seen from the
// ground around it, which is so much higher than the water, in metres
uniform vec4 bowl;
// It ends that much before the ground begins, whose corners would show in its edge
const float SHORT = 0.05;

varying vec2 from_middle;
varying vec3 place;

void vertex() {
	from_middle = VERTEX.xz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float under = bowl.z * (1.0 - smoothstep(bowl.x, bowl.y, length(from_middle))) - bowl.w - SHORT;
	vec2 spot = place.xz;
	float away = -VERTEX.z;
	float ripple = noise_at(spot * 1.6 + air_time * 0.25) + noise_at(spot * 2.6 - air_time * 0.2);
	vec3 color = mix(SHALLOW, DEEP, smoothstep(0.02, 0.5, under + (ripple - 1.0) * 0.07));
	float glint = noise_at(vec2(spot.x * 1.1 + air_time * 0.16, spot.y * 5.0 - air_time * 0.2));
	color = mix(color, FOAM, smoothstep(0.8, 0.85, glint) * 0.4 * smoothstep(1.5, 5.0, away) * (1.0 - smoothstep(25.0, 70.0, away)));
	float ends = under + (ripple - 1.0) * 0.022;
	float soft = max(fwidth(ends), 1e-4);
	float edge = 1.0 - smoothstep(0.032 - soft, 0.032 + soft, ends);
	color = mix(under_clouds(color), FOAM, edge) * daylight;
	// Its corners are too far apart to tell how bright a lamp is in between
	if (edge > 0.0) color += FOAM * lamplight_in_water(place) * edge;
	color += aurora_in(place, CAMERA_POSITION_WORLD) * (1.0 - edge);
	ALBEDO = over_all(color, away);
	ALPHA = max(edge, smoothstep(0.0, 0.3, under) * 0.25 + 0.6) * smoothstep(-0.01, 0.01, under);
}
