// Light, shade and haze as Pawfire has them, for every shader in the world. See `game/toon.gdshader` for how to use it.
//
// Godot's renderer for browsers and phones draws everything once for each light with shadows, and adds that to the picture in the
// colors of the screen. three.js adds up all light first and turns only the sum into those. That makes everything look different,
// so all light is worked out in here, in `lit()`, and Godot only says where there are shadows:
// - The round of the sun has all of the light but that of the two others with shadows.
// - Those of the fire and of the lamp have what they add to it.
//
// A shader sets `paint`, and `glow`, `shade` and so on if it needs them, after `BEGIN`, and
// has `LIGHT_UP` in `light()`. All colors in here are linear, but those of
// `source_color` uniforms and pictures aren't in this renderer: they take `linear()`.
// With `#define SOFT` before it, it's for characters: a softer edge, a line of light along the top, and only shadows from the
// sun on them, but none of their own.
// With `#define ONE_ROUND`, it's drawn only once, with all light on it, but no shadows from the fire and the lamp. Characters are, and
// everything on the layer `Lamps.ONE_ROUND`.
// With `#define LAMBERT`, light gets weaker evenly the more something turns away from it, instead of in steps: the ground,
// grass, and what lies on the ground.

// What `game/sky` works out for every picture: the light of the sun or the moon, of the sky and of the ground, each times its
// strength and divided by PI, and the way to the sun
global uniform vec3 sun_light;
global uniform vec3 sun_way;
global uniform vec3 air_above;
global uniform vec3 air_below;
global uniform vec3 haze_color;
global uniform float haze_near;
global uniform float haze_far;
// The two that have shadows: where they are and how far they reach, and their light with how it fades
global uniform vec4 fire_at;
global uniform vec4 fire_light;
global uniform vec4 lamp_at;
global uniform vec4 lamp_light;
// All others, two pixels for each: the same as above
global uniform sampler2D lamps : filter_nearest, repeat_disable;
global uniform int lamp_count;

// For pictures of the interface (`Studio`): 1 for the light in there instead of what's outside, 2 for only its shape
uniform int studio = 0;
const vec3 STUDIO_SUN = vec3(0.79577, 0.62969, 0.41460);
const vec3 STUDIO_WAY = vec3(0.33333, 0.66667, 0.66667);
const vec3 STUDIO_ABOVE = vec3(0.32771, 0.41560, 0.47957);
const vec3 STUDIO_BELOW = vec3(0.30676, 0.23971, 0.13348);
const vec3 STUDIO_SHAPE = vec3(0.27468, 0.14413, 0.09084);

// The tone of the shade, out of the three steps light falls in
const float DARKEST = 0.345098;
const float MIDDLE = 0.764706;
// Whatever is turned away from the sun, or almost, is in its own shadow. Those of Godot aren't fine enough to tell that right
// where light only just grazes something, which would be stripes and spots.
const float GRAZED = 0.06;

#ifdef SOFT
#define ONE_ROUND
// Whether a character is in the shade is looked up this far towards the sun from it, in metres, so none of its own is in the way.
// It needs `STEP_OUT`, and has no use for `VERTEX` and `VIEW` in `fragment()`.
const float PAST_ITSELF = 1.3;
#endif

// The color of what's there, light of its own, and 1 in the light and 0 where something is painted to be in the shade
varying vec3 paint;
varying vec3 glow;
varying float shade;
varying vec3 stands_at;
varying float is_away;
#ifdef SOFT
varying float rim;
#endif

vec3 linear(vec3 color) { return mix(color / 12.92, pow((color + 0.055) / 1.055, vec3(2.4)), step(0.04045, color)); }
vec3 screen(vec3 color) {
	vec3 all = max(color, 0.0);
	return mix(all * 12.92, pow(all, vec3(0.41666)) * 1.055 - 0.055, step(0.0031308, all));
}

