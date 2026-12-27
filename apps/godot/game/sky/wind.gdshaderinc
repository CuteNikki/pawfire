// The wind: gusts that travel over the island on the server's clock, for everyone to see the same one take the same tree at the
// same moment. `clock` is always `air_time`. game/sky/wind.gd has the same formula for whatever isn't moved by a shader: change
// both, tests/wind.gd compares them.

// How hard it blows around here on average, from 0 to about 1.25 in a blizzard
global uniform float wind;

const vec2 WIND_WAY = vec2(0.864533, 0.502577);
// How often something can happen until the clock of the shaders starts over, for nothing to jump there
const float A_ROUND = TAU / 7200.0;
// For anything else that goes by that clock: about this speed, but one that's around a whole number of times by then
float fits(float speed) { return round(speed / A_ROUND) * A_ROUND; }

// From 0 in a lull to 1 in the middle of a gust. Fronts some 39 metres apart come along at 8 m/s, bent, with smaller ones in
// between, and every half a minute it's calmer for a while.
float gust_at(vec2 at, float clock) {
	float along = dot(at, WIND_WAY);
	float across = at.y * WIND_WAY.x - at.x * WIND_WAY.y;
	float front = sin(along * 0.16 - clock * 1467.0 * A_ROUND + sin(across * 0.07 + clock * 126.0 * A_ROUND) * 1.4);
	float lull = sin(along * 0.027 - clock * 252.0 * A_ROUND);
	float eddy = sin(along * 0.52 + across * 0.33 - clock * 4870.0 * A_ROUND);
	return clamp(0.5 + front * 0.28 + lull * 0.17 + eddy * 0.1, 0.0, 1.0);
}

// How hard it blows at a spot right now, from 0 to almost 2 in the gusts of a blizzard
float blows_at(vec2 at, float clock) { return wind * (0.3 + 1.2 * gust_at(at, clock)); }

// How far a string that hangs between two spots is blown aside here, in metres, with `loose` from 0 where it's tied to 1 in its middle
vec3 string_blown(vec2 at, float loose, float clock) {
	float blow = blows_at(at, clock);
	float along = dot(at, WIND_WAY);
	float swings = sin(clock * 2521.0 * A_ROUND - along * 0.3) * 0.6 + sin(clock * 5730.0 * A_ROUND - along * 1.1) * 0.25;
	vec2 aside = WIND_WAY * blow * (0.3 + 0.22 * swings) + vec2(-WIND_WAY.y, WIND_WAY.x) * blow * swings * 0.12;
	return vec3(aside.x, dot(aside, aside) * 0.4, aside.y) * loose;
}
