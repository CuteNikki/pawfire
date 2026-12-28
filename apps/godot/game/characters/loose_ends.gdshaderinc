// The loose ends of what's worn around the neck, in the wind. Both the character and the line around it need this, or they'd part.
#include "res://game/sky/wind.gdshaderinc"
global uniform float air_time;
// How much of the wind gets to this one, from 0 to 1: see `Animal.in_wind`
instance uniform float in_wind : instance_index(0) = 1.0;

// Where an end begins below the knot, and where it's all loose
const float KNOT = 0.44;
const float LOOSE = 0.27;
// How far it's blown aside and lifted off the chest for each 8 m/s, and the most of both, in metres
const float ENDS_ASIDE = 0.05;
const float ENDS_LIFTED = 0.045;
const float ENDS_MOST = 0.1;
// Whoever lies down is this far from where they'd be standing, and has the ground in the way
const float STANDS = 0.25;
const float LIES = 0.45;

// How much closer to the camera than it is something is drawn that hangs down from the neck, in metres, for what lies under it not to
// cut into its line. Up at the head it's where it is.
const float HANGS_NEARER = 0.045;
const float HANGS_FROM = 0.44;
const float HANGS_TO = 0.475;

float hangs_nearer(vec3 rest) { return HANGS_NEARER * (1.0 - smoothstep(HANGS_FROM, HANGS_TO, rest.y)); }

// How far a corner is moved, by where it is, where it was before it was bent, and where the character is. Only ever away from the chest.
vec3 end_blown(vec3 vertex, vec3 rest, mat4 model) {
	float loose = smoothstep(KNOT, LOOSE, rest.y) * smoothstep(0.08, 0.13, rest.z) * (1.0 - smoothstep(STANDS, LIES, distance(vertex, rest)));
	if (loose * in_wind <= 0.0) return vec3(0.0);
	vec2 at = model[3].xz;
	float blow = blows_at(at, air_time) * in_wind;
	vec3 seen = normalize(transpose(mat3(model)) * vec3(WIND_WAY.x, 0.0, WIND_WAY.y)) * blow;
	// Everyone's at another moment, by where they are
	float flutter = sin(air_time * fits(11.0) - rest.y * 22.0 + at.x * 1.7 + at.y) + 0.5 * sin(air_time * fits(17.0) + rest.x * 25.0 + at.y * 2.3);
	float aside = seen.x * ENDS_ASIDE * (1.0 + 0.3 * flutter);
	float lifted = (abs(seen.x) * 0.5 + max(seen.z, 0.0)) * ENDS_LIFTED * (1.2 + 0.5 * flutter);
	return vec3(clamp(aside, -ENDS_MOST, ENDS_MOST), min(lifted, ENDS_MOST) * 0.4, clamp(lifted, 0.0, ENDS_MOST)) * loose;
}
