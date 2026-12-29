// For what's drawn as it is, without `light.gdshaderinc`, which has the same. Everything is linear until `screen()`, and
// `unlit()` makes an `ALBEDO` of that.
vec3 screen(vec3 color) {
	vec3 all = max(color, 0.0);
	return mix(all * 12.92, pow(all, vec3(0.41666)) * 1.055 - 0.055, step(0.0031308, all));
}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// Godot takes the `ALBEDO` of what's `unshaded` there and back in a shorter way, which makes dark colors darker than they are.
// This is the one that ends up as an `on_screen` color.
vec3 unlit(vec3 on_screen) {
	vec3 wanted = pow((max(on_screen, 0.0) + 0.055) / 1.055, vec3(2.4));
	// Backwards through the curve it uses: a guess, and one step closer
	vec3 guess = mix((sqrt(wanted * 2.728684 + 0.000156822) - 0.012522878) * 0.732954, on_screen, step(0.15, on_screen));
	return guess - (((guess * 0.305306011 + 0.682171111) * guess + 0.012522878) * guess - wanted) / ((guess * 0.915918033 + 1.364342222) * guess + 0.012522878);
}
#else
// Vulkan shows every color as it is
vec3 unlit(vec3 on_screen) { return mix(on_screen / 12.92, pow((max(on_screen, 0.0) + 0.055) / 1.055, vec3(2.4)), step(0.04045, on_screen)); }
#endif
