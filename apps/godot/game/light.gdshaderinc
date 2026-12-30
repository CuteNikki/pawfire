// Light, shade and haze as Pawfire has them, for every shader in the world. See `game/toon.gdshader` for how to use it.
//
// Godot's renderer for browsers (OpenGL) draws everything once for each light with shadows, and adds that to the picture in the
// colors of the screen. three.js adds up all light first and turns only the sum into those. That makes everything look different,
// so all light is worked out in here, in `lit()`, and Godot only says where there are shadows:
// - The round of the sun has all of the light but that of the two others where they have shadows.
// - Those of the fire and of the lamp have what they add to it, which is only close to them. `Lamps` sees to it that nothing else is drawn
//   again for them.
//
// A shader sets `paint`, and `glow`, `shade` and so on if it needs them, after `BEGIN`, and
// has `LIGHT_UP` in `light()`. All colors in here are linear, but those of
// `source_color` uniforms and pictures aren't in this renderer: they take `linear()`.
// With `#define SOFT` before it, it's for characters: a softer edge, a line of light along the top, and only shadows from the
// sun on them, but none of their own.
// With `#define ONE_ROUND`, it's drawn only once, with all light on it, but no shadows from the fire and the lamp. Characters are, and
// everything on the layer `Lamps.ONE_ROUND`.
// With `#define PLANTS`, it's the same as with ONE_ROUND while `plants_once` is true, see `Lamps.set_shadows`.
// With `#define IN_THE_AIR` as well as LAMBERT, fires and lamps shine on it from every side, as `in_air` says, from 0 to 1: little things that
// fly past a lantern would be dark on the side that shows otherwise. It's for `vertex()` to set.
// With `#define LAMBERT`, light gets weaker evenly the more something turns away from it, instead of in steps: the ground,
// grass, and what lies on the ground.

// What `game/sky` works out for every picture: the light of the sun or the moon, of the sky and of the ground, each times its
// strength and divided by PI, and the way to the sun
global uniform vec3 sun_light;
global uniform vec3 sun_way;
global uniform vec3 air_above;
global uniform vec3 air_below;
global uniform vec3 haze_color;
// The same as on the screen, which is slow to work out for each pixel
global uniform vec3 haze_shown;
global uniform float haze_near;
global uniform float haze_far;
// The two that have shadows: where they are and how far they reach, and their light with how it fades
global uniform vec4 fire_at;
global uniform vec4 fire_light;
global uniform vec4 lamp_at;
global uniform vec4 lamp_light;
// Which way the table is turned that this lamp stands on, as its cosine and sine, or 0 for one that stands on none
global uniform vec2 lamp_table;
// Whether plants are in no shadows of these two, and so aren't drawn again for them
global uniform bool plants_once;
// All others, three pixels for each: the same as above
global uniform sampler2D lamps : filter_nearest, repeat_disable;
global uniform int lamp_count;
// How far away the fine shadows of the sun end and the coarse ones begin, and over how many metres before that they change, see
// `SunShadows`
global uniform vec2 shadow_split;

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
// How much closer than it is something is said to be, see `sooner_at`
varying float sooner;
#ifdef SOFT
varying float rim;
#endif
#ifdef IN_THE_AIR
varying flat float in_air;
// The same share of the light as `CATCHES` of game/sky/lamplight.gdshaderinc
const float CATCHES = 0.4;
// 1 for what's green and in the air, also for `vertex()` to set: blades and the dust of grass are so light that they'd be beige above dark
// grass. For them, a lamp as bright has this color. `GREEN` is how much more green than red and blue is enough for that, as a share.
varying flat float stays_green;
const vec3 GREEN_LIGHT = vec3(0.9, 1.0, 0.45);
const float GREEN = 0.12;
float green_of(vec3 painted) { return clamp((1.0 - max(painted.r, painted.b) / max(painted.g, 0.001)) / GREEN, 0.0, 1.0); }
#endif

