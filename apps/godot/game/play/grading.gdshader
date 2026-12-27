shader_type canvas_item;
render_mode unshaded, blend_disabled;
// How bright and how colorful the world is, the way `brightness()` and `saturate()` of browsers do it
uniform sampler2D world : hint_screen_texture, repeat_disable, filter_nearest;
uniform float brightness = 1.0;
uniform float colors = 1.0;
const vec3 GREY = vec3(0.213, 0.715, 0.072);

void fragment() {
	vec3 color = min(textureLod(world, SCREEN_UV, 0.0).rgb * brightness, 1.0);
	COLOR = vec4(clamp(mix(vec3(dot(color, GREY)), color, colors), 0.0, 1.0), 1.0);
}
