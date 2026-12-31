shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The water all around the island and in its river, which are both as high: sea.ts of Pawfire
#include "res://game/island/water.gdshaderinc"
#include "res://game/sky/lamplight.gdshaderinc"

// So deep that no waves break there, in metres
const float CALM = 3.0;
// In how many ways glints can lie, each of them drawn by itself, as noise that's bent would be torn
const float WAYS = 10.0;
// The river slows down towards its ends, this far from them, and where one without a pond parts it's calm, in metres
const vec2 SLOWS = vec2(20.0, 6.0);
const vec2 PARTS = vec2(4.0, 14.0);
// It ends well beyond what anyone sees, and fades out from this share of the way on
const float FADES = 0.75;
uniform float ends = 3250.0;

// How high the ground is, how high if the beach went on, how far it is to the coast, and how far along and beside the middle of the river a
// spot is, and how far beside it on either side
uniform highp sampler2D ground : filter_linear, repeat_disable;
uniform highp sampler2D beaches : filter_linear, repeat_disable;
uniform highp sampler2D about : filter_linear, repeat_disable;
uniform highp sampler2D flowing : filter_linear, repeat_disable;
// Which way glints lie: the cosine and sine of twice the angle
uniform highp sampler2D lies : filter_linear, repeat_disable;
uniform float lie_wide = 300.0;
uniform float half_wide = 152.0;
// Half as long as the river is, and 1 if it flows into the sea at both ends
uniform float river = 0.0;
uniform float parts = 1.0;
// How much of a storm there is, from 0 to 1
uniform float rough = 0.0;

varying vec2 spot;

void vertex() { spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }

// A spot on a picture with a pixel for each corner of squares
vec2 on_map(vec2 pixels) { return spot / (2.0 * half_wide) * (pixels - 1.0) / pixels + 0.5; }

// Long, thin glints that drift along, all of them lying one way
float streaks(float way) {
	way = mod(way, WAYS);
	float turn = way * PI / WAYS;
	vec2 ahead = vec2(cos(turn), sin(turn));
	vec2 at = vec2(dot(spot, ahead), dot(spot, vec2(-ahead.y, ahead.x))) + way * 31.0;
	return noise_at(vec2(at.x * 0.5 + air_time * 0.3, at.y * 2.2 - air_time * 0.12));
}

void fragment() {
	float away = -VERTEX.z;
	float time = air_time;
	float depth = -texture(ground, on_map(vec2(textureSize(ground, 0)))).r;
	// Waves don't care about the shallows levelling off
	vec2 there = on_map(vec2(textureSize(about, 0)));
	// They don't roll further inland than so many metres from the coast
	float beach = -mix(texture(beaches, there).r, -CALM, smoothstep(3.0, 9.0, -texture(about, there).r));
	vec3 flow = texture(flowing, on_map(vec2(textureSize(flowing, 0)))).rgb;
	float along = flow.x;
	float aside = flow.y;
	// 1 in the middle of the river, where it's the fastest
	float flows = (1.0 - smoothstep(1.6, 4.0, flow.z))
		* (1.0 - smoothstep(river - SLOWS.x, river - SLOWS.y, abs(along)))
		* max(1.0 - parts, smoothstep(PARTS.x, PARTS.y, abs(along)));
	// Either way it's towards the sea, and not the same on both sides
	float down = mix(along, abs(along) + step(0.0, along) * 57.0, parts);
	float ripple = noise_at(spot * 0.55 + time * 0.25) + noise_at(spot * 0.9 - time * 0.2);

	vec3 color = mix(SHALLOW, DEEP, smoothstep(0.1, 3.4, depth + (ripple - 1.0) * 0.25));
	// Those of the two closest ways, one of which ends where the other begins
	vec2 lie = texture(lies, spot / lie_wide + 0.5).rg;
	float way = atan(lie.y, lie.x) * 0.5 / PI * WAYS;
	float other = smoothstep(0.4, 0.6, fract(way)) * 0.4;
	float glint = max(streaks(floor(way)) - other, streaks(floor(way) + 1.0) - 0.4 + other) * (1.0 - flows);
	// Down the river they go along with it, and are pulled long
	float drift = noise_at(vec2(down * 0.8 - time * 1.15, aside * 5.5 + noise_at(vec2(down * 0.5 - time * 0.7, 7.0)) * 2.0));
	float glints = max(smoothstep(0.83 - rough * 0.1, 0.87 - rough * 0.08, glint), smoothstep(0.78, 0.82, drift) * step(0.5, flows));
	// Too fine to draw far away and too big from up close
	color = mix(color, FOAM, glints * (0.35 + rough * 0.3) * smoothstep(2.0, 9.0, away) * (1.0 - smoothstep(25.0, 110.0, away)));

	// Waves that roll in and fade out on the beach
	float wave = fract(beach * 1.3 + time * 0.16);
	// Further out in a storm, and wider
	float line = smoothstep(0.86 - rough * 0.16, 0.9 - rough * 0.12, wave + (ripple - 1.0) * (0.12 + rough * 0.2))
		* (1.0 - smoothstep(0.25 + rough * 0.8, 1.1 + rough * 1.1, beach));
	float edge = 1.0 - smoothstep(0.05, 0.09, depth + (ripple - 1.0) * 0.07);
	float white = max(line * 0.75, edge);
	color = mix(under_clouds(color), FOAM, white) * daylight;
	// Its corners are much too far apart for this, so it's only worked out where there's foam
	if (white > 0.0) color += FOAM * lamplight_in_water(vec3(spot.x, 0.0, spot.y)) * white;
	color += aurora_in(vec3(spot.x, 0.0, spot.y), CAMERA_POSITION_WORLD) * (1.0 - white);

	ALBEDO = over_all(color, away);
	float seen = max(white, smoothstep(-0.02, 1.4, depth) * 0.35 + 0.57 + smoothstep(1.4, 3.6, depth) * 0.08);
	// Whatever is behind it has the color of the haze already, other than the islands far away
	float over = smoothstep(FADES, 1.0, distance(spot, CAMERA_POSITION_WORLD.xz) / ends);
	ALPHA = seen * (1.0 - smoothstep(0.6, 1.0, max(haze_at(away), over)));
}