vec3 linear(vec3 color) { return mix(color / 12.92, pow((color + 0.055) / 1.055, vec3(2.4)), step(0.04045, color)); }
vec3 screen(vec3 color) {
	vec3 all = max(color, 0.0);
	return mix(all * 12.92, pow(all, vec3(0.41666)) * 1.055 - 0.055, step(0.0031308, all));
}

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// What's `unshaded` and dark enough can go without the way back: it only gets a bit darker
#define AS_ON_SCREEN(color) (color)
// What Godot shows as that color: it takes a shorter way to the screen, which makes dark colors darker than they are
vec3 shown(vec3 on_screen) { return pow((max(on_screen, 0.0) + 0.055) / 1.055, vec3(2.4)); }
// What `shown(screen(color))` comes to, which is almost nothing: only what's very dark isn't the same after that
vec3 there_and_back(vec3 color) {
	vec3 all = max(color, 0.0);
	return mix((all * 84.0 + 0.47) * all + 0.000834, all, step(0.0031308, all));
}
// The same for the `ALBEDO` of what's `unshaded`, which Godot takes there and back, as an `on_screen` color it should be
vec3 unlit(vec3 on_screen) {
	vec3 wanted = shown(on_screen);
	// Backwards through the curve it uses: a guess, and one step closer
	vec3 guess = mix((sqrt(wanted * 2.728684 + 0.000156822) - 0.012522878) * 0.732954, on_screen, step(0.15, on_screen));
	return guess - (((guess * 0.305306011 + 0.682171111) * guess + 0.012522878) * guess - wanted) / ((guess * 0.915918033 + 1.364342222) * guess + 0.012522878);
}
#else
// With Vulkan, `ScreenColors` has colors of the screen all the way
vec3 shown(vec3 on_screen) { return on_screen; }
vec3 there_and_back(vec3 color) { return screen(color); }
vec3 unlit(vec3 on_screen) { return on_screen; }
#define AS_ON_SCREEN(color) (color)
#endif

// Godot has the fine shadows of the sun go over into the coarse ones all the way from the camera on, which makes even those right
// around the player blurry. It only goes by how far away `LIGHT_VERTEX` is, which nothing else needs. So what's before the change is
// said to be right at the camera, and what's in it further and further away. This is by how many metres.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
float sooner_at(float away) { return away < shadow_split.x ? away - shadow_split.x * max(1.0 - (shadow_split.x - away) / shadow_split.y, 0.0) : 0.0; }
#define CHANGE_SOFTLY sooner = sooner_at(-VERTEX.z); if (!IN_SHADOW_PASS) LIGHT_VERTEX.z += sooner
#else
// Vulkan only does that right before the change
#define CHANGE_SOFTLY sooner = 0.0
#endif

// Godot only lets `fragment()` itself set these, so what begins and ends every shader are macros
#ifdef SOFT
#define BEGIN paint = vec3(1.0); glow = vec3(0.0); shade = 1.0; rim = 0.0; ALBEDO = vec3(1.0); CHANGE_SOFTLY
// The last thing in `vertex()`. Godot looks for shadows where `VERTEX` is, but draws at `POSITION`.
#define STEP_OUT stands_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; is_away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)); if (!IN_SHADOW_PASS) VERTEX += transpose(mat3(MODEL_MATRIX)) * sun_way * PAST_ITSELF
#else
#define BEGIN paint = vec3(1.0); glow = vec3(0.0); shade = 1.0; stands_at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; is_away = -VERTEX.z; ALBEDO = vec3(1.0); CHANGE_SOFTLY
#endif
#define LIGHT_UP_AS(painted) DIFFUSE_LIGHT += lit(painted, NORMAL, LIGHT_IS_DIRECTIONAL, LIGHT_COLOR, ATTENUATION, INV_VIEW_MATRIX)
#define LIGHT_UP LIGHT_UP_AS(paint)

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
// Past that share of its reach, none of its shadows are left. That light is in the round of the sun.
bool is_past(vec4 at) { return distance(at.xyz, stands_at) >= at.w * CAST_FADES.y; }
// Whether the round of this light has nothing to add here. What's slow to paint is best painted after that: with OpenGL, everything that a
// fire or a lamp gets to is drawn once more for each.
bool adds_nothing(bool is_sun, vec3 color) { return !is_sun && is_past(color.r > color.g ? fire_at : lamp_at); }
// How much further Godot takes their light to reach (`MARGIN` of lamps.gd)
const float REACH_MARGIN = 1.05;
// `back` is the way to the camera's back. Godot's light gets weaker with how far away it takes something to be, which isn't where it is.
float of_shadow(vec4 at, float attenuation, vec3 back) {
	float gone = distance(at.xyz, stands_at + back * sooner) / (at.w * REACH_MARGIN);
	gone *= gone;
	float left = max(1.0 - gone * gone, 0.0);
	float shadow = left > 0.1 ? min(attenuation / (left * left), 1.0) : 1.0;
	return mix(shadow, 1.0, smoothstep(CAST_FADES.x, CAST_FADES.y, distance(at.xyz, stands_at) / at.w));
}

