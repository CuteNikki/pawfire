class_name UiIcon
extends TextureRect
# One of the icons (lucide's), in one of the theme's colors

static var _made: Dictionary[StringName, DPITexture] = {}

var icon: StringName:
	set(next):
		icon = next
		texture = of(next)
var side := 16.0:
	set(next):
		side = next
		custom_minimum_size = Vector2(next, next)
# &"" for whoever holds it to color it
var color := &"foreground":
	set(next):
		color = next
		_paint()

func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(side, side)

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED: _paint()

func _paint() -> void: if color: self_modulate = Ui.color(color)

# In white, for whoever shows it to give it a color. It stays sharp at any size of the screen's pixels.
static func of(name: StringName) -> DPITexture:
	if not name in _made:
		_made[name] = DPITexture.create_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='white' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>%s</svg>" % Icons.ALL[name])
	return _made[name]

static func logo(name: StringName) -> DPITexture:
	if not name in _made: _made[name] = DPITexture.create_from_string(Icons.LOGOS[name], 0.5)
	return _made[name]
