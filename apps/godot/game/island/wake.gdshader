shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// The trail of someone who moves through the water: wake.ts of Pawfire. CUSTOM0 has how far from the middle a corner is in
// metres, half the width there, how old it is up to 1, and how strong. UV has how far along the trail it is.
#include "res://game/island/water.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"
varying vec4 at;
varying float far;
// What fires and lamps add to it
varying vec3 lit;

void vertex() {
	at = CUSTOM0;
	far = UV.x;
	lit = lamplight_in_water((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float left = 1.0 - at.z;
	float inside = at.y - abs(at.x);
	float soft = max(fwidth(inside), 1e-4);
	// Lines along both sides that get thinner and break up, each in its own places
	float uneven = sin(far * 5.0 + sign(at.x)) * 0.5 + sin(far * 8.3 - sign(at.x) * 2.0) * 0.5;
	float thick = max(0.0, 0.075 * left + 0.03 * uneven * (1.0 - smoothstep(0.6, 1.0, left)) - 0.012 * at.z);
	float line = 1.0 - smoothstep(thick - soft, thick + soft, inside);
	// And softer ones that follow further in
	float follows = at.y * 0.42;
	float thin = max(0.0, 0.028 * (left - 0.25) * smoothstep(0.0, 0.1, at.z) + 0.02 * (uneven - 0.4) * at.z);
	float inner = 1.0 - smoothstep(thin, thin + soft * 2.0, abs(inside - follows));
	ALBEDO = over_all(FOAM * (daylight + lit), -VERTEX.z);
	ALPHA = max(line * 0.9, inner * 0.45 * step(0.001, thin)) * smoothstep(0.0, 0.4, left) * at.w;
}
