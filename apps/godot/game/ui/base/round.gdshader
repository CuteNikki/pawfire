shader_type canvas_item;
// Circles and rings, each on a square: many of them are drawn at once that way, where each was a shape of its own. Which one it is, is
// in the part of the picture that the square shows: from 2 to 3 for all of a circle, and from 4 on for a ring, as wide as `lines` has it.

// How far around it the square goes, and how wide lines are, in pixels of the screen
uniform float edge = 1.0;
uniform vec2 lines = vec2(2.0, 3.0);

varying vec4 tint;

void vertex() { tint = COLOR; }

void fragment() {
	if (UV.x > 1.5) {
		float kind = floor(UV.x / 2.0);
		vec2 at = UV - vec2(kind * 2.0, 0.0) - 0.5;
		// How many pixels the square is wide
		float wide = 1.0 / max(abs(dFdx(UV.x)), 1e-5);
		float reach = wide * 0.5 - edge;
		float away = length(at) * wide;
		float there = clamp(reach - away + 0.5, 0.0, 1.0);
		if (kind > 1.5) there *= clamp(away - reach + (kind > 2.5 ? lines.y : lines.x) + 0.5, 0.0, 1.0);
		COLOR = vec4(tint.rgb, tint.a * there);
	}
}
