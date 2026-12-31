class_name UiRoot
extends Control
# What all of the interface is in. It has the theme, and knows the screen and what the player plays with.

# The screen, the theme or what the player uses has changed
signal changed

# How far a stick has to be pushed to count as what the player uses now
const PUSHED := 0.5

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED

func _enter_tree() -> void:
	Ui.root = self
	Ui.is_coarse = _is_for_fingers()
	if Ui.is_coarse: Ui.device = &"touch"
	_measure()
	Settings.the.changed.connect(_follow_setting)
	Input.joy_connection_changed.connect(_follow_connection)
	Input.get_connected_joypads().filter(Pad.is_one).map(Pad.meet)
	look_at_pad()
	get_window().size_changed.connect(_measure)
	get_window().window_input.connect(_look_for_mouse)

func _exit_tree() -> void:
	Settings.the.changed.disconnect(_follow_setting)
	Input.joy_connection_changed.disconnect(_follow_connection)
	get_window().size_changed.disconnect(_measure)
	get_window().window_input.disconnect(_look_for_mouse)
	if Ui.root == self: Ui.root = null

func _follow_setting(name: StringName) -> void:
	if name in [&"theme", &"text_size", &"interface_size", &"less_motion"]: _measure()
	elif name == &"button_icons": look_at_pad()

# Whether the screen is mostly touched, as those of phones and tablets are, and not as those of some laptops
static func _is_for_fingers() -> bool:
	if Settings.is_phone(): return true
	# Some browsers can be touched with a mouse only
	if OS.has_feature("web"): return true if JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches") else false
	const LARGEST_TABLET := 1100.0
	var screen := Vector2(DisplayServer.screen_get_size()) / DisplayServer.screen_get_scale()
	return DisplayServer.is_touchscreen_available() and minf(screen.x, screen.y) < LARGEST_TABLET

# Finds out what the screen is like, and has everything go by it
func _measure() -> void:
	var window := get_window()
	var density := DisplayServer.screen_get_scale() if OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("macos") else 1.0
	if WindowMode.can_change(): density *= String(Settings.of(&"interface_size")).to_float() / 100
	if window.content_scale_factor != density: window.content_scale_factor = density
	var before := [Ui.size, Ui.density, Ui.is_dark, Ui.text_scale, Ui.is_calm, Ui.safe]
	var wanted: StringName = Settings.of(&"theme")
	Ui.size = Vector2(window.size) / density
	Ui.density = density
	Ui.is_dark = _prefers_dark() if wanted == &"system" else wanted == &"dark"
	if _shown_theme != [wanted, Ui.is_dark, density]:
		_shown_theme = [wanted, Ui.is_dark, density]
		BrowserPage.show_theme(wanted, Ui.is_dark)
		LoadingScreen.keep_look(Ui.is_dark, density)
	Ui.text_scale = Settings.TEXT_SIZES[Settings.of(&"text_size")]
	Ui.is_calm = Settings.of(&"less_motion")
	Ui.safe = _safe_edges(window, density)
	if theme and before == [Ui.size, Ui.density, Ui.is_dark, Ui.text_scale, Ui.is_calm, Ui.safe]: return
	var is_same_look := theme != null and before.slice(1, 4) == [Ui.density, Ui.is_dark, Ui.text_scale] and _sizes_before == _sizes()
	_sizes_before = _sizes()
	if not is_same_look: theme = UiTheme.make()
	changed.emit()

# What the theme goes by of how large the screen is
static func _sizes() -> Array[bool]: return [Ui.is_small(), Ui.is_tiny(), Rows.is_tight(), Ui.is_short()]

# Godot doesn't know it in browsers
func _prefers_dark() -> bool:
	if not OS.has_feature("web"): return DisplayServer.is_dark_mode()
	if not _dark_query:
		_dark_query = JavaScriptBridge.get_interface("window").matchMedia("(prefers-color-scheme: dark)")
		_on_dark = JavaScriptBridge.create_callback(func(_event: Array) -> void: _measure())
		_dark_query.addEventListener("change", _on_dark)
	return _dark_query.matches

var _dark_query: JavaScriptObject
var _on_dark: JavaScriptObject
var _sizes_before: Array[bool] = []
var _shown_theme := []

