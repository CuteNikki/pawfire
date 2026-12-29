shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled, cull_disabled, skip_vertex_transform;
// Right in front of the camera, where a menu covers the world: see `behind_menu.gd`

// From the left, the bottom, the right and the top of the screen, from -1 to 1
uniform vec4 covered;

void vertex() {
	vec2 at = mix(covered.xy, covered.zw, UV);
	// Which way is up depends on what Godot draws with
	POSITION = vec4(at.x, at.y * sign(PROJECTION_MATRIX[1][1]), 1.0, 1.0);
}

void fragment() { ALBEDO = vec3(0.0); }
