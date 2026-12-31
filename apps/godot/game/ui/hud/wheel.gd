class_name Wheel
extends Control
# A wheel to pick from. Hold its key, point and let go. Or tap the key, or use a button that opens it, and click. Or press the
# numbers. Letting go counts as a left click, so that a group stays open after it. With nothing pointed at, it closes the wheel.
# A right click goes back a step: out of a group, or it closes the wheel.
#
# Entries are { id, label, icon, is_off: stays where it is, but can't be picked }. Similar things are a group: that and `slices`,
# which get the wheel to themselves once it's picked.

signal picked(id: String)
signal closed

const OUTER := 152.0
const INNER := 46.0
# How far from the middle the labels are, and the keys that do the same: at the edge, as on a clock
const LABELS := 96.0
const NUMBERS := OUTER - 13
const KEY := Vector2(16, 18)
const ICON := 24.0
# Space between the slices
const GAP := 5.0
# Around the outside of a group, as there's more that way
const RIM := OUTER + 4
const RIM_WIDTH := 3.0
# How close to the edge of the screen it gets
const EDGE := 4.0
# How long a mouse without a cursor is ignored after a click into a group, in ms, as the hand may still be moving
const SETTLE := 160
# Letting go of the key this soon after the wheel or a group opened, in ms, leaves it open to click on
const TAP := 220
# How far a stick has to be pushed to point at a slice
const POINTED := 0.55
const MIDDLE_REACH := 28.0

var entries: Array = []
# What's in the hole in the middle: a `name`, or what a click there does as { icon, label, does }
var middle := {}
# The key that has it open, and what opens or closes it on a controller
var key := 0
var is_held := false

var _group := {}
var _pointed := -1
var _pressed_on := -2
var _aim := Vector2.ZERO
var _opened_at := 0
var _settled_at := 0
var _center := Vector2.ZERO
var _is_in_middle := true
var _grown := 1.0
# The fingers that came down on it
var _fingers: Dictionary[int, bool] = {}

func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP

func _ready() -> void:
	_opened_at = Time.get_ticks_msec()
	HeldMouse.points = true
	Pad.mode = &"menu"
	# Around the cursor, for each slice to be the same small move away, but only for whoever moves one
	_is_in_middle = not is_held or HeldMouse.is_held() or Ui.device == &"pad"
	_center = get_viewport().get_mouse_position()
	_fit()
	Ui.root.changed.connect(_fit)
	_pop()
	Ui.sound(&"open")

# On the screen as a whole, also once a phone is turned
func _fit() -> void:
	if _is_in_middle: _center = _middle_of_screen()
	var room := Vector2(RIM, RIM) + Vector2(EDGE, EDGE)
	var first := Vector2(Ui.safe.x, Ui.safe.y) + room
	_center = _center.clamp(first, (Ui.size - Vector2(Ui.safe.z, Ui.safe.w) - room).max(first))
	AboveWorld.wheel = Rect2(_center - room, room * 2)
	queue_redraw()

func _exit_tree() -> void:
	HeldMouse.points = false
	AboveWorld.wheel = Rect2()

func _middle_of_screen() -> Vector2: return Vector2(Ui.safe.x, Ui.safe.y) + Ui.room() / 2

func _pop() -> void:
	if Ui.is_calm: return
	const POPS := 0.12
	_grown = 0.9
	create_tween().tween_method(func(to: float) -> void:
		_grown = to
		queue_redraw(), _grown, 1.0, POPS)

func slices() -> Array: return _group.slices if _group else entries

# What's in it may be something else by now, but it's only shown that way if everything stays where it is
func change(next: Array) -> void:
	entries = next
	for one: Dictionary in next: if _group and one.id == _group.id: _group = one
	queue_redraw()

func close() -> void:
	if is_queued_for_deletion(): return
	queue_free()
	Ui.sound(&"close")
	closed.emit()

func _show(group: Dictionary) -> void:
	_group = group
	_pointed = -1
	_aim = Vector2.ZERO
	_opened_at = Time.get_ticks_msec()
	_settled_at = _opened_at + SETTLE
	# Also for a key. The click of a mouse is only heard once.
	Ui.sound(&"click")
	_pop()
	queue_redraw()

func _pick(at: int) -> void:
	if at < 0 or at >= slices().size() or slices()[at].get("is_off", false): return
	var one: Dictionary = slices()[at]
	if one.has("slices"):
		_show(one)
		return
	close()
	picked.emit(one.id)

func _step_back() -> void:
	if _group: _show({})
	else: close()

func _pick_middle() -> void:
	if _group:
		_step_back()
		return
	close()
	if middle.has("does"): middle.does.call()

