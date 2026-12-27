// For what's drawn as it is, without `light.gdshaderinc`, which has the same two. Everything is linear until `screen()`.
vec3 screen(vec3 color) {
	vec3 all = max(color, 0.0);
	return mix(all * 12.92, pow(all, vec3(0.41666)) * 1.055 - 0.055, step(0.0031308, all));
}
