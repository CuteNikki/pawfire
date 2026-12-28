shader_type spatial;
render_mode unshaded, cull_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// Butterflies, birds and all the others, whose wings beat by themselves. They have no shadows and are in nobody's, so all of their
// light is worked out at once, instead of drawing them once more for each fire and lamp.
//
// Each animal has in INSTANCE_CUSTOM how far up its wings are, how far they swing from there, both in radians, how fast, and when
// they began. One that swings less than nothing keeps its wings still and pecks. In COLOR it has its tint, and in COLOR.a from how
// far away it can be seen, in metres. Corners: see creature_shapes.gd.
#include "res://game/light.gdshaderinc"

// In seconds. It starts over after a while, when all wings are back where they began.
uniform float time;

// How much of the way it can be seen it takes to get out of sight
const float FADES = 0.2;
// Folded further down than this, wings take less room
const float FOLDED = -1.0;
const float FOLDS = 0.6;

varying vec3 facing;

void vertex() {
	vec3 at = VERTEX;
	vec3 normal = NORMAL;
	float swing = INSTANCE_CUSTOM.y * sin(time * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.w);
	bool pecks = INSTANCE_CUSTOM.y < 0.0;
	if (UV.x != 0.0) {
		float angle = INSTANCE_CUSTOM.x + (pecks ? 0.0 : swing);
		float reach = (abs(at.x) - abs(UV.x)) * (angle < FOLDED ? FOLDS : 1.0);
		float lift = at.y - UV.y;
		at.x = UV.x + sign(UV.x) * (cos(angle) * reach - sin(angle) * lift);
		at.y = UV.y + sin(angle) * reach + cos(angle) * lift;
	}
	if (pecks) {
		float nod = max(0.0, -swing);
		mat2 turn = mat2(vec2(cos(nod), sin(nod)), vec2(-sin(nod), cos(nod)));
		at.yz = turn * at.yz;
		normal.yz = turn * normal.yz;
	}
	at *= clamp((COLOR.a - distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD)) / (COLOR.a * FADES), 0.0, 1.0);
	stands_at = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	facing = mat3(MODEL_MATRIX) * normal;
	VERTEX = (VIEW_MATRIX * vec4(stands_at, 1.0)).xyz;
	is_away = -VERTEX.z;
	paint = CUSTOM0.rgb * mix(vec3(1.0), COLOR.rgb, CUSTOM0.a);
	glow = vec3(0.0);
	shade = 1.0;
}

void fragment() {
	// The same from both sides, as wings are lit from above
	vec3 normal = normalize(facing);
	vec3 light = mix(air_below, air_above, normal.y * 0.5 + 0.5) + sun_light * sun_tone(dot(normal, sun_way), 1.0);
	for (int i = 0; i < lamp_count; i++) light += of_lamp(texelFetch(lamps, ivec2(i * 3, 0), 0), texelFetch(lamps, ivec2(i * 3 + 1, 0), 0), normal);
	light += of_lamp(fire_at, fire_light, normal) + of_lamp(lamp_at, lamp_light, normal);
	ALBEDO = unlit(mix(screen(seen(light)), screen(haze_color), haze_at(is_away)));
}
