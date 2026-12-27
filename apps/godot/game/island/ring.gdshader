shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Rings that grow on the water. COLOR.a is how well one shows.
#include "res://game/island/water.gdshaderinc"
void fragment() {
	ALBEDO = over_all(FOAM * daylight, -VERTEX.z);
	ALPHA = COLOR.a;
}
