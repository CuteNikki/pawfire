shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// Rings that grow on the water, by themselves. Each one's place is that of the copy, whose first column says how far from its middle
// it starts, how far it gets, both in metres, and how well it shows, and the second when it began and how long it lasts, in seconds.
#include "res://game/island/water.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"
// How wide its line is at first and in the end, in metres
const vec2 LINE = vec2(0.045, 0.016);
uniform float time;

varying vec2 corner;
varying flat vec2 place;
varying flat float part;
varying flat float around;
varying flat float shows;
// What fires and lamps add to its white
varying vec3 lit;

void vertex() {
	part = clamp((time - MODEL_MATRIX[1].x) / MODEL_MATRIX[1].y, 0.0, 1.0);
	shows = MODEL_MATRIX[0].z;
	// Slower and slower
	around = mix(MODEL_MATRIX[0].x, MODEL_MATRIX[0].y, 1.0 - (1.0 - part) * (1.0 - part) * (0.5 + 0.5 * (1.0 - part)));
	// Wide enough for its line even where it's tiny
	corner = VERTEX.xz * around + normalize(VERTEX.xz) * 0.06 * step(1.0, length(VERTEX.xz));
	place = MODEL_MATRIX[3].xz;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(corner.x, 0.0, corner.y);
	lit = lamplight_in_water(at);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	POSITION = part < 1.0 ? PROJECTION_MATRIX * vec4(VERTEX, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

float line(float away, float wide, float soft) { return 1.0 - smoothstep(max(0.0, wide - soft), wide + soft, abs(away)); }

void fragment() {
	float away = length(corner);
	float soft = max(fwidth(away), 0.004);
	// No ring on moving water is even, and it breaks up as it fades
	float uneven = noise_at(corner * 3.2 / max(around, 0.2) + place * 7.0) - 0.5;
	float off = away - around - uneven * 0.09 * around * smoothstep(0.0, 0.4, part);
	float wide = mix(LINE.x, LINE.y, part) * (1.0 + uneven * 1.2) * min(1.0, around * 3.0);
	float broken = 1.0 - smoothstep(0.1, 0.55, part * 1.15 - uneven - 0.55);
	float outer = line(off, wide * 0.5, soft) * broken;
	// Another one follows it, and between them the water is a bit deeper
	float inner = line(off + around * 0.3, wide * 0.3, soft) * 0.5 * broken * smoothstep(0.1, 0.3, part);
	float white = max(outer, inner);
	float deeper = line(off + wide * 0.5 + 0.04, 0.045, 0.03) * 0.28;
	ALBEDO = over_all(mix(under_clouds(DEEP) * daylight, FOAM * (daylight + lit), white / max(white + deeper, 0.001)), -VERTEX.z);
	ALPHA = max(white, deeper) * shows * smoothstep(0.0, 0.08, part) * (1.0 - smoothstep(0.35, 1.0, part));
}