func _point(at: int) -> void:
	if at >= 0 and slices()[at].get("is_off", false): at = -1
	if at == _pointed: return
	_pointed = at
	if at >= 0: Ui.sound(&"tick")
	queue_redraw()

# The slice in a direction from the middle
func _slice_at(way: Vector2) -> int: return posmod(roundi(atan2(way.x, -way.y) / _angle()), slices().size())
func _angle() -> float: return TAU / slices().size()

# --- What the player does

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion(): return
	if event is InputEventKey: _hear_key(event)
	elif event is InputEventMouse: _hear_mouse(event)
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		# One that was there before goes on with what it does, such as walking
		if event is InputEventScreenTouch and event.pressed: _fingers[event.index] = true
		if event.index in _fingers: get_viewport().set_input_as_handled()

func _hear_key(event: InputEventKey) -> void:
	var code := Keys.code_of(event)
	if not event.pressed:
		if code == key: let_go()
		return
	if event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
	if code == KEY_ESCAPE: _step_back()
	elif code >= KEY_1 and code <= KEY_9:
		# The key can go now, and it stays open for the next number
		is_held = false
		_pick(code - KEY_1)
	elif code == key: close()
	else: return
	get_viewport().set_input_as_handled()

# The key that opened it, or its button on the controller, was let go of
func let_go() -> void:
	if not is_held: return
	is_held = false
	if _pointed >= 0: _pick(_pointed)
	elif Time.get_ticks_msec() - _opened_at >= TAP: close()

func _hear_mouse(event: InputEventMouse) -> void:
	get_viewport().set_input_as_handled()
	var has_cursor := not HeldMouse.is_held()
	if event is InputEventMouseMotion:
		var way: Vector2 = event.position - _center
		if not has_cursor:
			# Never further than the edge, so it's a small move back from there
			_aim = (_aim + event.relative).limit_length(OUTER)
			way = _aim
		if not has_cursor and Time.get_ticks_msec() < _settled_at:
			_aim = Vector2.ZERO
			return
		_point(-1 if way.length() < INNER or has_cursor and way.length() > RIM + GAP else _slice_at(way))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed: _step_back()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not has_cursor:
			if not event.pressed: return
			if _pointed >= 0: _pick(_pointed)
			else: _pick_middle()
			return
		var away: Vector2 = event.position - _center
		var on := -1 if away.length() < INNER else _slice_at(away) if away.length() <= RIM else -2
		if event.pressed:
			_pressed_on = on
			_point(maxi(on, -1))
			if on == -2: close()
		elif on == _pressed_on and on != -2:
			# A wheel opens around the mouse, where a click that does nothing should close nothing either. Fingers come there on purpose.
			if slices()[on].get("is_off", false) if on >= 0 else not _group and not middle.has("does") and Ui.device != &"touch": return
			# If that closes it, only that is heard
			Ui.sound(&"click")
			if on >= 0: _pick(on)
			else: _pick_middle()

# With a controller, either stick points. What it pointed at last stays, as the stick springs back first.
func _process(_seconds: float) -> void:
	var way := Pad.walk if Pad.walk.length() > Pad.look.length() else Pad.look
	if way.length() > POINTED: _point(_slice_at(way))

func press_pad(button: StringName) -> void:
	if PadInput.WAYS.has(button): _step(PadInput.WAYS[button])
	elif button == &"south": _pick(_pointed)
	elif button == &"east": _step_back()
	elif button == &"menu": close()

# There are more slices than directions, so each press goes to the next one that way around. From the other side it's straight across.
func _step(way: Vector2) -> void:
	const ACROSS := TAU / 3
	var can := func(at: int) -> bool: return not slices()[posmod(at, slices().size())].get("is_off", false)
	var off := wrapf(atan2(way.x, -way.y) - _pointed * _angle(), -PI, PI)
	if _pointed >= 0 and absf(off) < ACROSS:
		var turn := int(signf(off))
		for i in range(1, roundi(absf(off) / _angle()) + 1):
			if not can.call(_pointed + turn * i): continue
			_point(posmod(_pointed + turn * i, slices().size()))
			return
		return
	# The closest one to it that can be picked
	var to := _slice_at(way)
	for i in range(slices().size()):
		for at: int in [to + i, to - i]: if can.call(at): return _point(posmod(at, slices().size()))

# --- What it looks like

func _arc(index: int, radius: float, less: float) -> PackedVector2Array:
	const ROUND := 72.0
	var steps := ceili(_angle() / TAU * ROUND)
	var points := PackedVector2Array()
	var half := _angle() / 2 - less / radius
	for i in steps + 1: points.append(Vector2.from_angle(index * _angle() - PI / 2 + lerpf(-half, half, float(i) / steps)) * radius)
	return points

