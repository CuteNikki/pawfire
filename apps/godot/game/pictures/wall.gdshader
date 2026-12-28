shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;
// The wall behind what a picture is taken of
uniform vec4 color : source_color;

void fragment() { ALBEDO = color.rgb; }
