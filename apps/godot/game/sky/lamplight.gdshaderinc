// The light of fires and lamps for what's `unshaded` and only as bright as the day otherwise, such as rain and snow in the air, which
// would be dark specks in front of a fire at night. The same numbers as in game/light.gdshaderinc, but from all sides alike, as
// something so small shows no side of its own. For `vertex()`, once for each corner, or with the middle of something.
global uniform vec4 fire_at;
global uniform vec4 fire_light;
global uniform vec4 lamp_at;
global uniform vec4 lamp_light;
global uniform sampler2D lamps : filter_nearest, repeat_disable;
global uniform int lamp_count;
// From 0 by day, when none of it is seen, to 1 at night
global uniform float dark;

// What something small gets of the light that something flat would get right in front of a lamp
const float CATCHES = 0.4;
// It gets no brighter than this close to the middle of a flame, in metres
const float CLOSEST = 0.5;
// The most that its brightest color gets. With more, red and green would both go past what a screen can show, and look yellow.
const float MOST = 2.0;
// Water shows less of the light and of its color, or drops would look like something solid
const float IN_WATER = 0.5;
const float WATER_TINT = 0.3;
// Snow has this much of the color, and all of it only right at a flame: between these two, in what it would get without `MOST`
const float SNOW_TINT = 0.5;
const vec2 SNOW_GLOWS = vec2(2.0, 12.0);
const vec3 GRAY_OF = vec3(0.3, 0.6, 0.1);

vec3 light_of(vec4 lamp, vec4 light, vec3 spot) {
	float gone = max(distance(lamp.xyz, spot), CLOSEST);
	float part = gone / lamp.w;
	float left = max(1.0 - part * part * part * part, 0.0);
	return light.rgb * left * left * pow(gone, -light.a);
}

vec3 all_lamplight(vec3 spot) {
	if (dark <= 0.0) return vec3(0.0);
	vec3 light = light_of(fire_at, fire_light, spot) + light_of(lamp_at, lamp_light, spot);
	for (int i = 0; i < lamp_count; i++) light += light_of(texelFetch(lamps, ivec2(i * 3, 0), 0), texelFetch(lamps, ivec2(i * 3 + 1, 0), 0), spot);
	return light * CATCHES * dark;
}
vec3 at_most(vec3 light) { return light / max(max(light.r, max(light.g, light.b)) / MOST, 1.0); }
vec3 lamplight(vec3 spot) { return at_most(all_lamplight(spot)); }

// The same for snow in the air
vec3 lamplight_in_snow(vec3 spot) {
	vec3 all = all_lamplight(spot);
	vec3 light = at_most(all);
	return mix(vec3(dot(light, GRAY_OF)), light, mix(SNOW_TINT, 1.0, smoothstep(SNOW_GLOWS.x, SNOW_GLOWS.y, all.r)));
}

// The same for drops and rings of water
vec3 lamplight_in_water(vec3 spot) {
	vec3 light = lamplight(spot);
	return mix(vec3(dot(light, GRAY_OF)), light, WATER_TINT) * IN_WATER;
}
