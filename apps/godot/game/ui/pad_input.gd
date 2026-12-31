class_name PadInput
extends Node
# Plays the game, and goes through its menus, with a controller

# What the buttons do while playing, next to jumping and snowballs
const ACTIONS: Dictionary[StringName, StringName] = {
	&"west": &"offer", &"north": &"interact", &"east": &"accept", &"l1": &"emotes", &"r1": &"light", &"l2": &"talk", &"left": &"party", &"view": &"players",
}
# Those to talk with, which goes on while they write
const TALKS: Array[StringName] = [&"talk", &"party"]
# Those that open a wheel, and can close it again
const WHEELS: Array[StringName] = [&"l1", &"north", &"west"]
# How long a direction has to be held to go on by itself, and then between two steps, in seconds
const FIRST := 0.38
const NEXT := 0.12
# How far the stick has to be pushed to go through a menu
const PUSHED := 0.6
# How much of what's shown of a list goes by with one step, where there's nothing to pick in it, and how much may at once on the way to
# something, for all of it to be seen
const SCROLLED := 0.3
const SEEN := 0.75
# How many of these it takes to go all the way along a slider while a direction is held, if it has more steps than that
const SLIDES := 40
# How much worse it is to be off to the side than to be further away
const ASIDE := 3.0

var ui: GameUi
var _which := 0
var _way := Vector2.ZERO
var _wait := 0.0
# What the stick went through last, or 0 while it was for walking. Whoever still holds it when a menu comes up has to let go of it first.
var _through := 0
var _is_from_before := false
# The buttons that did something while playing, to let go of
var _down: Dictionary[StringName, StringName] = {}
var _wheel_button := &""
# The one that goes through what the chat suggests, for as long as it's held
var _chat_button := &""

func _ready() -> void: Input.joy_connection_changed.connect(_follow_connection)

# Whatever was held when the battery ran out is let go of, as nobody hears about that: they would walk on, and be heard by others
func _follow_connection(which: int, is_there: bool) -> void:
	if is_there or which != _which: return
	_wheel_button = &""
	if ui.hud.wheel(): ui.hud.wheel().close()
	for button: StringName in Pad.held.keys(): _hold(button, false)
	Pad.walk = Vector2.ZERO
	Pad.look = Vector2.ZERO

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) > PUSHED:
			_which = event.device
			ui.use_pad(event.device)
		# Godot goes through buttons with it by itself otherwise
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and Pad.BUTTONS.has(event.button_index):
		_which = event.device
		ui.use_pad(event.device)
		var button := Pad.BUTTONS[event.button_index]
		_hold(button, event.pressed)
		# Pressing a stick runs, which is up to the player's legs
		if button in [&"l3", &"r3"]: return
		get_viewport().set_input_as_handled()

func _hold(button: StringName, is_down: bool) -> void:
	if Pad.held.get(button, false) == is_down: return
	Pad.held[button] = is_down
	if is_down: _press(button)
	else: _lift(button)

func _lift(button: StringName) -> void:
	Pad.taken.erase(button)
	Pad.steers.erase(button)
	if button == _chat_button: _chat_button = &""
	if button == _wheel_button:
		_wheel_button = &""
		if ui.hud.wheel(): ui.hud.wheel().let_go()
	if _down.has(button):
		if _down[button] == &"sink": Ui.game.sink(false)
		else: ui.hud.act(_down[button], false)
		_down.erase(button)

func _press(button: StringName) -> void:
	var wheel := ui.hud.wheel()
	if wheel:
		Pad.taken.append(button)
		if button in WHEELS: wheel.close()
		else: wheel.press_pad(button)
		return
	var layer := ui.layer()
	# Whoever writes doesn't jump behind it, but can still talk
	if not layer and ui.chat.is_open and ACTIONS.get(button, &"") not in TALKS: layer = ui.chat
	if layer: Pad.taken.append(button)
	if layer == ui.chat and not ui.layer() and Pad.WAYS.has(button) and Pad.WAYS[button].y:
		_chat_button = button if ui.chat.goes_through(roundi(Pad.WAYS[button].y)) else &""
		_wait = FIRST
	elif layer: _press_in(layer, button)
	elif button == &"menu": ui.show_page(&"list")
	# Who looks at a board goes over it with these, as with the stick
	elif Pad.WAYS.has(button) and UiState.the.board.get("looks") == "board":
		Pad.taken.append(button)
		Pad.steers.append(button)
	elif button == &"south": Ui.game.jump()
	elif button == &"right": Ui.game.snowball()
	elif ACTIONS.has(button):
		if button == &"east" and UiState.the.ghost.flying: return
		_down[button] = ACTIONS[button]
		# Whoever wanted down hasn't seen that yet
		var did := not (button == &"east" and ui.hud.is_just_invited()) and ui.hud.act(ACTIONS[button], true)
		# With nothing to accept it's the one for getting down
		if button == &"east" and not did:
			_down[button] = &"sink"
			Ui.game.sink(true)
		if ui.hud.wheel(): _wheel_button = button