// What Godot shows as that color: it takes a shorter way to the screen, which makes dark colors darker than they are
vec3 shown(vec3 on_screen) { return pow((max(on_screen, 0.0) + 0.055) / 1.055, vec3(2.4)); }
// The same for the `ALBEDO` of what's `unshaded`, which Godot takes there and back, as an `on_screen` color it should be
vec3 unlit(vec3 on_screen) {
	vec3 wanted = shown(on_screen);
	// Backwards through the curve it uses: a guess, and one step closer
	vec3 guess = mix((sqrt(wanted * 2.728684 + 0.000156822) - 0.012522878) * 0.732954, on_screen, step(0.15, on_screen));
	return guess - (((guess * 0.305306011 + 0.682171111) * guess + 0.012522878) * guess - wanted) / ((guess * 0.915918033 + 1.364342222) * guess + 0.012522878);
}

// Godot only lets `fragment()` itself set these, so what begins and ends every shader are macros
#ifdef SOFT
#define BEGIN paint = vec3(1.0); glow = vec3(0.0); shade = 1.0; rim = 0.0; ALBEDO = vec3(1.0)
// The last thing in `vertex()`. Godot looks for shadows where `VERTEX` is, but draws at `POSITION`.
#define STEP_OUT stands_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; is_away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)); if (!IN_SHADOW_PASS) VERTEX += transpose(mat3(MODEL_MATRIX)) * sun_way * PAST_ITSELF
#else
#define BEGIN paint = vec3(1.0); glow = vec3(0.0); shade = 1.0; stands_at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; is_away = -VERTEX.z; ALBEDO = vec3(1.0); SPREAD
#endif
#ifdef ONE_ROUND
#define SPREAD
#define LIGHT_UP DIFFUSE_LIGHT += lit(NORMAL, LIGHT_IS_DIRECTIONAL, LIGHT_COLOR, ATTENUATION, INV_VIEW_MATRIX)
#else
#define SPREAD LIGHT_VERTEX = VERTEX + spread(NORMAL, FRAGCOORD.xy)
#define LIGHT_UP DIFFUSE_LIGHT += lit(NORMAL, LIGHT_IS_DIRECTIONAL, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL ? ATTENUATION : together(ATTENUATION, FRAGCOORD.xy), INV_VIEW_MATRIX)

// Soft edges for the shadows of the fire and the lamp, which Godot has no way for. Pixels are worked out in squares of two by two:
// each of the four looks for its shadow a little to another side, and then they share what they found.
// How far apart that is for every metre of the way to the light, as flames are wide and shadows get softer on their way, and at
// least, in metres.
const float SPREADS = 0.014;
const float SPREADS_LEAST = 0.012;

