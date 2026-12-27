class_name WindowMode
# Whether the game is in a window or covers the screen that it's on. Only for programs: browsers do that themselves.

const MODES: Dictionary[StringName, Window.Mode] = {
	&"window": Window.MODE_WINDOWED, &"borderless": Window.MODE_FULLSCREEN, &"exclusive": Window.MODE_EXCLUSIVE_FULLSCREEN,
}

# Which of the two the player had last, for going back to it with a key
static var _covers := &"borderless"

static func can_change() -> bool: return not (OS.has_feature("web") or OS.has_feature("mobile"))

static func is_covering(window: Window) -> bool: return window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

# As the setting says
static func follow(window: Window) -> void:
	if not can_change(): return
	var wanted: StringName = Settings.of(&"display")
	if wanted != &"window": _covers = wanted
	# One that is as large as the screen allows stays like that
	if wanted == &"window" and not is_covering(window): return
	if window.mode != MODES[wanted]: window.mode = MODES[wanted]

static func _switches(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	return event.keycode == KEY_F11 or (event.alt_pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER])

# Returns whether it was one of the keys for it
static func input(event: InputEvent) -> bool:
	if not can_change() or not _switches(event): return false
	var next := &"window" if Settings.of(&"display") != &"window" else _covers
	Settings.change({ &"display": next })
	return true