# --- In a menu

func _press_in(layer: Control, button: StringName) -> void:
	var focused := _focused(layer)
	if layer == ui.chat and (button == &"south" and ui.chat.picks() or button == &"east" and ui.chat.steps_back()): return
	match button:
		&"south":
			# Nobody presses what they can't see, nor what has just taken the place of what they pressed
			if Time.get_ticks_msec() - _went_on < AccountPage.TWICE: return
			if focused and not is_in_sight(focused): UiScroll.bring_into_view(focused)
			elif focused is Button:
				if not focused.disabled: focused.pressed.emit()
			elif focused is LineEdit: focused.edit()
			elif not (layer == ui.menu and ui.menu.is_unasked): _move(layer, Vector2.DOWN)
		&"east", &"menu": ui.go_back(button == &"menu")
		&"view": if layer is UiPopover: layer.close()
		&"l1": _change_tab(layer, -1)
		&"r1": _change_tab(layer, 1)

static func _focused(layer: Control) -> Control:
	var focused := layer.get_viewport().gui_get_focus_owner()
	return focused if focused and layer.is_ancestor_of(focused) else null

static func _find(node: Node, check: Callable, into: Array[Control]) -> Array[Control]:
	for child in node.get_children():
		if child is Control and not child.visible: continue
		if child is Control and check.call(child): into.append(child)
		_find(child, check, into)
	return into

# The tab before or after the one that's open
func _change_tab(layer: Control, step: int) -> void:
	var tabs := _find(layer, func(one: Node) -> bool: return one is UiButton and String(one.theme_type_variation).begins_with("Tab"), [])
	for i in tabs.size():
		if not String(tabs[i].theme_type_variation).begins_with("TabOn"): continue
		var next: UiButton = tabs[posmod(i + step, tabs.size())]
		next.pressed.emit()
		next.grab_focus()
		return

func _move(layer: Control, way: Vector2, goes_on := false) -> void:
	ui.menu.is_unasked = false
	if layer == ui.chat and way.y and ui.chat.goes_through(roundi(way.y)): return
	var focused := _focused(layer)
	if focused is HSlider and way.x:
		focused.value += slides(focused, goes_on) * way.x
		if focused is UiSlider: focused.let_go.emit(focused.value)
		return
	go(layer, focused, way)

# One step from what has the focus, or null. Up and down also read a page: a list has to be at its end before anything beyond it is
# gone to, and what's far away in it only is once all between has been seen.
static func go(layer: Control, focused: Control, way: Vector2) -> void:
	var controls := controls_in(layer)
	var next: Control = null
	if not focused: next = Menu.first_in(layer)
	# What's next to something that was scrolled away isn't in sight either
	elif way.x: next = next_of(focused, controls, way) if is_in_sight(focused) else focused
	if next: return _take(next)
	if not way.y: return
	var list := _list_of(focused)
	while list:
		next = _next_in(list, focused, controls, way)
		if next: return _go_to(next, way)
		if _reads_on(list, way): return
		# Wherever in it they are, what comes now is beyond all of it
		var end := list.get_global_rect()
		controls = controls.filter(func(one: Control) -> bool: return list.is_ancestor_of(one) or (one.get_global_rect().get_center().y - end.get_center().y) * way.y >= end.size.y / 2)
		list = _list_of(list.get_parent())
	next = next_of(focused, controls, way) if focused else null
	# A list that's passed on the way is read before that, and one without anything to pick also from the other side of it
	for one: UiScroll in _find(layer, func(node: Node) -> bool: return node is UiScroll, []):
		if focused and one.is_ancestor_of(focused) or next and (one.is_ancestor_of(next) or not _is_before(one, next, way)): continue
		if (not controls.any(one.is_ancestor_of) or _is_before(focused, one, way)) and _reads_on(one, way): return
	if next: _go_to(next, way)

static func _next_in(list: UiScroll, from: Control, controls: Array[Control], way: Vector2) -> Control:
	var inside := controls.filter(func(one: Control) -> bool: return list.is_ancestor_of(one))
	# If that was scrolled away, it's back to it, or on from what can be seen
	if not is_in_sight(from):
		if list.is_gone(from, way): return from
		inside = inside.filter(func(one: Control) -> bool: return not list.is_gone(one, -way))
	return nearest(from, inside, way)

