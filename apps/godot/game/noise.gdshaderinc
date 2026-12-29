// Soft, uneven patches: any number for each corner of a grid, and what's between them in between. For everything that has some.

// Whole numbers, as the corners of a grid are worked out from each of the cells around them. A graphics card doesn't round fractions the
// same from all of them, which shows as a straight, hard edge where two cells meet.
const uint NOISE_ACROSS = 1597334677u;
const uint NOISE_DOWN = 3812015801u;
const uint NOISE_MIXES = 2798796415u;

// From 0 to 1, without an edge anywhere
float noise_at(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = at - cell;
	part = part * part * (3.0 - 2.0 * part);
	// From a corner to the next one it's the same step, which costs less than starting over
	uint first = uint(int(cell.x)) * NOISE_ACROSS + uint(int(cell.y)) * NOISE_DOWN;
	uvec4 corners = first + uvec4(0u, NOISE_ACROSS, NOISE_DOWN, NOISE_ACROSS + NOISE_DOWN);
	corners = (corners ^ (corners >> 15u)) * NOISE_MIXES;
	vec4 any = vec4(corners >> 8u) / 16777215.0;
	vec2 sides = mix(any.xz, any.yw, part.x);
	return mix(sides.x, sides.y, part.y);
}
