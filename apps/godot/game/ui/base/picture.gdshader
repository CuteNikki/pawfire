shader_type canvas_item;
// Pictures that are shown smaller than they are: each pixel is the middle of all of the picture in it, or thin lines would come and go

// Only how bright it is, half of that, in the color of `around` (`mix-blend-luminosity`): what hasn't been caught yet, in the dark
uniform bool is_shape = false;
uniform vec3 around;
const vec3 BRIGHTNESS = vec3(0.3, 0.59, 0.11);
const int STEPS = 4;

varying vec4 tint;

void vertex() { tint = COLOR; }

void fragment() {
	vec2 right = dFdx(UV) / float(STEPS);
	vec2 down = dFdy(UV) / float(STEPS);
	vec4 all = vec4(0.0);
	for (int y = 0; y < STEPS; y++) for (int x = 0; x < STEPS; x++) {
		vec2 off = vec2(float(x), float(y)) - float(STEPS - 1) * 0.5;
		all += textureLod(TEXTURE, UV + right * off.x + down * off.y, 0.0);
	}
	COLOR = tint * all / float(STEPS * STEPS);
	if (is_shape) COLOR.rgb = clamp(around + dot(COLOR.rgb, BRIGHTNESS) * 0.5 - dot(around, BRIGHTNESS), 0.0, 1.0);
}