static func _go_to(next: Control, way: Vector2) -> void:
	var list := _list_of(next)
	if not list or list.way_to(next) * way.y <= list.size.y * SEEN or not _reads_on(list, way): _take(next)

static func _take(next: Control) -> void:
	if next.has_focus(): UiScroll.bring_into_view(next)
	next.grab_focus()
	# A controller only passes by: `south` is for typing
	if next is LineEdit and Ui.device == &"pad": next.unedit()

static func _is_before(one: Control, other: Control, way: Vector2) -> bool: return (one.get_global_rect().get_center() - other.get_global_rect().get_center()).dot(way) < 0

# Scrolls on, unless it's at its end
static func _reads_on(list: UiScroll, way: Vector2) -> bool:
	var before := list.scroll_vertical
	list.scroll_vertical += roundi(way.y * list.size.y * SCROLLED)
	return list.scroll_vertical != before

# Whether any of it can be seen in the list it's in
static func is_in_sight(one: Control) -> bool:
	var list := _list_of(one)
	return not list or not list.is_gone(one, Vector2.UP) and not list.is_gone(one, Vector2.DOWN)

# All there is to go through
static func controls_in(layer: Control) -> Array[Control]:
	return _find(layer, func(one: Node) -> bool: return one.focus_mode == Control.FOCUS_ALL and not (one is Button and one.disabled) and not one is ScrollBar and not one is UiScroll, [])

# How far a slider goes at once: a single step for each press, and more of them while it's held
static func slides(slider: Range, goes_on: bool) -> float:
	return maxf(slider.step, snappedf((slider.max_value - slider.min_value) / SLIDES, slider.step)) if goes_on else slider.step

# The next one in a direction, or null. Whoever goes up or down in a list gets to all of it before what's next to that, as what's scrolled away
# is where something else is seen. A list begins with the first thing in it, however far to the side that is, and tabs with the open one.
static func next_of(from: Control, controls: Array[Control], way: Vector2) -> Control:
	var list := _list_of(from) if way.y else null
	var inside := nearest(from, controls.filter(func(one: Control) -> bool: return list.is_ancestor_of(one)), way) if list else null
	if inside: return inside
	var next := nearest(from, controls, way)
	var tabs := next.get_parent() as Tabs if next and way.y else null
	if tabs and not tabs.is_ancestor_of(from): return tabs.open_one()
	var below := _list_of(next) if way == Vector2.DOWN else null
	if not below or below.is_ancestor_of(from): return next
	return controls[controls.find_custom(func(one: Control) -> bool: return below.is_ancestor_of(one))]

static func _list_of(one: Node) -> UiScroll:
	while one and not one is UiScroll: one = one.get_parent()
	return one

# The one that's the closest in a direction, or null. Up and down that's one of the next row, however far to the side.
static func nearest(from: Control, controls: Array[Control], way: Vector2) -> Control:
	var turned := func(control: Control) -> Vector4:
		var box := control.get_global_rect()
		# Turned until the direction is to the right: near, far, low and high
		if way == Vector2.RIGHT: return Vector4(box.position.x, box.end.x, box.position.y, box.end.y)
		if way == Vector2.LEFT: return Vector4(-box.end.x, -box.position.x, box.position.y, box.end.y)
		if way == Vector2.DOWN: return Vector4(box.position.y, box.end.y, box.position.x, box.end.x)
		return Vector4(-box.end.y, -box.position.y, box.position.x, box.end.x)
	var start: Vector4 = turned.call(from)
	var boxes: Dictionary[Control, Vector4] = {}
	# How far away the middle of the first one is that comes
	var row := INF
	var begins := INF
	for control in controls:
		var box: Vector4 = turned.call(control)
		# Only what's past the middle of where we are
		if control == from or box.x + box.y <= start.x + start.y + 1 or box.x < (start.x + start.y) / 2: continue
		boxes[control] = box
		if not way.y or box.x >= begins: continue
		begins = box.x
		row = (box.x + box.y) / 2
	var best: Control = null
	var least := INF
	for control in boxes:
		var box := boxes[control]
		if box.x > row: continue
		var aside := maxf(0, maxf(box.z - start.w, start.z - box.w))
		var cost := maxf(0, box.x - start.y) + aside * ASIDE + absf(box.z + box.w - start.z - start.w) * 0.05
		if cost >= least: continue
		least = cost
		best = control
	return best

# --- What had the focus may go away, by pressing it or by itself. It goes on with what's there instead, as the next press would
# begin at the top otherwise.

