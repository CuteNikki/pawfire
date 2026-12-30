shader_type canvas_item;
// Where the picture is cut off as if by a pane of glass, the water stands against that: with waves along its edge, and what's below it
// getting lost in the depth. All of it is back where it began after a round.

uniform sampler2D seen : hint_screen_texture, filter_linear, repeat_disable;
// Where the water ends when it's calm, as a share of the picture's height
uniform float line = 0.8;
// How much of a round is over, from 0 to 1
uniform float round_now = 0.0;
// Of the picture's height
uniform float high = 0.011;
uniform vec3 shallow : source_color = vec3(0.05, 0.33, 0.4);
uniform vec3 deep : source_color = vec3(0.039, 0.11, 0.235);
uniform vec3 shine : source_color = vec3(0.62, 0.95, 0.86);

// Each comes by as often in a round as it says, to the right or to the left
float wave(float x, float often, float times) { return sin(TAU * (x * often - times * round_now)); }
float waves(float x) { return wave(x, 2.3, 1.0) * 0.5 + wave(x + 0.2, 5.1, 2.0) * 0.3 + wave(x + 0.4, 3.7, -1.0) * 0.35 + wave(x, 11.3, 3.0) * 0.1; }

void fragment() {
	vec2 at = SCREEN_UV;
	// It never goes below where the sea in the picture ends
	float edge = line - high * (1.3 + waves(at.x));
	float down = (at.y - edge) / (1.0 - line);
	float pixel = SCREEN_PIXEL_SIZE.y;
	vec3 color = texture(seen, at).rgb;
	if (at.y > edge - pixel) {
		vec2 bent = vec2(at.x + wave(at.y, 9.0, 1.0) * 0.0012, max(at.y, line + pixel * 2.0));
		vec3 behind = texture(seen, bent).rgb;
		vec3 water = mix(shallow, deep, smoothstep(0.0, 0.95, down));
		// Light that falls in at a slant
		float across = at.x * 1.7 + at.y * 0.55;
		float rays = (0.5 + 0.5 * wave(across, 3.1, 1.0)) * (0.5 + 0.5 * wave(across, 7.3, -1.0));
		water += shallow * rays * 0.35 * (1.0 - smoothstep(0.0, 0.8, down));
		vec3 below = mix(behind * vec3(0.42, 0.95, 1.0), water, mix(0.35, 1.0, smoothstep(0.0, 0.95, down)));
		// The surface seen from below, and its rim along the glass
		below = mix(below, shine, 0.28 * (1.0 - smoothstep(0.0, 0.14, down)));
		float rim = 1.0 - smoothstep(pixel * 2.5, pixel * 5.0, at.y - edge);
		below = mix(below, shine, rim * 0.75);
		color = mix(color, below, smoothstep(edge - pixel, edge + pixel, at.y));
	}
	COLOR = vec4(color, 1.0);
}
