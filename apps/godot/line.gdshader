shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec3 paint : source_color = vec3(0.17, 0.1, 0.13);
uniform float width = 0.011;
void vertex() { VERTEX += NORMAL * width * COLOR.a; }
void fragment() { ALBEDO = paint; }
