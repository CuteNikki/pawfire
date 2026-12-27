class_name HeldMouse
# The mouse, held in place while playing, so that moving it looks around and it never ends up on another screen (mouse.ts)

# How long it takes to notice that it's another window that has taken the mouse, in ms
const SETTLE := 60.0

# Whether it points at something in the game instead of looking around
static var points := false
static var _is_playing := false
# Whether the player wants their cursor for now, and whether they are in another window, which has the mouse then
static var _is_free := false
static var _is_away := false
# What is on the screen that needs a cursor
static var _needs: Dictionary[int, bool] = {}
static var _was_held := false
static var _lost_at := 0.0

static func is_held() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

# From now on, whenever nothing needs a cursor
static func start() -> void:
	_is_playing = true
	_is_free = false
	_is_away = not DisplayServer.window_is_focused()
	update()

static func stop() -> void:
	_is_playing = false
	update()

# Gives the cursor back, until `give_back`
static func lend(to: Object) -> void:
	_needs[to.get_instance_id()] = true
	# Once that is gone, they play on
	_is_free = false
	update()

static func give_back(from: Object) -> void:
	_needs.erase(from.get_instance_id())
	update()

# Gives the player their cursor while they play, or takes it back. Returns whether there was anything to change.
static func toggle() -> bool:
	if not _is_playing or _needs or points or Ui.device != &"keys": return false
	_is_free = not _is_free
	update()
	return true

static func is_free() -> bool: return _is_free

# The mouse is with another window as soon as the player is, whatever the mode says
static func set_away(on: bool) -> void:
	_is_away = on
	# Browsers only give it back for a click
	if on or not OS.has_feature("web"): update()

static func is_wanted() -> bool:
	for id: int in _needs.keys(): if not is_instance_id_valid(id): _needs.erase(id)
	return _is_playing and not _needs and not _is_free and not _is_away and Ui.device == &"keys"

# Browsers may only let go of it for good until the player does something, so this is also for every click and key
static func update() -> void:
	var wanted := is_wanted()
	if wanted == is_held(): return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if wanted else Input.MOUSE_MODE_VISIBLE
	if not wanted: _was_held = false

# Every frame. Returns whether the player took it back with Escape, which only the browser hears then.
static func has_lost_it(window: Window) -> bool:
	var held := is_held()
	if held: _lost_at = 0.0
	elif _was_held and is_wanted(): _lost_at = Time.get_ticks_msec()
	_was_held = held
	if not _lost_at or Time.get_ticks_msec() - _lost_at < SETTLE: return false
	_lost_at = 0.0
	return window.has_focus() and is_wanted()
