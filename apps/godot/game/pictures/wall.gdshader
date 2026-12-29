shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// The wall behind what a picture is taken of
uniform vec3 color;

void fragment() { ALBEDO = color; }
