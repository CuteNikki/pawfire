class_name PromptIcon
extends Control
# A button of a controller, something else to press, or what's drawn on a key: one of `Prompts`. In one color, but for what's meant of
# it, such as one way of a d-pad.

static var _made: Dictionary[String, DPITexture] = {}

# Whose button `which` is, &"" for one of the others, or &"sign" for what's on a key
var controller := &"":
	set(next):
		controller = next
		_look_again()
var which := &"":
	set(next):
		which = next
		_look_again()
var side := 24.0:
	set(next):
		side = next
		custom_minimum_size = Vector2(next, next)
		queue_redraw()
var ink := &"foreground":
	set(next):
		ink = next
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(side, side)

func _notification(what: int) -> void: if what == NOTIFICATION_THEME_CHANGED: queue_redraw()

# What it's called, and its number in `Prompts.SHAPES`
func _about() -> Array: return Prompts.CONTROLLERS[controller].buttons.get(which, []) if controller else Prompts.OTHERS.get(which, [])

func _look_again() -> void:
	if controller != &"sign" and _about(): accessibility_name = _about()[0]
	queue_redraw()

# In white, for whoever draws it to give it a color. It stays sharp at any size of the screen's pixels, as it's made for this one.
static func _texture(inner: String, window: String, at: float) -> DPITexture:
	var key := "%s %s" % [at, inner]
	if not key in _made: _made[key] = DPITexture.create_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%s' height='%s' viewBox='%s'>%s</svg>" % [at, at, window, inner])
	return _made[key]

# What's on a key is as bold as the letters there
static func draw_sign(on: Control, sign: StringName, box: Rect2, color: Color) -> void:
	const BOLD := "<g fill='none' stroke='white' stroke-width='2.75' stroke-linecap='round' stroke-linejoin='round'>%s</g>"
	on.draw_texture_rect(_texture(BOLD % Prompts.SIGNS[sign], "0 0 24 24", box.size.x), box, false, color)

func _draw() -> void:
	var box := Rect2((size - Vector2(side, side)) / 2, Vector2(side, side))
	if controller == &"sign": return draw_sign(self, which, box, Ui.color(ink))
	var shape := Prompts.SHAPES[_about()[1]]
	for part: Array in [[shape[1], ink], [shape[2], &"primary"]]:
		if part[0]: draw_texture_rect(_texture("<path fill='white' d='%s'/>" % part[0], shape[0], side), box, false, Ui.color(part[1]))
