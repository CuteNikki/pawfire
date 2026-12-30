class_name Ui
# What everything in the interface goes by: how large the screen is, what the player plays with, light or dark. In pixels of the
# page: a screen with small pixels has several for each of them.

static var size := Vector2(1280, 720)
# How many pixels of the screen there are to one of the page
static var density := 1.0
# What a phone has at its edges: left, top, right, bottom. On an iPhone that's also what its browser has there, with the game behind it.
static var safe := Vector4.ZERO
static var is_dark := false
# &"keys", &"pad" or &"touch": what the player used last
static var device := &"keys"
# Whether the screen is made for fingers
static var is_coarse := false
static var text_scale := 1.0
# Whether everything that comes and goes is there and gone at once
static var is_calm := false
static var root: UiRoot
# What does what the player asks for: the game sets its own
static var game := UiGame.new()

# How much of the screen there is between those edges
static func room() -> Vector2: return size - Vector2(safe.x + safe.z, safe.y + safe.w)

# A phone, whichever way it's held
static func is_small() -> bool: return size.x < 768 or room().y < 576
# One that's held upright, or a window as narrow
static func is_narrow() -> bool: return size.x < 768 and not is_flat()
# One that's held on its side, with room next to a menu, but hardly any above and below
static func is_flat() -> bool: return room().y < 480 and size.x > room().y * 1.5
# The smallest of them
static func is_tiny() -> bool: return size.x < 352
# Laptops, where long menus don't fit in one column
static func is_low() -> bool: return room().y < 864
# Laptops with little room left for the page, where the menu that the game opens with has to be lower
static func is_short() -> bool: return room().y < 760

static func color(name: StringName, alpha := 1.0) -> Color:
	var found: Color = (UiColors.dark if is_dark else UiColors.light)[name]
	return Color(found, found.a * alpha)

# While something gets the focus that the player didn't go to
static var is_quiet := false
static var _heard_in := -1
static var _closes := false

# Plays one of the interface's own sounds. Only one at once: what opens in place of something else is heard without that closing, and
# what gets the focus along with anything else isn't heard as well.
static func sound(name: StringName) -> void:
	var frame := Engine.get_process_frames()
	if name == &"tick":
		if not is_quiet and _heard_in != frame: game.play_sound(name)
		return
	_heard_in = frame
	if name == &"open": _closes = false
	if name != &"close": game.play_sound(name)
	elif not _closes:
		_closes = true
		_close.call_deferred()

static func _close() -> void:
	if _closes: game.play_sound(&"close")
	_closes = false

# While something on the screen needs a cursor. Playing holds the mouse otherwise. Both may be called twice.
static func lend_cursor(to: Object) -> void: HeldMouse.lend(to)
static func give_back_cursor(from: Object) -> void: HeldMouse.give_back(from)

# What goes back a step in a menu: Escape, or a right click on it, unless something is typed there, which a slip would lose
static func goes_back(event: InputEvent, menu: Control) -> bool:
	if event.is_action_pressed(&"ui_cancel"): return true
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_RIGHT: return false
	var on := menu.get_viewport().gui_get_hovered_control()
	return on != null and (on == menu or menu.is_ancestor_of(on)) and not on is LineEdit
