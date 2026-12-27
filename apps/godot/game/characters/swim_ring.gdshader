shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled;
// Eight stripes around the ring, every other one white.
#include "res://game/light.gdshaderinc"
uniform vec3 color;
const vec3 WHITE = vec3(0.96469, 0.92158, 0.82279);
varying vec2 around;

void vertex() { around = VERTEX.xz; }
void fragment() {
	BEGIN;
	float at = sin(atan(around.y, around.x) * 4.0);
	float soft = max(fwidth(at), 1e-4);
	paint = mix(WHITE, color, smoothstep(-soft, soft, at));
}
void light() { LIGHT_UP; }