// Fires and lamps glow softly instead of in steps
vec3 of_lamp(vec4 at, vec4 light, vec3 normal) {
	vec3 way = at.xyz - stands_at;
	float of_reach = dot(way, way) / (at.w * at.w);
	if (of_reach >= 1.0) return vec3(0.0);
	float gone = length(way);
	float window = 1.0 - of_reach * of_reach;
	float towards = dot(normal, way / max(gone, 0.0001));
#ifdef LAMBERT
	towards = max(towards, 0.0);
#ifdef IN_THE_AIR
	towards = max(towards, CATCHES * in_air);
#endif
#else
	towards = smoothstep(-0.4, 1.0, towards);
#endif
	vec3 falls = light.rgb;
#ifdef IN_THE_AIR
	falls = mix(falls, GREEN_LIGHT * dot(falls, vec3(0.3, 0.6, 0.1)), stays_green);
#endif
	return falls * window * window / max(pow(gone, light.a), 0.01) * towards;
}

// A table is so close to its own lantern that its shadow is a soft one, which Godot has none of. It's worked out from where the way to the
// lamp goes through its top and its benches: how gone they are to each side of its middle, with the middle of a bench last, and how
// high up, in metres. Then where the light is, seen from the foot of the table, how soft a shadow is right there and further below, and how
// much light is gone in it.
const vec4 TABLE_TOP = vec4(0.46, 0.42, 0.0, 0.5);
const vec4 TABLE_BENCH = vec4(0.44, 0.14, 0.72, 0.24);
const vec3 TABLE_LAMP = vec3(0.2, 1.0, 0.0);
const vec2 TABLE_SOFT = vec2(0.02, 0.42);
const float TABLE_SHADE = 0.72;
float behind(vec4 board, vec3 at) {
	float below = board.w - at.y;
	if (below < 0.03) return 0.0;
	vec3 through = mix(TABLE_LAMP, at, (TABLE_LAMP.y - board.w) / (TABLE_LAMP.y - at.y));
	vec2 past = abs(vec2(through.x, abs(through.z) - board.z)) - board.xy;
	float gone = length(max(past, 0.0)) + min(max(past.x, past.y), 0.0);
	float soft = TABLE_SOFT.x + TABLE_SOFT.y * below;
	return 1.0 - smoothstep(-soft, soft, gone);
}
float past_table(vec4 lamp, vec2 turned) {
	if (turned == vec2(0.0)) return 1.0;
	vec3 at = stands_at - lamp.xyz;
	at = vec3(at.x * turned.x - at.z * turned.y, at.y, at.x * turned.y + at.z * turned.x) + TABLE_LAMP;
	float top = behind(TABLE_TOP, at);
	float bench = behind(TABLE_BENCH, at);
	return 1.0 - TABLE_SHADE * (1.0 - (1.0 - top) * (1.0 - bench));
}

