shader_type canvas_item;
// What stands on a map, all of it with one draw: a flat shape on each instance, with an edge that's smooth over one pixel.
// See `island_map.gd`. INSTANCE_CUSTOM has which shape it is and how far it reaches from its middle, in pixels.
const float DISC = 0.0;
const float HALF_DISC = 1.0;

varying vec2 at;
varying flat vec3 shape;

void vertex() {
	shape = INSTANCE_CUSTOM.xyz;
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