# How many frames it takes until a page has what's new on it, and how many until it's looked for again
const MADE := 3
const AGAIN := 30
var _was_on: Control
var _was_in: UiScroll
var _was_at := Rect2()
var _was_named := ""
var _without := 0
var _went_on := -AccountPage.TWICE

func _keep_focus(layer: Control) -> void:
	if layer != _was_on: _without = 0
	_was_on = layer
	if Ui.device != &"pad" or not layer or layer == ui.menu and ui.menu.is_unasked: return
	var on := layer.get_viewport().gui_get_focus_owner()
	if on:
		_without = 0
		_was_at = on.get_global_rect()
		_was_named = on.accessibility_name
		_was_in = _list_of(on)
		return
	_without += 1
	if _without != MADE and _without % AGAIN: return
	# What a page begins with, if that doesn't take them away from what they see
	var first := Menu.first_in(layer)
	if not first: return
	# The same one may be elsewhere now, in a window that got another size. One that does something at once is someone else's, whose turn
	# comes after a press of the same button otherwise.
	var same := controls_in(layer).filter(func(one: Control) -> bool: return _was_named != "" and one.accessibility_name == _was_named and not (one is UiButton and one.is_rash))
	var next: Control = same[0] if same else first if _list_of(first) != _was_in or is_in_sight(first) else _closest()
	_went_on = Time.get_ticks_msec()
	Ui.is_quiet = true
	if not next and layer == ui.menu: ui.menu.focus_first()
	else: _take(next if next else first)
	Ui.is_quiet = false

# The closest to where they were that can be seen in the same list and isn't rash, or null
func _closest() -> Control:
	var best: Control = null
	var least := INF
	for one in controls_in(_was_in):
		if one is UiButton and one.is_rash or not is_in_sight(one): continue
		var box := one.get_global_rect()
		var away := (_was_at.get_center().clamp(box.position, box.end) - _was_at.get_center()).length()
		if away >= least: continue
		least = away
		best = one
	return best

# --- The sticks

func _process(seconds: float) -> void:
	var layer := ui.layer()
	_keep_focus(layer)
	var wheel := ui.hud.wheel()
	Pad.mode = &"look" if ui.is_dressing() else &"menu" if layer or wheel else &"play"
	if _chat_button: _go_on_in_chat(seconds)
	if not Input.get_connected_joypads(): return
	var rest: float = Settings.of(&"dead_zone") / 100.0
	var axis := func(which: JoyAxis) -> float: return Input.get_joy_axis(_which, which)
	var left := Pad.stick(Vector2(axis.call(JOY_AXIS_LEFT_X), axis.call(JOY_AXIS_LEFT_Y)), rest)
	var right := Pad.stick(Vector2(axis.call(JOY_AXIS_RIGHT_X), axis.call(JOY_AXIS_RIGHT_Y)), rest)
	var is_swapped: bool = Settings.of(&"swap_sticks")
	Pad.walk = right if is_swapped else left
	Pad.look = left if is_swapped else right
	_hold(&"l2", axis.call(JOY_AXIS_TRIGGER_LEFT) > Pad.PULLED)
	_hold(&"r2", axis.call(JOY_AXIS_TRIGGER_RIGHT) > Pad.PULLED)
	# On the map the stick goes over that
	_go(layer, _pointed() if layer and not wheel and not (layer == ui.menu and ui.menu.page == &"map") else Vector2.ZERO, seconds)

# As in a menu, while the stick is still for walking
func _go_on_in_chat(seconds: float) -> void:
	_wait -= seconds
	if _wait > 0: return
	_wait = NEXT
	if ui.layer() or not ui.chat.is_open or not ui.chat.goes_through(roundi(Pad.WAYS[_chat_button].y)): _chat_button = &""

func _go(layer: Control, way: Vector2, seconds: float) -> void:
	var before := _way
	_way = way
	var through := layer.get_instance_id() if layer else 0
	if through != _through: _is_from_before = not _through or ui.menu.is_unasked
	_through = through
	if not _way: _is_from_before = false
	if not _way or _is_from_before: return
	_wait -= seconds
	if _way == before and _wait > 0: return
	_wait = NEXT if _way == before else FIRST
	_move(layer, _way, _way == before)

func _pointed() -> Vector2:
	for button in Pad.WAYS: if Pad.held.get(button, false): return Pad.WAYS[button]
	if Pad.walk.length() < PUSHED: return Vector2.ZERO
	return Vector2(signf(Pad.walk.x), 0) if absf(Pad.walk.x) > absf(Pad.walk.y) else Vector2(0, signf(Pad.walk.y))
