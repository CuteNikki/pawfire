// Boards and pieces, along with the lines around them, which are the same shapes inside out, a little bigger. Each corner has its
// color in CUSTOM0, and there in alpha what it's of. COLOR is that of whose piece it is.
// `#define GHOST` before it for a piece that isn't there yet.
#include "res://game/light.gdshaderinc"

const int OWN = 0;
const int PAINTED = 1;
const int LINE = 2;
const float LINE_WIDTH = 0.005;
const vec3 INK = vec3(0.02415763, 0.01444384, 0.02955684);
// Lines are gone once they are thinner than this share of a pixel
const float THINNEST = 0.3;
const float SEEN_THROUGH = 0.5;

#ifdef GHOST
// The color of whoever would put it there, linear, as a mesh of its own has none
uniform vec3 own;
#endif
// Whether there are any lines: 1 or 0, as in the settings
global uniform float lines;
varying flat int kind;
varying vec3 tint;

void vertex() {
	kind = int(CUSTOM0.a + 0.5);
#ifdef GHOST
	tint = kind == OWN ? own : CUSTOM0.rgb;
#else
	tint = kind == OWN ? COLOR.rgb : CUSTOM0.rgb;
#endif
	if (kind == LINE) {
#ifdef GHOST
		VERTEX = vec3(0.0);
#else
		float away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
		// Upside down in this renderer, so it may be below 0
		bool is_seen = LINE_WIDTH * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y > 2.0 * THINNEST * away;
		if (is_seen) VERTEX += NORMAL * LINE_WIDTH;
		if (lines == 0.0) VERTEX = vec3(0.0);
#endif
	}
}

void fragment() {
	BEGIN;
	paint = kind == LINE ? vec3(0.0) : tint;
	glow = kind == LINE ? INK : vec3(0.0);
#ifdef GHOST
	ALPHA = SEEN_THROUGH;
#endif
}

void light() { LIGHT_UP; }
