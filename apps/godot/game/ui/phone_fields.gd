class_name PhoneFields
extends Node
# Phones only open their keyboard for a text field of the page that a finger taps on, and iPhones do it for nothing else. So
# there's a real one on top of each field of the game, which nobody can see: the page tells what happens to it, and where they are
# is told to the page. The same for buttons that open something to type into. The other half is in tools/page/shell.html.

# Less of a field than this can't be tapped, in pixels
const LEAST := 8.0

var _page: JavaScriptObject
var _heard: JavaScriptObject
var _last := ""

static func are_needed() -> bool: return OS.has_feature("web") and Ui.device == &"touch"

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	# After everything has moved
	process_priority = 100
	set_process(OS.has_feature("web"))
	if not OS.has_feature("web"): return
	_page = JavaScriptBridge.get_interface("window")
	_heard = JavaScriptBridge.create_callback(func(told: Array) -> void: _hear(int(told[0]), str(told[1]), str(told[2]), int(told[3])))
	_page.pawfireHeard = _heard

func _process(_seconds: float) -> void: _tell()

func _tell() -> void:
	if not _page.pawfireFields: return
	var all := []
	if are_needed(): for one: Control in get_tree().get_nodes_in_group(&"fields"): if _is_on_top(one): all.append(_about(one))
	var now := JSON.stringify(all)
	if now == _last: return
	_last = now
	_page.pawfireFields(now)

static func _about(one: Control) -> Dictionary:
	var rect := _seen(one)
	var about := { id = one.get_instance_id() % 1_000_000_007, x = rect.position.x, y = rect.position.y, wide = rect.size.x, high = rect.size.y, name = one.accessibility_name }
	var field := one as UiField
	if field: about.merge({
		text = field.text, at = field.caret_column, most = field.max_length, has = field.has_focus(), stays = field.keeps_keyboard,
		numbers = field.virtual_keyboard_type == LineEdit.KEYBOARD_TYPE_NUMBER,
	})
	return about

# As much of it as isn't scrolled away
static func _seen(one: Control) -> Rect2:
	var rect := one.get_global_rect()
	var node := one.get_parent()
	while node:
		if node is ScrollContainer: rect = rect.intersection(node.get_global_rect())
		node = node.get_parent()
	return rect

# Whether a finger would get to it
static func _is_on_top(one: Control) -> bool:
	if not one.is_visible_in_tree(): return false
	# What's in the corners is below the menu, and everything else
	if Ui.root.hud.is_ancestor_of(one) and Ui.root.is_covered(): return false
	var field := one as LineEdit
	if field and not field.editable or one is BaseButton and one.disabled: return false
	if UiPopover.opened and not UiPopover.opened.is_ancestor_of(one): return false
	if UiState.the.asking and not Ui.root.asking.is_ancestor_of(one) and not UiPopover.opened: return false
	var seen := _seen(one)
	return seen.size.x > LEAST and seen.size.y > LEAST

func _hear(id: int, what: String, text: String, at: int) -> void:
	for one: Control in get_tree().get_nodes_in_group(&"fields"):
		if one.get_instance_id() % 1_000_000_007 != id: continue
		if one is UiField: _change(one, what, text, at)
		elif one is BaseButton: one.pressed.emit()
		break
	# At once, as what a tap opens only gets the keyboard right then
	_tell()

static func _change(field: UiField, what: String, text: String, at: int) -> void:
	match what:
		"focus":
			if not field.has_focus(): field.grab_focus()
			if not field.is_editing(): field.edit()
		"blur": field.release_focus()
		"text", "anew":
			field.was_all_picked = what == "anew"
			field.text = text
			field.caret_column = at
			field.text_changed.emit(text)
		"at": field.caret_column = at
		"sent": field.text_submitted.emit(text)