vec2 corner_of(vec2 pixel) { return mod(floor(pixel), 2.0) * 2.0 - 1.0; }
// Along the surface, or it would be in its own shadow. All of it is as the camera sees it.
vec3 spread(vec3 normal, vec2 pixel) {
	vec2 corner = corner_of(pixel);
	vec3 across = normalize(cross(normal, abs(normal.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	float far = min(fire_light.r > 0.0 ? distance(fire_at.xyz, stands_at) : 100.0, lamp_light.r > 0.0 ? distance(lamp_at.xyz, stands_at) : 100.0);
	// A little askew, for no two to be in a row
	vec2 way = vec2(corner.x + corner.y * 0.5, corner.y - corner.x * 0.5);
	return (across * way.x + cross(normal, across) * way.y) * (SPREADS_LEAST + min(far, 15.0) * SPREADS);
}
float together(float shadow, vec2 pixel) {
	vec2 corner = corner_of(pixel);
	shadow -= dFdx(shadow) * corner.x * 0.5;
	return clamp(shadow - dFdy(shadow) * corner.y * 0.5, 0.0, 1.0);
}
#endif

float sun_tone(float towards, float shadow) {
#ifdef LAMBERT
	return max(towards, 0.0) * min(shade, shadow);
#else
	float free = mix(DARKEST, 1.0, min(shade, smoothstep(0.3, 0.7, shadow)));
#ifdef SOFT
	return min(free, mix(DARKEST, 1.0, smoothstep(-0.05, 0.05, towards)));
#else
	return towards < GRAZED ? DARKEST : min(free, towards < 0.33333 ? MIDDLE : 1.0);
#endif
#endif
}

// Flames are wide, so what they cast gets weaker on its way: from here to there, as a share of how far their light reaches
const vec2 CAST_FADES = vec2(0.17, 0.55);
float of_shadow(vec4 at, float attenuation) { return mix(attenuation, 1.0, smoothstep(CAST_FADES.x, CAST_FADES.y, distance(at.xyz, stands_at) / at.w)); }

// Fires and lamps glow softly instead of in steps
vec3 of_lamp(vec4 at, vec4 light, vec3 normal) {
	vec3 way = at.xyz - stands_at;
	float far = length(way);
	float share = far / at.w;
	share *= share;
	float window = clamp(1.0 - share * share, 0.0, 1.0);
	float towards = dot(normal, way / max(far, 0.0001));
#ifdef LAMBERT
	towards = max(towards, 0.0);
#else
	towards = smoothstep(-0.4, 1.0, towards);
#endif
	return light.rgb * window * window / max(pow(far, light.a), 0.01) * towards;
}

// What there is to see for this much light, without any haze
vec3 seen(vec3 light) {
	vec3 color = paint * light + glow;
#ifdef SOFT
	color = (color + paint * rim) * 0.9;
#endif
	return color;
}
float haze_at(float away) { return smoothstep(haze_near, haze_far, away); }
// Haze comes over everything last, in the colors of the screen, as in three.js. Up close there's none to work out.
vec3 in_haze(vec3 color) {
	float haze = haze_at(is_away);
	vec3 on_screen = screen(color);
	return shown(haze > 0.0 ? mix(on_screen, screen(haze_color), haze) : on_screen);
}

// What another light makes of it, as what gets the right step on the screen when it's added there
vec3 added(vec3 before, vec3 after) { return shown((screen(seen(after)) - screen(seen(before))) * (1.0 - haze_at(is_away))); }

// What `LIGHT_UP` adds. The fire's light is red for Godot, and that of the lamp green, to tell them apart. Neither gets
// weaker with distance there but at the very end of its reach.
vec3 lit(vec3 view_normal, bool is_sun, vec3 color, float attenuation, mat4 inverse_view) {
	vec3 normal = normalize((inverse_view * vec4(view_normal, 0.0)).xyz);
	if (studio == 1) return shown(screen(seen(mix(STUDIO_BELOW, STUDIO_ABOVE, normal.y * 0.5 + 0.5) + STUDIO_SUN * sun_tone(dot(normal, STUDIO_WAY), 1.0))));
	if (studio == 2) return shown(screen(STUDIO_SHAPE));
	vec3 light = mix(air_below, air_above, normal.y * 0.5 + 0.5);
	light += sun_light * sun_tone(dot(normal, sun_way), is_sun ? attenuation : 1.0);
	for (int i = 0; i < lamp_count; i++) light += of_lamp(texelFetch(lamps, ivec2(i * 2, 0), 0), texelFetch(lamps, ivec2(i * 2 + 1, 0), 0), normal);
#ifdef ONE_ROUND
	// The two with shadows as well, but without those
	light += of_lamp(fire_at, fire_light, normal) + of_lamp(lamp_at, lamp_light, normal);
#endif
	if (is_sun) return in_haze(seen(light));
	if (color.r > color.g) {
		vec3 fire = of_lamp(fire_at, fire_light, normal);
		return added(light, light + fire * of_shadow(fire_at, attenuation));
	}
	light += of_lamp(fire_at, fire_light, normal);
	return added(light, light + of_lamp(lamp_at, lamp_light, normal) * of_shadow(lamp_at, attenuation));
}
