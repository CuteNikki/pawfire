shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Northern lights: curtains of light that run over the camp from one horizon to the other (aurora.ts). A corner is how far
// along a curtain it is, how far up, and which one that is.
#include "res://game/sky/colors.gdshaderinc"
#include "res://game/sky/aurora.gdshaderinc"

// This much of a curtain is the glow below its edge
const float BELOW = 0.16;

varying vec2 spot;
varying vec2 across;
varying vec2 towards;
varying flat float seed;
varying flat float light;

// Folds that swing back over themselves, as cloth does
vec2 hang(float x, float up, vec4 curtain) {
	float t = aurora_time * 0.1;
	return vec2(x + sin(x * 0.021 + curtain.w + t) * 9.0, curtain.x + aurora_fold(x, curtain.w) + up * sin(x * 0.012 - t + curtain.w) * 14.0);
}

void vertex() {
	int which = int(VERTEX.z + 0.5);
	vec4 curtain = CURTAIN[which];
	seed = curtain.w;
	light = CURTAIN_LIGHT[which];
	// Finer in the middle, which is closest
	float x = mix(VERTEX.x, VERTEX.x * VERTEX.x * VERTEX.x, 0.7) * AURORA_REACH;
	float up = mix(-BELOW, 1.0, VERTEX.y);
	spot = vec2(x, up);
	float height = curtain.y + sin(x * 0.0043 + seed + aurora_time * 0.07) * 12.0 + up * curtain.z;
	vec2 at = hang(x, up, curtain);
	vec2 along = hang(x + 1.0, up, curtain) - at;
	across = vec2(-along.y, along.x);
	// It hangs around the camera
	towards = at;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * vec3(at.x, height, at.y), 1.0);
	// Behind everything, however far away that is
	POSITION.z = POSITION.w * mix(CLIP_SPACE_FAR, 1.0, 0.000005);
}

void fragment() {
	vec3 color = aurora_curtain(spot.x, spot.y, seed, fwidth(spot.x)) * light * aurora_strength;
	// Out at the very bottom, below the glow
	color *= smoothstep(-BELOW, 0.0, spot.y);
	// Fainter where it turns away, for softer folds
	color *= mix(0.4, 1.0, smoothstep(0.0, 0.5, abs(dot(normalize(across), normalize(towards)))));
	ALBEDO = unlit(screen(color));
}
