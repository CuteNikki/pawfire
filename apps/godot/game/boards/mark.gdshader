shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// What cells are marked with: a square, a disc or a ring on a sheet as wide as a cell. COLOR is what it is on the screen, and
// INSTANCE_CUSTOM has from where to where a ring goes, as shares of a cell, or 0 and half the width of a square with 1 in b.
#include "res://game/light.gdshaderinc"

varying flat vec3 form;

void vertex() { form = INSTANCE_CUSTOM.rgb; }

void fragment() {
	vec2 at = UV - 0.5;
	float away = form.b > 0.5 ? max(abs(at.x), abs(at.y)) : length(at);
	float soft = max(fwidth(away), 0.0001);
	float inside = clamp((form.g - away) / soft + 0.5, 0.0, 1.0);
	if (form.r > 0.0) inside *= clamp((away - form.r) / soft + 0.5, 0.0, 1.0);
	ALBEDO = unlit(COLOR.rgb);
	ALPHA = COLOR.a * inside;
}
