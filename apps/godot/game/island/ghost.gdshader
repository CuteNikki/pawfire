shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled, ambient_light_disabled, fog_disabled;
// Ghosts at Halloween, a little see-through. They shine by themselves, and the light of the night only adds a little to that, for
// them to be drawn once instead of for every light. A copy's color in alpha is how much it's there.
#include "res://game/island/glowing.gdshaderinc"
global uniform vec3 air_above;
global uniform vec3 air_below;
global uniform vec4 fire_at;
global uniform vec4 fire_light;
const vec3 SHINES = vec3(0.48515, 0.39157, 1.0) * 0.35;
const int GHOST = 23;
const int LINE = 6;
const int LINE_STAYS = 9;
varying vec3 tint;
varying flat int kind;
varying vec3 way;
varying vec3 at;
varying float shows;

void vertex() {
	kind = int(CUSTOM0.a + 0.5);
	tint = CUSTOM0.rgb;
	shows = COLOR.a;
	if (kind >= LINE && kind <= LINE_STAYS) VERTEX += NORMAL * CUSTOM0.r * 0.02;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color = tint;
	if (kind >= LINE && kind <= LINE_STAYS) color = vec3(0.02415763, 0.01444384, 0.02955684);
	else if (kind == GHOST) {
		vec3 to_fire = fire_at.xyz - at;
		float far = length(to_fire);
		vec3 fire = fire_light.rgb * smoothstep(fire_at.w, 0.0, far) / max(far, 1.0) * smoothstep(-0.4, 1.0, dot(way, to_fire / far));
		color = tint * (mix(air_below, air_above, way.y * 0.5 + 0.5) + fire) + SHINES;
	}
	ALBEDO = unlit(screen(color));
	ALPHA = 0.88 * shows * left_in_haze(-VERTEX.z);
}
