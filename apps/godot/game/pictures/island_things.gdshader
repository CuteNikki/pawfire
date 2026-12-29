shader_type canvas_item;
// What stands on a map, all of it with one draw: a flat shape on each instance, with an edge that's smooth over one pixel.
// See `island_map.gd`. INSTANCE_CUSTOM has which shape it is, how far it reaches from its middle, in pixels, and what the seasons do to it:
// one of those below, twice, and one more for the part of it in the light, and then its lot as in `SeasonLook.lot_of`.
global uniform vec4 season;
const float DISC = 0.0;
const float HALF_DISC = 1.0;

const int STAYS = 0;
const int SNOWY = 1;
const int OAK = 2;
const int BIRCH = 3;
const int OLD_TREE = 4;
// The colors of `SeasonLook`, for the part in the light
const vec3 BLOSSOM = vec3(1.0, 0.725, 0.812);
const vec3 FRESH = vec3(0.647, 0.863, 0.431);
const vec3 FRESH_BIRCH = vec3(0.722, 0.902, 0.471);
const vec3 FALLING[3] = { vec3(0.918, 0.541, 0.208), vec3(0.851, 0.341, 0.184), vec3(0.937, 0.722, 0.227) };
const vec3 GOLDEN = vec3(0.969, 0.776, 0.247);
const vec3 OLD_GOLDEN = vec3(0.941, 0.576, 0.231);
// Only branches are left of them in winter, and there's snow on everything
const vec3 BARE = vec3(0.580, 0.478, 0.412);
const vec3 SNOW = vec3(0.973, 0.984, 1.0);
const float SNOWED_IN = 0.8;
const float SNOWED_ON_BRANCHES = 0.55;
// How dark the part in the shade is next to the other one
const float SHADE = 0.72;

vec3 in_season(vec3 color, int about, float lot) {
	int kind = about / 2;
	bool is_light = about % 2 == 1;
	if (kind == STAYS) return color;
	float shade = is_light ? 1.0 : SHADE;
	if (kind == SNOWY) return is_light ? mix(color, SNOW, season.w * SNOWED_IN) : color;
	vec3 spring = kind == BIRCH ? FRESH_BIRCH : kind == OAK && lot >= 0.5 ? FRESH : BLOSSOM;
	vec3 fall = kind == BIRCH ? GOLDEN : kind == OAK ? FALLING[min(int(lot * 3.0), 2)] : OLD_GOLDEN;
	vec3 winter = is_light ? mix(BARE, SNOW, SNOWED_ON_BRANCHES) : BARE;
	return spring * shade * season.x + color * season.y + fall * shade * season.z + winter * season.w;
}

varying vec2 at;
varying flat vec3 shape;

void vertex() {
	shape = INSTANCE_CUSTOM.xyz;
	COLOR.rgb = in_season(COLOR.rgb, int(INSTANCE_CUSTOM.w), fract(INSTANCE_CUSTOM.w));
	// A pixel more all around, for its edge
	at = VERTEX * (shape.yz + 1.0);
	VERTEX = at;
}

void fragment() {
	vec2 reach = shape.yz;
	float away = shape.x > HALF_DISC + 0.5 ? max(abs(at.x) - reach.x, abs(at.y) - reach.y) : (length(at / reach) - 1.0) * min(reach.x, reach.y);
	if (shape.x > DISC + 0.5 && shape.x < HALF_DISC + 0.5) away = max(away, at.y);
	COLOR.a *= clamp(0.5 - away, 0.0, 1.0);
}
