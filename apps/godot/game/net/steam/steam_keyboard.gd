extends RefCounted
# Shows Steam's own keyboard on the screen while the player types into something and may have no other: on a Steam Deck, or with a controller and
# Steam's interface for televisions. What's typed on it comes as if it was a real one.

const SteamLine := preload("res://game/net/steam/steam_line.gd")

var line: SteamLine
# What it's there for, or null
var field: LineEdit

func _init(its_line: SteamLine) -> void:
	line = its_line
	line.closed_keyboard.connect(_leave)

func step() -> void:
	var next := _wanted()
	# The one it was for may be gone
	if not is_instance_valid(field): field = null
	if next == field: return
	field = next
	if field: line.show_keyboard(_place_of(field), field.virtual_keyboard_type == LineEdit.KEYBOARD_TYPE_NUMBER)
	else: line.hide_keyboard()

func _wanted() -> LineEdit:
	if not is_instance_valid(Ui.root) or not Ui.root.is_inside_tree() or not line.is_big(): return null
	# With a television, there's also whoever sits right there with a real one
	if Ui.device == &"keys" and not line.is_deck(): return null
	var has_it := Ui.root.get_viewport().gui_get_focus_owner() as LineEdit
	return has_it if has_it and has_it.is_editing() and has_it.is_visible_in_tree() else null

# In pixels of the window, for the keyboard not to be in front of it
static func _place_of(one: Control) -> Rect2i:
	return Rect2i(one.get_viewport().get_screen_transform() * one.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, one.size))

# The player has put it away, so the controller goes through the page again
func _leave() -> void:
	if is_instance_valid(field): field.unedit()
	field = null