func _draw() -> void:
	draw_set_transform(_center, 0, Vector2(_grown, _grown))
	var shown := slices()
	var font := UiFonts.of(&"sans", 700)
	for i in shown.size():
		var one: Dictionary = shown[i]
		var is_pointed := i == _pointed
		var back := Ui.color(&"primary") if is_pointed else Ui.color(&"card", 0.95)
		var points := _arc(i, OUTER, GAP / 2)
		var inside := _arc(i, INNER, GAP / 2)
		inside.reverse()
		points.append_array(inside)
		draw_colored_polygon(points, back)
		points.append(points[0])
		draw_polyline(points, back, 1, true)
		if one.has("slices"): draw_polyline(_arc(i, RIM, GAP / 2 + RIM_WIDTH), back, RIM_WIDTH, true)
		_draw_slice(one, i, font, Ui.color(&"primary-foreground" if is_pointed else &"card-foreground", 0.4 if one.get("is_off", false) else 1.0), is_pointed)
	_draw_middle(font)

# Where what's on a slice goes, from the middle of the wheel: { words, icon, at: the words' corner, lines: the room each of them takes,
# key }
static func layout(label: String, index: int, count: int) -> Dictionary:
	# With only a few of them there's more room for each
	const FEW := 6
	const NARROW := 72.0
	const WIDE := 92.0
	# Long names move towards the middle until they are this far from the key, in steps of a pixel up to so many, or break earlier
	const APART := 3.0
	const FARTHEST := 16
	var way := Vector2.from_angle(index * TAU / count - PI / 2)
	var key_box := Rect2(way * NUMBERS - KEY / 2, KEY)
	var found := {}
	for widest: float in [WIDE, NARROW] if count <= FEW else [NARROW]:
		var words := TextParagraph.new()
		words.width = widest
		words.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_TRIM_END_EDGE_SPACES
		words.alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.line_spacing = -2
		words.add_string(label, UiFonts.of(&"sans", 700), UiTheme.TEXT)
		for closer in FARTHEST + 1:
			var from := way * (LABELS - closer) - Vector2(0, (ICON + 4 + words.get_size().y) / 2)
			var at := from + Vector2(-widest / 2, ICON + 4)
			var lines: Array[Rect2] = []
			var top := at.y
			for i in words.get_line_count():
				var line := words.get_line_size(i)
				lines.append(Rect2(from.x - line.x / 2, top, line.x, line.y))
				top += line.y + words.line_spacing
			found = { words = words, icon = Rect2(from - Vector2(ICON / 2, 0), Vector2(ICON, ICON)), at = at, lines = lines, key = key_box }
			if not lines.any(func(line: Rect2) -> bool: return line.grow(APART).intersects(key_box) or Vector2.ZERO.clamp(line.position, line.end).length() < INNER): return found
	return found

func _draw_slice(one: Dictionary, index: int, font: Font, ink: Color, is_pointed: bool) -> void:
	var spots := layout(one.label, index, slices().size())
	draw_texture_rect(UiIcon.of(one.icon), spots.icon, false, ink)
	spots.words.draw(get_canvas_item(), spots.at, ink)
	if Ui.device != &"keys": return
	var colors := KeyCap.COLORS[&"On" if is_pointed else &""]
	draw_style_box(UiTheme.box(Ui.color(colors[0]), 5), spots.key)
	draw_string(font, spots.key.position + Vector2(0, 13), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, KEY.x, UiTheme.TEXT_SMALL, Ui.color(colors[1]))

func _draw_middle(font: Font) -> void:
	var icon: StringName = &"arrow-left" if _group else middle.get("icon", &"")
	if icon:
		var is_aimed := HeldMouse.is_held() and _pointed < 0
		draw_circle(Vector2.ZERO, MIDDLE_REACH, Ui.color(&"primary" if is_aimed else &"card"), true, -1, true)
		draw_texture_rect(UiIcon.of(icon), Rect2(-ICON / 2, -ICON / 2, ICON, ICON), false, Ui.color(&"primary-foreground" if is_aimed else &"card-foreground"))
	elif middle.has("name"):
		const WIDEST := 64.0
		var line := TextLine.new()
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.width = WIDEST
		line.add_string(middle.name, font, UiTheme.TEXT)
		var wide := minf(WIDEST, line.get_line_width())
		draw_style_box(UiTheme.box(Ui.color(&"card", 0.95), UiTheme.ROUND), Rect2(-wide / 2 - 10, -14, wide + 20, 28))
		line.draw(get_canvas_item(), Vector2(-wide / 2, -line.get_size().y / 2), Ui.color(&"card-foreground"))
