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

# Two fingers may be a pinch instead of two thumbs, one that walks and one that looks around, if the second one lands so soon after the
# first, in ms, and before that has gone further than this, in pixels
const TOGETHER := 300
const RESTS := 8.0
# So close to each other, no two hands have their thumbs. And further apart sideways than that, no hand has two of its fingers.
const CLOSE := 110.0
const APART := 350.0
# In between, it's one once both have gone this far towards each other or away, and at most so much of that aside. It isn't anymore once
# one of them has gone that far without it.
const PINCHES := 8.0
const ASKEW := 0.8
const DECIDED := 40.0
# Two next to each other lie as two thumbs do, so there both have to go at the same time: this share of the way of the other one. How
# much higher than the other one of them is at most for that, as a share of how far apart they are.
const LEVEL := 0.35
const EVEN := 0.75

# The finger that was on it until it turned out to be half of a pinch, which is for the camera from then on, or -1
static var given := -1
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
# Where the fingers on the world have landed, when, and where they are now
var _landed: Dictionary[int, Vector2] = {}
var _since: Dictionary[int, int] = {}
var _at: Dictionary[int, Vector2] = {}
var _may_pinch := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	resized.connect(_let_go)
	Settings.the.changed.connect(_follow_setting)
	UiState.the.changed.connect(func(name: StringName) -> void: if name == &"is_photo": look_again())
	visible = false

func _follow_setting(name: StringName) -> void: if name in [&"walk_side", &"stick_place", &"touch_size", &"touch_visibility"]: _let_go()

# Not in the picture while everything is hidden for a screenshot, where all fingers look around, nor beside a menu, as the buttons for the
# other thumb
func _is_wanted() -> bool: return is_on and Ui.device == &"touch" and not UiState.the.is_photo and not (Ui.root and Ui.root.has_keys())

# Menus come and go without a word to anyone out here
func _process(_seconds: float) -> void: look_again()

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

# Its finger goes on with it over a hint, a button or a wheel, which would have what's done there for themselves
func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch and not event is InputEventScreenDrag or event.index != _finger: return
	if event is InputEventScreenDrag and input(event): get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed: input(event)

# Has to hear of fingers before the camera, which gets those this one leaves. Returns whether it was for this.
func input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		look_again()
		return _land(event) if event.pressed else _lift(event.index)
	if not event is InputEventScreenDrag: return false
	if event.index in _at:
		if _may_pinch: _may_pinch = _at[event.index].distance_to(_landed[event.index]) < DECIDED
		_at[event.index] = event.position
	# They are heard of one after the other, so where they are only belongs together after the last one
	if _may_pinch and event.index == _at.keys().max() and _is_pinch(): _give_up()
	if event.index != _finger: return false
	_push(event.position - _middle)
	return true

func _land(event: InputEventScreenTouch) -> bool:
	_landed[event.index] = event.position
	_at[event.index] = event.position
	_since[event.index] = Time.get_ticks_msec()
	if event.index == given: given = -1
	var is_mine := _grab(event)
	_may_pinch = _finger >= 0 and _landed.size() == 2 and _came_together()
	if not _may_pinch or not _is_close(): return is_mine
	_give_up()
	return false

func _lift(index: int) -> bool:
	for known: Dictionary in [_landed, _at, _since]: known.erase(index)
	if index == given: given = -1
	_may_pinch = false
	if index != _finger: return false
	_let_go()
	return true

func _came_together() -> bool:
	var both := _landed.keys()
	if absi(_since[both[0]] - _since[both[1]]) > TOGETHER: return false
	return both.all(func(one: int) -> bool: return _at[one].distance_to(_landed[one]) < RESTS) and absf(_landed[both[0]].x - _landed[both[1]].x) < APART

func _is_close() -> bool:
	var both := _landed.values()
	return (both[0] as Vector2).distance_to(both[1]) < CLOSE

# Whether both go along the line between them, and against each other
func _is_pinch() -> bool:
	var both := _landed.keys()
	var line := _landed[both[0]].direction_to(_landed[both[1]])
	var along: Array[float] = []
	for one: int in both:
		var gone := _at[one] - _landed[one]
		along.append(gone.dot(line))
		if absf(along[-1]) < PINCHES or absf(gone.cross(line)) > absf(along[-1]) * ASKEW: return false
	if along[0] * along[1] > 0.0: return false
	return absf(line.y) > LEVEL or minf(absf(along[0]), absf(along[1])) > maxf(absf(along[0]), absf(along[1])) * EVEN

func _give_up() -> void:
	given = _finger
	_let_go()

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
	_may_pinch = false
	_middle = _corner()
	_push(Vector2.ZERO)

func _draw() -> void:
	var its_size := _size_now()
	var shown: float = Settings.of(&"touch_visibility") / 100.0 * (1.0 if _finger >= 0 else WAITS)
	var middle := _middle if _finger >= 0 else _corner()
	draw_circle(middle, WIDTH * its_size / 2.0, Ui.color(&"tag", 0.15 * shown), true, -1.0, true)
	draw_circle(middle, WIDTH * its_size / 2.0 - LINE / 2.0, Ui.color(&"primary" if runs else &"card", (1.0 if runs else 0.7) * shown), false, LINE, true)
	draw_circle(middle + _knob, KNOB * its_size / 2.0, Ui.color(&"card", shown), true, -1.0, true)
