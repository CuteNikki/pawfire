class_name UiPicture
extends UiBox
# A picture that fills its box, cut off at its round corners

const ROUND := "shader_type canvas_item;
uniform vec2 side = vec2(1.0);
uniform float radius = 0.0;
varying vec2 at;
void vertex() { at = UV; }
void fragment() {
	vec2 off = abs(at - 0.5) * side - side * 0.5 + radius;
	float far = length(max(off, 0.0)) - radius;
	COLOR.a *= clamp(0.5 - far / fwidth(far), 0.0, 1.0);
}"

static var _shader: Shader

var texture: Texture2D:
	set(next):
		if next == texture: return
		texture = next
		mark_dirty()
		queue_redraw()
# Whether it's cut off to fill the box, rather than shown whole
var covers := true

var _image := Control.new()

func _init(names := "") -> void:
	super(names)
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.draw.connect(_draw_image)
	add_child(_image, false, Node.INTERNAL_MODE_FRONT)

func _content_wide(_which: int) -> float: return texture.get_width() if texture else 0.0
func _content_tall(width: float) -> float: return width * texture.get_height() / texture.get_width() if texture else 0.0

func _draw_inside() -> void:
	_image.position = Vector2.ZERO
	_image.size = size
	var radius := minf(maxf(style.radius_tl, style.radius_br), minf(size.x, size.y) / 2)
	if radius > 0:
		if not _shader:
			_shader = Shader.new()
			_shader.code = ROUND
		if not _image.material:
			_image.material = ShaderMaterial.new()
			_image.material.shader = _shader
		_image.material.set_shader_parameter("side", size)
		_image.material.set_shader_parameter("radius", radius)
	_image.queue_redraw()

func _draw_image() -> void:
	if not texture or size.x <= 0 or size.y <= 0: return
	var whole := texture.get_size()
	var part := Rect2(Vector2.ZERO, whole)
	if covers:
		var scaled := minf(whole.x / size.x, whole.y / size.y)
		part = Rect2((whole - size * scaled) / 2, size * scaled)
	_image.draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), part)
