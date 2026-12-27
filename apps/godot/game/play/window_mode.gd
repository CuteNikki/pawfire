class_name WindowMode
# Whether the game is in a window or covers the screen that it's on. Only for programs: browsers do that themselves.

const MODES: Dictionary[StringName, Window.Mode] = {
	&"window": Window.MODE_WINDOWED, &"borderless": Window.MODE_FULLSCREEN, &"exclusive": Window.MODE_EXCLUSIVE_FULLSCREEN,
}

# How large the window was, for the next start
const FILE := "user://window.json"
const SMALLEST := Vector2i(480, 360)

static var _size := Vector2i.ZERO
static var _is_largest := false
# Which of the two the player had last, for going back to it with a key
static var _covers := &"borderless"

static func can_change() -> bool: return not (OS.has_feature("web") or OS.has_feature("mobile"))

static func is_covering(window: Window) -> bool: return window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

# On Wayland, only the player can move windows
static func can_pick_screen() -> bool: return can_change() and DisplayServer.get_screen_count() > 1 and DisplayServer.get_name() != "Wayland"

# As large as it was the last time, unless it's told how large to be
static func start(window: Window) -> void:
	if not can_change() or DisplayServer.get_name() == "headless": return
	window.min_size = SMALLEST
	window.size_changed.connect(_note.bind(window))
	if "--resolution" in OS.get_cmdline_args() or not FileAccess.file_exists(FILE): return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not saved is Dictionary: return
	var most := DisplayServer.screen_get_usable_rect(window.current_screen).size
	var wanted := Vector2i(int(saved.get("wide", 0)), int(saved.get("high", 0)))
	if wanted.x >= SMALLEST.x and wanted.y >= SMALLEST.y:
		window.size = wanted if most == Vector2i.ZERO else wanted.min(most)
		if can_pick_screen() or DisplayServer.get_name() != "Wayland": window.move_to_center()
	if saved.get("largest") == true and Settings.of(&"display") == &"window": window.mode = Window.MODE_MAXIMIZED

static func _note(window: Window) -> void:
	if is_covering(window) or window.mode == Window.MODE_MINIMIZED: return
	_is_largest = window.mode == Window.MODE_MAXIMIZED
	if not _is_largest: _size = window.size

# Before the program ends
static func keep() -> void:
	if _size == Vector2i.ZERO and not _is_largest: return
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file: file.store_string(JSON.stringify({ wide = _size.x, high = _size.y, largest = _is_largest }))

# As the setting says
static func follow(window: Window) -> void:
	if not can_change(): return
	var screen := String(Settings.of(&"monitor")).to_int() - 1
	if can_pick_screen() and screen >= 0 and screen < DisplayServer.get_screen_count() and window.current_screen != screen: window.current_screen = screen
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
