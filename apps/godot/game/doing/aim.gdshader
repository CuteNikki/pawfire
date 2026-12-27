shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// The dots and the ring that show where the player's snowball would go
#include "res://game/sky/colors.gdshaderinc"
global uniform vec3 daylight;
const vec3 AIM = vec3(1.0, 0.33716, 0.07421);

void fragment() {
	ALBEDO = unlit(screen(AIM * daylight));
	ALPHA = 0.9;
}