# Around the notch and the bar at the bottom of phones, and what the page has behind the bars of the browser (`pawfireOver` of shell.html)
const SAFE_EDGES := """(() => {
	const probe = document.body.appendChild(document.createElement('div'));
	const sides = ['left', 'top', 'right', 'bottom'];
	probe.style.cssText = 'position:fixed;visibility:hidden;' + sides.map((side) => `padding-${side}:env(safe-area-inset-${side},0px)`).join(';');
	const style = getComputedStyle(probe);
	const over = window.pawfireOver ?? {};
	const found = sides.map((side) => Math.max(parseFloat(style.getPropertyValue(`padding-${side}`)) || 0, over[side] || 0)).join(' ');
	probe.remove();
	return found;
})()"""

static func _safe_edges(window: Window, density: float) -> Vector4:
	if OS.has_feature("web"):
		var sides := str(JavaScriptBridge.eval(SAFE_EDGES)).split_floats(" ")
		return Vector4(sides[0], sides[1], sides[2], sides[3]) if sides.size() == 4 else Vector4.ZERO
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var area := DisplayServer.get_display_safe_area()
	return Vector4(area.position.x, area.position.y, window.size.x - area.end.x, window.size.y - area.end.y) / density

# Whether what's open wants all keys for itself, those for walking as well
func has_keys() -> bool: return false

func set_device(device: StringName) -> void:
	if Ui.device == device: return
	Ui.device = device
	if device == &"pad": UiState.the.change({ &"has_pad": true })
	# The chat is at the other end of the screen for fingers
	theme = UiTheme.make()
	_shown_family = Pad.family
	changed.emit()

# Nothing looks touched, or says what it is, from where a mouse happens to lie. That's until someone uses it, and again once they go on
# with the keys or a controller.
var has_mouse := false
# These don't do anything here by themselves, but may be a part of taking a picture of what the mouse is on
const BESIDE_THE_POINT: Array[Key] = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_PRINT, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_VOLUMEUP]

# Before Godot looks what's below it. Fingers are a mouse as well, for buttons, and so is a trackpad that only scrolls.
func _look_for_mouse(event: InputEvent) -> void:
	if has_mouse or not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventGesture): return
	has_mouse = true
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED

# Not while something is held with it
func rest_mouse() -> void:
	if not has_mouse or Input.get_mouse_button_mask(): return
	has_mouse = false
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED

# Godot only looks what's below the mouse when that moves. What's new is in the corner before it has its place, and a page may move as well.
func _process(_seconds: float) -> void:
	var on := get_viewport().gui_get_hovered_control() if has_mouse and not Input.get_mouse_button_mask() else null
	if on and not Rect2(Vector2.ZERO, on.size).has_point(on.get_local_mouse_position()): get_viewport().update_mouse_cursor_state()

func _input(event: InputEvent) -> void:
	var is_real := event.device != InputEvent.DEVICE_ID_EMULATION
	if event is InputEventScreenTouch and is_real: set_device(&"touch")
	elif event is InputEventMouseButton and event.pressed and is_real: set_device(&"keys")
	elif event is InputEventKey and event.pressed and not event.echo:
		Keys.learn(event)
		# Phones type with keys too, and whoever types may still point at something
		if not get_viewport().gui_get_focus_owner() is LineEdit:
			if event.keycode not in BESIDE_THE_POINT: rest_mouse()
			set_device(&"keys")
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > PUSHED:
		use_pad(event.device)

func use_pad(which: int) -> void:
	rest_mouse()
	Pad.meet(which)
	Pad.follow(which)
	set_device(&"pad")
	_show_family.call_deferred()

# Goes by the controller they used last once more, such as after `Pad.tell`
func look_at_pad() -> void:
	Pad.follow(Pad.which)
	_show_family.call_deferred()

# One that's plugged in is picked up next, unless they play with another one. Something else may be at its place, too.
func _follow_connection(which: int, is_there: bool) -> void:
	Pad.forget(which, is_there)
	if is_there and Pad.is_one(which):
		Pad.meet(which)
		Pad.follow(Pad.which if Ui.device == &"pad" and Pad.is_connected_now() else which)
	_show_family.call_deferred()

var _shown_family := Pad.family

# Once all is heard that came at the same time, as two may do the same
func _show_family() -> void:
	if _shown_family == Pad.family: return
	_shown_family = Pad.family
	changed.emit()