// What there is to see for this much light, without any haze
vec3 seen_as(vec3 painted, vec3 falls) {
	vec3 comes = painted * falls + glow;
#ifdef SOFT
	comes = (comes + painted * rim) * 0.9;
#endif
	return comes;
}
vec3 seen(vec3 falls) { return seen_as(paint, falls); }
float haze_at(float away) { return smoothstep(haze_near, haze_far, away); }
// Haze comes over everything last, in the colors of the screen, as in three.js. Up close there's none to work out.
vec3 in_haze(vec3 color) {
	float haze = haze_at(is_away);
	if (haze <= 0.0) return there_and_back(color);
	return shown(mix(screen(color), haze_shown, haze));
}

// What another light makes of it, as what gets the right step on the screen when it's added there
vec3 added(vec3 painted, vec3 before, vec3 after) { return shown((screen(seen_as(painted, after)) - screen(seen_as(painted, before))) * (1.0 - haze_at(is_away))); }

// What `LIGHT_UP` adds. The fire's light is red for Godot, and that of the lamp green, to tell them apart. Neither gets
// weaker with distance there but at the very end of its reach.
vec3 lit(vec3 painted, vec3 view_normal, bool is_sun, vec3 color, float attenuation, mat4 inverse_view) {
	vec3 normal = normalize((inverse_view * vec4(view_normal, 0.0)).xyz);
	if (studio == 1) return shown(screen(seen_as(painted, mix(STUDIO_BELOW, STUDIO_ABOVE, normal.y * 0.5 + 0.5) + STUDIO_SUN * sun_tone(dot(normal, STUDIO_WAY), 1.0))));
	if (studio == 2) return shown(screen(STUDIO_SHAPE));
#ifndef ONE_ROUND
#ifdef PLANTS
	bool is_past_fire = plants_once || is_past(fire_at);
	bool is_past_lamp = plants_once || is_past(lamp_at);
#else
	bool is_past_fire = is_past(fire_at);
	bool is_past_lamp = is_past(lamp_at);
#endif
	if (!is_sun && (color.r > color.g ? is_past_fire : is_past_lamp)) return vec3(0.0);
#endif
	vec3 light = mix(air_below, air_above, normal.y * 0.5 + 0.5);
	light += sun_light * sun_tone(dot(normal, sun_way), is_sun ? attenuation : 1.0);
	for (int i = 0; i < lamp_count; i++) {
		vec4 at = texelFetch(lamps, ivec2(i * 3, 0), 0);
		vec3 way = at.xyz - stands_at;
		if (dot(way, way) < at.w * at.w) light += of_lamp(at, texelFetch(lamps, ivec2(i * 3 + 1, 0), 0), normal) * past_table(at, texelFetch(lamps, ivec2(i * 3 + 2, 0), 0).xy);
	}
#ifdef ONE_ROUND
	// The two with shadows as well, but without those
	light += of_lamp(fire_at, fire_light, normal) + of_lamp(lamp_at, lamp_light, normal) * past_table(lamp_at, lamp_table);
	return in_haze(seen_as(painted, light));
#else
	if (is_past_fire && fire_light.r > 0.0) light += of_lamp(fire_at, fire_light, normal);
	if (is_past_lamp && lamp_light.r > 0.0) light += of_lamp(lamp_at, lamp_light, normal) * past_table(lamp_at, lamp_table);
	if (is_sun) return in_haze(seen_as(painted, light));
	if (color.r > color.g) {
		vec3 fire = of_lamp(fire_at, fire_light, normal);
		return added(painted, light, light + fire * of_shadow(fire_at, attenuation, inverse_view[2].xyz));
	}
	if (!is_past_fire) light += of_lamp(fire_at, fire_light, normal);
	return added(painted, light, light + of_lamp(lamp_at, lamp_light, normal) * past_table(lamp_at, lamp_table) * of_shadow(lamp_at, attenuation, inverse_view[2].xyz));
#endif
}
