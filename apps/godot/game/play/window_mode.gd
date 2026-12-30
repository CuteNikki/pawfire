class_name WindowMode
# Whether the game is in a window or covers the screen that it's on. Only for programs: browsers do that themselves.

const MODES: Dictionary[StringName, Window.Mode] = {
	&"window": Window.MODE_WINDOWED, &"borderless": Window.MODE_FULLSCREEN, &"exclusive": Window.MODE_EXCLUSIVE_FULLSCREEN,
}

# Both on a screen where a point is one pixel: `_points`
const SMALLEST := Vector2i(480, 360)
# Where it opens, as project.godot counts them: right where it's told to, or in the middle of the main screen
const GIVEN_PLACE := 0
const MAIN_SCREEN := 1
# Of a window that nobody made larger or smaller yet
const USUAL := Vector2i(1280, 720)
const WIDE := "display/window/size/window_width_override"
const HIGH := "display/window/size/window_height_override"
# How long a desktop takes at most to make a window out of what covered the screen, in seconds. It moves that one around until then.
const SETTLES := 0.15

static var _size := Vector2i.ZERO
static var _is_largest := false
# How it is by then isn't how the player had it
static var _is_put_away := false
# Which of the two the player had last, for going back to it with a key
static var _covers := &"borderless"

static func can_change() -> bool: return not (OS.has_feature("web") or OS.has_feature("mobile"))

static func is_covering(window: Window) -> bool: return window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

# On Wayland, only the player can move windows
static func can_pick_screen() -> bool: return can_change() and DisplayServer.get_screen_count() > 1 and DisplayServer.get_name() != "Wayland"

# It came up as ProgramStart kept it, or as large as it was told to. Only the screen may be a smaller one by now, or gone.
static func start(window: Window) -> void:
	if not can_change() or DisplayServer.get_name() == "headless": return
	window.min_size = _points(SMALLEST)
	window.size_changed.connect(_note.bind(window))
	_note(window)
	if window.mode != Window.MODE_WINDOWED or Arguments.has_size(): return
	if window.size != _fitting(window, window.size) or not _is_on_a_screen(window): _place(window, window.size)

static func _is_on_a_screen(window: Window) -> bool:
	return range(DisplayServer.get_screen_count()).any(func(at: int) -> bool: return DisplayServer.screen_get_usable_rect(at).has_point(window.position + window.size / 2))

# No larger than its screen
static func _fitting(window: Window, size: Vector2i) -> Vector2i:
	var most := DisplayServer.screen_get_usable_rect(window.current_screen).size
	return size if most == Vector2i.ZERO else size.min(most)

# In the middle of its screen
static func _place(window: Window, size: Vector2i) -> void:
	window.size = _fitting(window, size)
	if DisplayServer.get_name() != "Wayland": window.position = _middle(window.current_screen, _fitting(window, size))

static func _middle(screen: int, size: Vector2i) -> Vector2i:
	var place := DisplayServer.screen_get_usable_rect(screen)
	return place.position + (place.size - size) / 2

static func _own_size() -> Vector2i:
	return _size if _size != Vector2i.ZERO else Vector2i(ProgramStart.kept(WIDE, _points(USUAL).x), ProgramStart.kept(HIGH, _points(USUAL).y))

# Macs count windows in pixels too, but most of their screens have two of those where others have one
static func _points(size: Vector2i) -> Vector2i: return Vector2i(size * DisplayServer.screen_get_scale()) if OS.has_feature("macos") else size

# The one that the player picked, or -1 for whichever it is, also while that one isn't there
static func _picked_screen() -> int:
	var screen := String(Settings.of(&"monitor")).to_int() - 1
	return screen if can_pick_screen() and screen < DisplayServer.get_screen_count() else -1

static func _note(window: Window) -> void:
	if _is_put_away or is_covering(window) or window.mode == Window.MODE_MINIMIZED: return
	_is_largest = window.mode == Window.MODE_MAXIMIZED
	if not _is_largest: _size = window.size

# For the next start: when the settings change, and before the program ends
static func keep() -> void:
	if not can_change(): return
	var covers: StringName = Settings.of(&"display")
	var screen := _picked_screen()
	var size := _own_size()
	var settings: Dictionary[String, Variant] = {
		"display/window/size/mode": Window.MODE_MAXIMIZED if covers == &"window" and _is_largest else MODES[covers],
		"display/window/size/initial_position_type": GIVEN_PLACE if screen >= 0 else MAIN_SCREEN,
		WIDE: size.x, HIGH: size.y,
	}
	if screen >= 0: settings["display/window/size/initial_position"] = _middle(screen, size)
	ProgramStart.keep(settings)

# Before the program ends, as that can take a moment. Godot can't hide its only window. On a Mac it would fly to the Dock instead, and on
# Windows one that covers the screen would first become a small one, so those stay until the end.
static func put_away(window: Window) -> void:
	_is_put_away = true
	if OS.get_name() == "Linux" or OS.get_name() == "Windows" and not is_covering(window): window.mode = Window.MODE_MINIMIZED

# As the setting says
static func follow(window: Window) -> void:
	if not can_change(): return
	keep()
	var screen := _picked_screen()
	if screen >= 0 and window.current_screen != screen: window.current_screen = screen
	var wanted: StringName = Settings.of(&"display")
	if wanted != &"window": _covers = wanted
	# One that is as large as the screen allows stays like that
	if wanted == &"window" and not is_covering(window): return
	if window.mode == MODES[wanted]: return
	var had_none := _size == Vector2i.ZERO
	var size := _own_size()
	window.mode = MODES[wanted]
	if wanted != &"window" or not had_none: return
	# One that has covered the screen since it opened has no size of its own to go back to
	await window.get_tree().create_timer(SETTLES).timeout
	if window.mode == Window.MODE_WINDOWED: _place(window, size)

static func key_name() -> String: return "Ctrl + Cmd + F" if OS.has_feature("macos") else "F11"

static func _switches(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	# On a Mac, F11 is for the desktop, and this is what its own programs have
	if OS.has_feature("macos") and event.keycode == KEY_F and event.ctrl_pressed and event.meta_pressed: return true
	return event.keycode == KEY_F11 or (event.alt_pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER])

# Returns whether it was one of the keys for it
static func input(event: InputEvent) -> bool:
	if not can_change() or not _switches(event): return false
	var next := &"window" if Settings.of(&"display") != &"window" else _covers
	Settings.change({ &"display": next })
	return true
