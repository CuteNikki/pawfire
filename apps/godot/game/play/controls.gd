class_name Controls
extends RefCounted
# How the player walks, with whatever they have: keys, a controller, or the stick on the screen (controls.ts)

const WAYS: Dictionary[StringName, Vector2] = {
	&"forward": Vector2(0, -1), &"back": Vector2(0, 1), &"left": Vector2(-1, 0), &"right": Vector2(1, 0),
}
# These always walk, next to the keys the player has picked for it
const ARROWS: Dictionary[int, StringName] = { KEY_UP: &"forward", KEY_DOWN: &"back", KEY_LEFT: &"left", KEY_RIGHT: &"right" }

var stick: TouchStick
var _held: Dictionary[int, bool] = {}
var _jumped := false
# The same for getting down, and whether a button for that is held
var _sank := false
var _sinks := false
# Pressing the stick starts a run that lasts until it's let go of
var _sprints := false
# With the setting for that, a press starts to run and another one ends it
var _is_toggled := false
# The trigger of a controller, which isn't a button that is heard of
var _was_pulled := false

func _init(its_stick: TouchStick) -> void: stick = its_stick

# For keys that nobody else wanted. Returns whether it was one for walking.
func input(event: InputEvent) -> bool:
	if event is InputEventJoypadButton: return _press_button(event)
	if not event is InputEventKey: return false
	var code := Keys.code_of(event)
	if not event.pressed:
		_held.erase(code)
		return false
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return false
	_held[code] = true
	var jumps := code == Keys.of(&"jump")
	if jumps and not event.echo: _jumped = true
	var sinks := code == Keys.of(&"sink")
	if sinks and not event.echo: _sank = true
	if code == Keys.of(&"run") and not event.echo: _toggle()
	return jumps or sinks or _way_of(code) != &""

func _press_button(event: InputEventJoypadButton) -> bool:
	if not event.pressed or Pad.mode != &"play": return false
	match event.button_index:
		JOY_BUTTON_RIGHT_STICK when Settings.of(&"swap_sticks"): _sprints = true
		JOY_BUTTON_LEFT_STICK when not Settings.of(&"swap_sticks"): _sprints = true
		_: return false
	return true

# A key let go of in another window is never heard of here, nor is a thumb lifted off the stick
func let_go() -> void:
	_let_go_of_keys()
	stick.let_go()

func _let_go_of_keys() -> void:
	_held.clear()
	_sinks = false

# Nor is one let go of in a text field. On some keyboards, the slash that starts a command needs Shift.
func type() -> void:
	if _is_held(&"run"): _toggle()
	_let_go_of_keys()

static func _way_of(code: int) -> StringName:
	if code in ARROWS: return ARROWS[code]
	for way in WAYS: if Keys.of(way) == code: return way
	return &""

func _is_held(action: StringName) -> bool: return Keys.of(action) in _held
func _toggle() -> void: _is_toggled = Settings.of(&"run") == &"toggle" and not _is_toggled
func _pulls_trigger() -> bool: return Pad.mode == &"play" and Pad.held.get(&"r2", false)

# The stick that is being pushed, if it's not the keys
func _pushed() -> Vector2:
	if directions(): return Vector2.ZERO
	if Pad.mode == &"play" and Pad.walk: return Pad.walk
	return stick.pushed

func runs() -> bool:
	var is_pulled: bool = Pad.held.get(&"r2", false)
	if is_pulled and not _was_pulled and Pad.mode == &"play": _toggle()
	_was_pulled = is_pulled
	if Settings.of(&"run") != &"toggle": _is_toggled = false
	if not _pushed(): _sprints = false
	return stick.runs or _sprints or (_is_toggled if Settings.of(&"run") == &"toggle" else _holds_run())

func _holds_run() -> bool: return _is_held(&"run") or _pulls_trigger()

# Whether they hold what makes them run, and so mean to go at once instead of only turning
func hurries() -> bool: return Settings.of(&"run") != &"toggle" and _holds_run()

# The same, however they run, but not for those who only push their stick all the way
func means_to_run() -> bool: return runs() and not stick.runs

# Up at 1 and down at -1, for those who fly
func lift() -> float:
	var by_key := float(_is_held(&"jump")) - float(holds_sink())
	if by_key or Pad.mode != &"play": return by_key
	return float(Pad.held.get(&"south", false)) - float(Pad.held.get(&"east", false))

# Whether they hold anything for that, even if it's both and they stay where they are
func holds_lift() -> bool:
	if _is_held(&"jump") or _is_held(&"sink"): return true
	return Pad.mode == &"play" and (Pad.held.get(&"south", false) or Pad.held.get(&"east", false))

func jump() -> void: _jumped = true

# Whether jump was pressed since the last time this was asked, however short the tap
func take_jump() -> bool:
	var jumped := _jumped
	_jumped = false
	return jumped

# For buttons that aren't keys, once they are pressed and once they are let go of
func sink(is_down: bool) -> void:
	_sinks = is_down
	if is_down: _sank = true

func holds_sink() -> bool: return _is_held(&"sink") or _sinks

# Whether that was pressed since the last time this was asked
func take_sink() -> bool:
	var sank := _sank
	_sank = false
	return sank

# How many of the keys for a direction are held
func directions() -> int:
	var count := 0
	for code in _held: if _way_of(code): count += 1
	return count

# How far a stick is pushed, or below 0 if it isn't one that says where to go
func lean() -> float:
	var pushed := _pushed()
	return pushed.length() if pushed else -1.0

# The direction to walk in, seen from the camera, at most 1 long: a stick pushed less walks slower
func direction() -> Vector2:
	var pushed := _pushed()
	if pushed: return pushed
	var way := Vector2.ZERO
	for code in _held:
		var name := _way_of(code)
		if name: way += WAYS[name]
	return way.limit_length(1.0)
