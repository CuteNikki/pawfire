class_name KeyFocus
# Where the keys are on a page or in a question. What was pressed there may be gone, and Godot's own way through a page begins
# nowhere then, or goes on behind a question.

const WAYS: Dictionary[StringName, Side] = { &"ui_up": SIDE_TOP, &"ui_down": SIDE_BOTTOM, &"ui_left": SIDE_LEFT, &"ui_right": SIDE_RIGHT }
const DIRECTIONS: Dictionary[StringName, Vector2] = { &"ui_up": Vector2.UP, &"ui_down": Vector2.DOWN, &"ui_left": Vector2.LEFT, &"ui_right": Vector2.RIGHT }
const NEXT := &"ui_focus_next"
const BEFORE := &"ui_focus_prev"

# Whether the key was for finding what to go on with, and does nothing else. Those who click see nothing of it before they press a key.
static func takes(event: InputEvent, ui: GameUi) -> bool:
	if not event is InputEventKey or not event.pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	var layer := ui.layer()
	if ui.chat.is_open and not ui.menu.page and layer in [null, ui.menu] and not ui.get_viewport().gui_get_focus_owner(): return _finds_chat(event, ui.chat)
	# Whoever only looks at the list of players goes on walking
	if not layer or layer is UiPopover and not ui.has_keys() and not UiState.the.is_in_menu(): return false
	var key := _key_of(event)
	# The arrows move the map
	if not key or WAYS.has(key) and layer == ui.menu and ui.menu.page == &"map": return false
	var focused := layer.get_viewport().gui_get_focus_owner()
	if not focused or not _is_part(focused, layer, ui):
		# Nor are those for it that they held or typed when it came by itself
		if layer == ui.menu and ui.menu.is_unasked and (key == &"ui_accept" or event.echo): return true
		ui.menu.is_unasked = false
		var first := Menu.first_in(layer)
		if first: first.grab_focus()
		return first != null
	if key == &"ui_accept" and not focused is LineEdit and not PadInput.is_in_sight(focused):
		UiScroll.bring_into_view(focused)
		return true
	if key == &"ui_accept" or WAYS.has(key) and _has_use_for(focused, key): return false
	# The arrows go through whatever lies on a page like a controller, as Godot also finds what's behind it, and misses what's scrolled away.
	# Up and down go through all pages like that, which is how they are read.
	if DIRECTIONS.has(key) and layer.is_ancestor_of(focused) and (layer != ui.menu or DIRECTIONS[key].y):
		PadInput.go(layer, focused, DIRECTIONS[key])
		return true
	if layer == ui.menu or not WAYS.has(key):
		var next: Control = focused.find_valid_focus_neighbor(WAYS[key]) if WAYS.has(key) else focused.find_next_valid_focus() if key == NEXT else focused.find_prev_valid_focus()
		if not next or _is_part(next, layer, ui): return false
	var all := PadInput.controls_in(layer)
	# Tab goes from the last one to the first
	var there: Control = PadInput.next_of(focused, all, DIRECTIONS[key]) if WAYS.has(key) else null if not all else all[0 if key == NEXT else -1]
	if there: there.grab_focus()
	return true

# Whoever writes goes on where they were, or closes it
static func _finds_chat(event: InputEvent, chat: ChatBox) -> bool:
	if event.is_action_pressed(&"ui_cancel"): chat.close()
	elif _key_of(event): chat.go_on()
	else: return false
	return true

static func _key_of(event: InputEvent) -> StringName:
	for key: StringName in [NEXT, BEFORE, &"ui_accept"] + WAYS.keys(): if event.is_action_pressed(key, true, true): return key
	return &""

# The chat is next to the menu that the game opens with, for the keys as well
static func _is_part(one: Control, layer: Control, ui: GameUi) -> bool:
	return layer.is_ancestor_of(one) or layer == ui.menu and (ui.chat.is_ancestor_of(one) or UiState.the.is_in_menu() and ui.is_beside_menu(one))

# For going through a text that's being typed, or along a slider
static func _has_use_for(one: Control, key: StringName) -> bool: return (one is LineEdit and one.is_editing() or one is Range) and WAYS[key] in [SIDE_LEFT, SIDE_RIGHT]
