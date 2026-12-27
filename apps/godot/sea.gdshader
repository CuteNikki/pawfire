shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, shadows_disabled;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float wave = sin(at.x * 0.9 + TIME * 0.6 + sin(at.z * 0.5) * 2.0) * sin(at.z * 1.7 - TIME * 0.4 + sin(at.x * 0.23) * 3.0);
	ALBEDO = mix(vec3(0.03, 0.26, 0.42), vec3(0.75, 0.9, 0.92), smoothstep(0.93, 0.97, wave)); ALPHA = 0.82;
}
