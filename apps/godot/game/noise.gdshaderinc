// Soft, uneven patches: any number for each corner of a grid, and what's between them in between. For everything that has some.

// A pixel for each cell, with the numbers of its four corners. They start over after so many. Phones take several times as long to work
// them out for each pixel of the screen, and what a picture has in between its pixels isn't fine enough up close.
global uniform sampler2D noise_corners : filter_nearest, repeat_disable;
const int NOISE_WIDE = 128;

// From 0 to 1, without an edge anywhere
float noise_at(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = at - cell;
	part = part * part * (3.0 - 2.0 * part);
	vec4 any = texelFetch(noise_corners, ivec2(cell) & ivec2(NOISE_WIDE - 1), 0);
	vec2 sides = mix(any.xz, any.yw, part.x);
	return mix(sides.x, sides.y, part.y);
}
