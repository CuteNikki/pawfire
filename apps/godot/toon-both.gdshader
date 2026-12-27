shader_type spatial;
render_mode specular_disabled, cull_disabled;
// Light in three steps, as in Pawfire: shade, half, sun. What's in a shadow has the tone of the shade.
uniform vec3 paint : source_color = vec3(1.0);
vec3 linear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void fragment() { ALBEDO = linear(COLOR.rgb) * paint; ROUGHNESS = 1.0; if (!FRONT_FACING) NORMAL = -NORMAL; }
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float up = dot(NORMAL, LIGHT) * 0.5 + 0.5;
		float tone = up < 0.3333 ? 0.345 : (up < 0.6666 ? 0.765 : 1.0);
		DIFFUSE_LIGHT += min(tone, mix(0.345, 1.0, ATTENUATION)) * LIGHT_COLOR / PI;
	} else DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}
