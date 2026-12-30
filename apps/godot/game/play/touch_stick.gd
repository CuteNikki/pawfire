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
# first, in seconds, and before that has gone further than this, in pixels
const TOGETHER := 0.3
const RESTS := 2.5
# So close to each other, no two hands have their thumbs. And further apart sideways than that, no hand has two of its fingers.
const CLOSE := 90.0
const APART := 350.0
# In between, it's one once both have gone this far towards each other or away, and at most so much of that aside. The second one has to
# do so right after the first, in seconds, and before that has gone too far for it.
const PINCHES := 8.0
const ASKEW := 0.8
const RIGHT_AFTER := 0.07
const DECIDED := 40.0
# And for no longer than this after the first of them began, in seconds, or a look long after would end the walk
const LASTS := 0.4
# Two next to each other, one of them on the other side of the screen, lie as two thumbs do, and may walk one way and look the other at the
# same moment, so those always walk. How much higher than the other one of them is at most for that, as a share of how far apart they are.
const LEVEL := 0.5
# When one of them is lifted and the other one still moves later than this, in seconds, and by more than this, in pixels, it's a thumb that
# walks after all. One that only lies there doesn't.
const STAYS := 0.15
const STIRS := 6.0

# The finger that was on it until it turned out to be half of a pinch, which is for the camera from then on, or -1
static var given := -1
# The one that came back to it after that, which the camera has to forget, or -1
static var taken := -1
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
var _since: Dictionary[int, float] = {}
var _at: Dictionary[int, Vector2] = {}
var _may_pinch := false
# When the first of the two began to move, or -1
var _began := -1.0
var _now := 0.0
# For how long the finger that was given away has been the only one, and where it lay then
var _alone := 0.0
var _lay := Vector2.ZERO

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
func _process(seconds: float) -> void:
	look_again()
	_now += seconds
	if _may_pinch: _judge()
	var is_alone := given in _landed and _landed.size() == 1
	if not is_alone or _alone <= STAYS: _lay = _at.get(given, Vector2.ZERO)
	elif visible and _at[given].distance_to(_lay) > STIRS: _take_back()
	_alone = _alone + seconds if is_alone else 0.0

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
	if event is InputEventScreenDrag and event.index == _finger and input(event): get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed and event.index in _landed: input(event)

# Has to hear of fingers before the camera, which gets those this one leaves. Returns whether it was for this.
func input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		look_again()
		return _land(event) if event.pressed else _lift(event.index)
	if not event is InputEventScreenDrag: return false
	if event.index in _at: _at[event.index] = event.position
	if event.index != _finger: return false
	_push(event.position - _middle)
	return true

func _land(event: InputEventScreenTouch) -> bool:
	_landed[event.index] = event.position
	_at[event.index] = event.position
	_since[event.index] = _now
	_forget(event.index)
	var is_mine := _grab(event)
	_began = -1.0
	_may_pinch = _finger >= 0 and _landed.size() == 2 and _came_together()
	if not _may_pinch or not _is_close(): return is_mine
	_give_up()
	return false

func _lift(index: int) -> bool:
	for known: Dictionary in [_landed, _at, _since]: known.erase(index)
	_forget(index)
	_may_pinch = false
	if index != _finger: return false
	_let_go()
	return true

func _came_together() -> bool:
	var both := _landed.keys()
	if absf(_since[both[0]] - _since[both[1]]) > TOGETHER: return false
	return both.all(func(one: int) -> bool: return _at[one].distance_to(_landed[one]) < RESTS) and absf(_landed[both[0]].x - _landed[both[1]].x) < APART

func _is_close() -> bool:
	var both := _landed.values()
	return (both[0] as Vector2).distance_to(both[1]) < CLOSE

# Once a frame, as the fingers are heard of one after the other and where they are only belongs together after the last one
func _judge() -> void:
	var gone := _at.keys().map(func(one: int) -> float: return _at[one].distance_to(_landed[one]))
	if gone.max() < RESTS: return
	if _began < 0.0: _began = _now
	if gone.min() < RESTS and _now - _began >= RIGHT_AFTER: _may_pinch = false
	elif _is_pinch(): _give_up()
	elif gone.max() > DECIDED or _now - _began > LASTS: _may_pinch = false

# Whether both go along the line between them, and against each other
func _is_pinch() -> bool:
	var both := _landed.keys()
	var line := _landed[both[0]].direction_to(_landed[both[1]])
	if absf(line.y) < LEVEL and not both.all(func(one: int) -> bool: return _is_on_its_side(_landed[one])): return false
	var along: Array[float] = []
	for one: int in both:
		var gone := _at[one] - _landed[one]
		along.append(gone.dot(line))
		if absf(along[-1]) < PINCHES or absf(gone.cross(line)) > absf(along[-1]) * ASKEW: return false
	return along[0] * along[1] < 0.0

static func _forget(index: int) -> void:
	if index == given: given = -1
	if index == taken: taken = -1

func _give_up() -> void:
	given = _finger
	_let_go()

func _take_back() -> void:
	taken = given
	given = -1
	_finger = taken
	_middle = _corner() if Settings.of(&"stick_place") == &"corner" else _landed[_finger]
	_push(_at[_finger] - _middle)

func _grab(event: InputEventScreenTouch) -> bool:
	if not visible or _finger >= 0: return false
	var stays: bool = Settings.of(&"stick_place") == &"corner"
	var middle := _corner() if stays else event.position
	if stays:
		if event.position.distance_to(middle) >= WIDTH * _size_now() * GRASP: return false
	else:
		if not _is_on_its_side(event.position) or event.position.y <= size.y * AREA_TOP: return false
	_finger = event.index
	_middle = middle
	_push(event.position - middle)
	return true

func _is_on_its_side(at: Vector2) -> bool: return (at.x if Settings.of(&"walk_side") == &"left" else size.x - at.x) < size.x * AREA_WIDTH

func _push(by: Vector2) -> void:
	var its_size := _size_now()
	var reach := REACH * its_size
	runs = by.length() > (ALWAYS if Settings.of(&"always_run") else RUNS) * its_size
	_knob = by.limit_length(reach)
	pushed = _knob / reach if _knob.length() / reach >= STILL else Vector2.ZERO
	queue_redraw()

# Until a finger takes hold of it anew. Those that are there may be gone without a word.
func let_go() -> void:
	for known: Dictionary in [_landed, _at, _since]: known.clear()
	given = -1
	if _finger >= 0: _let_go()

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
