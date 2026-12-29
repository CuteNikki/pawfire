class_name TouchStick
extends Control
# A stick on the screen, for phones (controls.ts). It comes to wherever the thumb lands, or stays in its corner.

# How far a thumb goes from its middle to its edge, in pixels, and to run: further than that, or almost there for those who always do
const REACH := 52.0
const RUNS := 78.0
const ALWAYS := 48.0
const STILL := 0.14
# The part of the screen, from the side and from the top, where a finger takes hold of it if it comes to it
const AREA_WIDTH := 0.45
const AREA_TOP := 0.35
# How far from its middle a finger takes hold of one that stays where it is, next to how large it is
const GRASP := 0.7
# How wide it is and what the thumb is on, in pixels, and how far it is from the edges
const WIDTH := 128.0
const KNOB := 56.0
const ASIDE := 32.0
const ABOVE := 40.0
const LINE := 2.0
# How visible it is while nobody uses it
const WAITS := 0.6

# How far it's pushed, at most 1
var pushed := Vector2.ZERO
var runs := false
# Whether there's any walking to do
var is_on := false:
	set(on):
		if is_on == on: return
		is_on = on
		look_again()
var _finger := -1
var _middle := Vector2.ZERO
var _knob := Vector2.ZERO

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	resized.connect(_let_go)
	Settings.the.changed.connect(_follow_setting)
	UiState.the.changed.connect(func(name: StringName) -> void: if name == &"is_photo": look_again())
	visible = false

func _follow_setting(name: StringName) -> void: if name in [&"walk_side", &"stick_place", &"touch_size", &"touch_visibility"]: _let_go()

# Not in the picture while everything is hidden for a screenshot, where all fingers look around
func _is_wanted() -> bool: return is_on and Ui.device == &"touch" and not UiState.the.is_photo

# After something has changed that decides whether it's there
func look_again() -> void:
	if visible == _is_wanted(): return
	visible = not visible
	_let_go()

# How much room it takes at the bottom of the screen while it waits, in pixels
static func room() -> float: return ABOVE + WIDTH * _size_now() + LINE * 4.0

static func _size_now() -> float: return Settings.TOUCH_SIZES[Settings.of(&"touch_size")]

func _corner() -> Vector2:
	var half := WIDTH * _size_now() / 2.0
	var x := Ui.safe.x + ASIDE + half if Settings.of(&"walk_side") == &"left" else size.x - Ui.safe.z - ASIDE - half
	return Vector2(x, size.y - Ui.safe.w - ABOVE - half)

# Has to hear of fingers before the camera, which gets those this one leaves. Returns whether it was for this.
func input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		look_again()
		if event.pressed: return _grab(event)
		if event.index != _finger: return false
		_let_go()
		return true
	if event is InputEventScreenDrag and event.index == _finger:
		_push(event.position - _middle)
		return true
	return false

func _grab(event: InputEventScreenTouch) -> bool:
	if not visible or _finger >= 0: return false
	var stays: bool = Settings.of(&"stick_place") == &"corner"
	var middle := _corner() if stays else event.position
	if stays:
		if event.position.distance_to(middle) >= WIDTH * _size_now() * GRASP: return false
	else:
		var from_side := event.position.x if Settings.of(&"walk_side") == &"left" else size.x - event.position.x
		if from_side >= size.x * AREA_WIDTH or event.position.y <= size.y * AREA_TOP: return false
	_finger = event.index
	_middle = middle
	_push(event.position - middle)
	return true

func _push(by: Vector2) -> void:
	var its_size := _size_now()
	var reach := REACH * its_size
	runs = by.length() > (ALWAYS if Settings.of(&"always_run") else RUNS) * its_size
	_knob = by.limit_length(reach)
	pushed = _knob / reach if _knob.length() / reach >= STILL else Vector2.ZERO
	queue_redraw()

# Until a finger takes hold of it anew
func let_go() -> void: if _finger >= 0: _let_go()

func _let_go() -> void:
	_finger = -1
	_middle = _corner()
	_push(Vector2.ZERO)

func _draw() -> void:
	var its_size := _size_now()
	var shown: float = Settings.of(&"touch_visibility") / 100.0 * (1.0 if _finger >= 0 else WAITS)
	var middle := _middle if _finger >= 0 else _corner()
	draw_circle(middle, WIDTH * its_size / 2.0, Ui.color(&"tag", 0.15 * shown), true, -1.0, true)
	draw_circle(middle, WIDTH * its_size / 2.0 - LINE / 2.0, Ui.color(&"primary" if runs else &"card", (1.0 if runs else 0.7) * shown), false, LINE, true)
	draw_circle(middle + _knob, KNOB * its_size / 2.0, Ui.color(&"card", shown), true, -1.0, true)
