class_name UiLogo
extends UiBox
# The name with its paw. Set its height, the width follows.

const WIDTH := 1049.0
const HEIGHT := 250.0

# Not on a menu, which may be dark
var is_on_world := false

static var _made: Dictionary[String, DPITexture] = {}

static func texture(name: StringName, height: float) -> DPITexture:
	var key := "%s %s" % [name, height]
	if not key in _made: _made[key] = DPITexture.create_from_string(Icons.LOGOS[name], height / (HEIGHT if name.begins_with("logo") else 512.0))
	return _made[key]

func _init(names := "") -> void:
	super(names)
	over = { &"aspect": WIDTH / HEIGHT }

func _draw_inside() -> void:
	if size.y <= 0: return
	draw_texture_rect(texture(&"logo-dark" if Ui.is_dark and not is_on_world else &"logo", size.y), Rect2(Vector2.ZERO, size), false)
