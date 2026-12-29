shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Dark in the middle, and gone at the edge.
#include "res://game/light.gdshaderinc"
instance uniform float strength = 0.5;

void vertex() {
	// The ground isn't perfectly flat, and must not come through
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.0004 * 0.5 * (1.0 - CLIP_SPACE_FAR) * POSITION.w;
}
void fragment() {
	ALBEDO = AS_ON_SCREEN(vec3(0.2, 0.12549, 0.10980));
	ALPHA = strength * (1.0 - smoothstep(0.35, 1.0, length(UV * 2.0 - 1.0))) * (1.0 - smoothstep(haze_near, haze_far, -VERTEX.z));
}
