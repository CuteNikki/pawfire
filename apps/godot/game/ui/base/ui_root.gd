class_name UiRoot
extends UiBox
# What all of the interface is in. Once a frame, it makes anew what has changed, and gives everything its place.

# How far a finger may move before it scrolls instead of pressing, in pixels
const SLOP := 8.0
# What is left of the speed of a scroll after a second, once it's let go of
const GLIDE := 0.03
# The most rounds of changes that lead to others in one frame
const ROUNDS := 8

var is_dirty := true
var _queue: Array[UiView] = []
# The box that a finger is about to scroll, or scrolls
var _grabbed: UiBox
var _is_dragged := false
var _finger := -1
var _finger_from := Vector2.ZERO
var _finger_scroll := 0.0
var _speed := 0.0
var _gliding: UiBox

func _init() -> void:
	super("relative")
	Ui.root = self
	# After everything else, so that what others have changed is there in the same frame
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS

func _enter_tree() -> void:
	Ui.root = self
	Ui.is_coarse = _is_for_fingers()
	if Ui.is_coarse: Ui.device = &"touch"
	_measure()
	Settings.the.changed.connect(_follow_setting)
	super()

func _exit_tree() -> void:
	Settings.the.changed.disconnect(_follow_setting)
	if Ui.root == self: Ui.root = null

func _ready() -> void:
	super()
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_window().size_changed.connect(_measure)

func _follow_setting(name: StringName) -> void:
	if name in [&"theme", &"text_size", &"less_motion"]: _measure()

# Whether the screen is mostly touched, as those of phones and tablets are, and not as those of some laptops
static func _is_for_fingers() -> bool:
	if Settings.is_phone(): return true
	const LARGEST_TABLET := 1100.0
	var screen := Vector2(DisplayServer.screen_get_size()) / DisplayServer.screen_get_scale()
	return DisplayServer.is_touchscreen_available() and minf(screen.x, screen.y) < LARGEST_TABLET

# Finds out what the screen is like, and works out everything anew if that's different
func _measure() -> void:
	var window := get_window()
	var density := DisplayServer.screen_get_scale() if OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("macos") else 1.0
	if window.content_scale_factor != density: window.content_scale_factor = density
	var next_size := Vector2(window.size) / density
	var is_dark: bool = DisplayServer.is_dark_mode() if Settings.of(&"theme") == &"system" else Settings.of(&"theme") == &"dark"
	var before := [Ui.size, Ui.density, Ui.is_dark, Ui.text_scale, Ui.is_calm, Ui.safe]
	Ui.size = next_size
	Ui.density = density
	Ui.is_dark = is_dark
	Ui.text_scale = Settings.TEXT_SIZES[Settings.of(&"text_size")]
	Ui.is_calm = Settings.of(&"less_motion")
	Ui.safe = _safe_edges(window, density)
	if before != [Ui.size, Ui.density, Ui.is_dark, Ui.text_scale, Ui.is_calm, Ui.safe]: renew()

func _safe_edges(window: Window, density: float) -> Vector4:
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var area := DisplayServer.get_display_safe_area()
	return Vector4(area.position.x, area.position.y, window.size.x - area.end.x, window.size.y - area.end.y) / density

# Works out the look of everything anew
func renew() -> void:
	Ui.version += 1
	if not is_inside_tree(): return
	restyle(true)
	_dirty_all(self)
	is_dirty = true

static func _dirty_all(box: UiBox) -> void:
	box._wide = [-1.0, -1.0]
	box._tall_of = -1.0
	box._known_width = -1.0
	box._is_dirty = true
	box._panel = null
	for child in box.get_children():
		if child is UiBox: _dirty_all(child)

func queue(view: UiView) -> void: _queue.append(view)

func _process(delta: float) -> void:
	flush()
	if _gliding: _glide(delta)

# Has everything made that waits for it, and puts it where it belongs
func flush() -> void:
	for round in ROUNDS:
		var views := _queue
		_queue = []
		for view in views:
			if is_instance_valid(view) and view._is_queued: view.rerender_now()
		if is_dirty:
			is_dirty = false
			position = Vector2.ZERO
			if _is_dirty or size != Ui.size: arrange(Ui.size.x, Ui.size.y)
			placed.emit()
		if not _queue and not is_dirty: return
	push_warning("The interface keeps on changing")

# Everything has its place
signal placed

# --- What the player uses, and scrolling with a finger

func set_device(device: StringName) -> void:
	if Ui.device == device: return
	Ui.device = device
	restyle(true)
	if device == &"pad": UiState.the.change({ &"has_pad": true })
	device_changed.emit()

signal device_changed

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			set_device(&"touch")
			Ui.shows_focus = false
			if _finger < 0: _touch(event)
		elif event.index == _finger: _lift()
	elif event is InputEventScreenDrag and event.index == _finger and event.device != InputEvent.DEVICE_ID_EMULATION: _drag(event)
	elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		set_device(&"keys")
		_hide_focus()
	elif event is InputEventKey and event.pressed and not event.echo:
		Keys.learn(event)
		# Phones type with keys too
		if not get_viewport().gui_get_focus_owner() is LineEdit: set_device(&"keys")

func _hide_focus() -> void:
	if not Ui.shows_focus: return
	Ui.shows_focus = false
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now is UiBox: owner_now._focus()

func _touch(event: InputEventScreenTouch) -> void:
	_gliding = null
	_grabbed = scroller_at(event.position)
	if not _grabbed: return
	_finger = event.index
	_finger_from = event.position
	_finger_scroll = _grabbed.scrolled
	_is_dragged = false
	_speed = 0

func _drag(event: InputEventScreenDrag) -> void:
	if not is_instance_valid(_grabbed): return
	var moved := event.position - _finger_from
	if not _is_dragged:
		if moved.length() < SLOP: return
		# To the side is for something else, such as a slider
		if absf(moved.x) > absf(moved.y):
			_grabbed = null
			return
		_is_dragged = true
		_finger_from = event.position
		moved = Vector2.ZERO
		_let_go(self)
	_grabbed.scroll_to(_finger_scroll - moved.y)
	_speed = -event.velocity.y

func _lift() -> void:
	_finger = -1
	if _is_dragged and is_instance_valid(_grabbed): _gliding = _grabbed
	_grabbed = null

func _glide(delta: float) -> void:
	if not is_instance_valid(_gliding) or absf(_speed) < 5:
		_gliding = null
		return
	_gliding.scroll_to(_gliding.scrolled + _speed * delta)
	_speed *= pow(GLIDE, delta)

# Nothing is pressed anymore, as the finger scrolls
static func _let_go(box: UiBox) -> void:
	if box.is_pressed:
		box.is_pressed = false
		box.restyle()
	for child in box.get_children():
		if child is UiBox: _let_go(child)

# What can be scrolled at a place on the screen, the topmost
func scroller_at(at: Vector2) -> UiBox:
	var found := _find_scrollers(self, at, [])
	return found[-1] if found else null

static func _find_scrollers(box: UiBox, at: Vector2, found: Array[UiBox]) -> Array[UiBox]:
	if not box.visible: return found
	var is_in := box.get_global_rect().has_point(at)
	if box.style.scrolls and box.scroll_most > 0 and is_in: found.append(box)
	if box.clip_contents and not is_in: return found
	for child in box.get_children():
		if child is UiBox: _find_scrollers(child, at, found)
	return found

# Has something in sight that got the focus
func show_focused(box: UiBox) -> void:
	var around := box.up()
	while around:
		if around.style.scrolls: around.reveal(box.get_global_rect(), 8)
		around = around.up()

func hint(_box: UiBox) -> void: pass
