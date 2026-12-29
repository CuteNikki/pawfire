shader_type canvas_item;
// Round corners for whatever is drawn, in a window onto it. Having Godot cut them out takes a copy of the whole screen, in every frame.

// In what it's drawn in: where the window begins and how large it is, how round it is, and how large a pixel of the screen is
uniform vec4 window;
uniform float radius;
uniform float pixel = 1.0;

varying vec2 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 reach = window.zw * 0.5;
	vec2 past = abs(at - window.xy - reach) - reach + radius;
	float outside = length(max(past, 0.0)) + min(max(past.x, past.y), 0.0) - radius;
	COLOR.a *= clamp(0.5 - outside / pixel, 0.0, 1.0);
}
