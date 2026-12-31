class_name UiScroll
extends ScrollContainer
# What scrolls below a title. As large as the menu around it lets it be, which is what's in it if there's room, see UiSheet.
# Goes to the pictures with fingers, the wheel, and with whatever has the focus.

# How far a notch of the wheel goes, in pixels, and how fast it gets there. Browsers say how many pixels it should be, of which
# Godot makes a factor of 1 for each 33.
static var notch := 100.0 / 3 if OS.has_feature("web") else 100.0
const GLIDES := 18.0

func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	# Always with room for the bar, or what's in it would change its size along with it
	vertical_scroll_mode = SCROLL_MODE_RESERVE
	# `_on_focus` does that, as Godot would scroll the same way a second time
	follow_focus = false
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	child_entered_tree.connect(func(child: Node) -> void:
		if child is Control and not child is ScrollBar: child.minimum_size_changed.connect(_tell))

# Not any earlier, as Godot turns it on right before this
func _ready() -> void:
	set_process(false)
	var bar := get_v_scroll_bar()
	bar.self_modulate.a = 0
	# New lines at the end of the chat are nothing that anyone scrolls to
	bar.value_changed.connect(func(value: float) -> void: if not (is_at_end and value >= _room() - CLOSE): _show_bar())

# The bar is only there while someone scrolls or moves the mouse over the list, and for so long after that, in seconds. That there's
# more is seen without it, see ScrollFade.
const STAYS := 1.0
const FADES := 0.25
var _bar_goes: Tween
# Not where what's in it reaches nearly to the edge of the panel
var has_bar := true:
	set(next):
		has_bar = next
		get_v_scroll_bar().mouse_filter = MOUSE_FILTER_STOP if next else MOUSE_FILTER_IGNORE
		if next: return
		if _bar_goes: _bar_goes.kill()
		get_v_scroll_bar().self_modulate.a = 0

func _show_bar() -> void:
	if not has_bar: return
	var bar := get_v_scroll_bar()
	if _bar_goes: _bar_goes.kill()
	_bar_goes = create_tween()
	if bar.self_modulate.a < 1: _bar_goes.tween_property(bar, ^"self_modulate:a", 1.0, 0.0 if Ui.is_calm else FADES / 2)
	_bar_goes.tween_interval(STAYS)
	_bar_goes.tween_callback(_let_bar_go)

# Not from under the mouse, nor while it's held
func _let_bar_go() -> void:
	var bar := get_v_scroll_bar()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or bar.is_visible_in_tree() and Ui.root and Ui.root.has_mouse and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and Rect2(Vector2.ZERO, bar.size).has_point(bar.get_local_mouse_position()):
		_show_bar()
		return
	_bar_goes = create_tween()
	_bar_goes.tween_property(bar, ^"self_modulate:a", 0.0, 0.0 if Ui.is_calm else FADES)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _room() > 0 and is_visible_in_tree() and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()): _show_bar()

func _enter_tree() -> void:
	get_window().size_changed.connect(_hold)
	get_viewport().gui_focus_changed.connect(_on_focus)

func _exit_tree() -> void:
	get_window().size_changed.disconnect(_hold)
	get_viewport().gui_focus_changed.disconnect(_on_focus)

# What was pressed stays under the finger or the mouse, and only what the line around it goes to is shown clear of the fade
func _on_focus(what: Control) -> void: if (what.has_focus(true) or what is LineEdit) and is_ancestor_of(what) and not what is ScrollBar: bring_in(what)

# Scrolls no further than it has to for all of something to be seen, with nothing fading over it
func bring_in(what: Control) -> void:
	scroll_vertical += way_to(what)
	_goal = scroll_vertical

func way_to(what: Control) -> int:
	var room := clampf((size.y - what.size.y) / 2, 0, ScrollFade.height_in(size.y) + UiTheme.RING)
	var from := _place_of(what)
	return roundi(minf(maxf(scroll_vertical, from + what.size.y + room - size.y), from - room)) - scroll_vertical

# Whether something was scrolled away up or down, also right after that, when it hasn't moved yet
func is_gone(what: Control, way: Vector2) -> bool:
	var from := _place_of(what) - scroll_vertical
	return from >= size.y if way == Vector2.DOWN else from + what.size.y <= 0

# Another window size, as when a phone is turned, makes much of the page higher or lower. What was in view stays there: what was at
# the top, how far below the edge that was, and what has the focus if it was seen as well. For so many frames, until all has its place.
const SETTLES := 3
var _settles := 0
var _top: Control
var _top_at := 0.0
var _focused: Control

# How far down on the page something is, wherever that's scrolled to
func _place_of(what: Control) -> float: return what.global_position.y - (get_child(0) as Control).global_position.y

# This comes before anything has moved. While the window is pulled larger or smaller, it's about how it was before that.
func _hold() -> void:
	if is_at_end or _start or not is_visible_in_tree() or get_child_count() == 0: return
	if _settles == 0:
		_top = _find_top() if scroll_vertical > 0 else null
		_top_at = _place_of(_top) - scroll_vertical if _top else 0.0
		var focused := get_viewport().gui_get_focus_owner()
		_focused = focused if focused and is_ancestor_of(focused) and get_global_rect().encloses(focused.get_global_rect()) else null
	_settles = SETTLES
	set_process(true)

# Words rather than buttons, as those may be next to what they are about or below it
func _find_top() -> Control:
	for kind: String in ["Label", "Control"]:
		var first: Control = null
		for one: Control in find_children("*", kind, true, false):
			var place := _place_of(one)
			if one.is_visible_in_tree() and place >= scroll_vertical and place < scroll_vertical + size.y and (not first or place < _place_of(first)): first = one
		if first: return first
	return null

func _keep() -> void:
	# For the line around what has the focus
	const EDGE := 4
	var to := float(scroll_vertical)
	if is_instance_valid(_top) and is_ancestor_of(_top): to = _place_of(_top) - _top_at
	if is_instance_valid(_focused) and is_ancestor_of(_focused):
		var from := _place_of(_focused)
		var end := from + _focused.size.y
		if from < to: to = from - EDGE
		elif end > to + size.y: to = end + EDGE - size.y
	scroll_vertical = roundi(to)
	# Nothing glides away from there
	_goal = scroll_vertical

# Where the wheel is taking it
var _goal := 0.0

# Glides there rather than jumping, and keeps the wheel to itself at both ends as well
func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: return
	accept_event()
	if not event.pressed or event.ctrl_pressed: return
	_let_go_of_start()
	if not is_processing(): _goal = scroll_vertical
	var bar := get_v_scroll_bar()
	var by: float = notch * (event.factor if event.factor > 0 else 1.0)
	_goal = clampf(_goal + (by if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -by), 0, maxf(0, bar.max_value - bar.page))
	set_process(true)

func _process(seconds: float) -> void:
	if _settles > 0:
		_settles -= 1
		_keep()
		if _settles == 0: set_process(false)
		return
	if _start:
		_stay()
		return
	var next := lerpf(scroll_vertical, _goal, 1 - exp(-GLIDES * seconds))
	# At least a pixel, as there are no parts of one
	scroll_vertical = ceili(next) if _goal > scroll_vertical else floori(next)
	if absf(_goal - scroll_vertical) < 1: set_process(false)

# Without gliding there
func go_to_top() -> void:
	if is_at_end: return
	_settles = 0
	set_process(false)
	scroll_vertical = 0

# Whether it's always at the last line, until someone scrolls up
var is_at_end := false:
	set(next):
		if next == is_at_end: return
		is_at_end = next
		var bar := get_v_scroll_bar()
		if next:
			bar.changed.connect(_go_to_end)
			bar.value_changed.connect(_notice)
		else:
			bar.changed.disconnect(_go_to_end)
			bar.value_changed.disconnect(_notice)

# How close to the last line still counts as there, in pixels
const CLOSE := 4.0
var _follows := true
# How much there was to scroll when it was last looked at
var _last_room := 0.0

func _room() -> float: return get_v_scroll_bar().max_value - get_v_scroll_bar().page

# What in it is at the top instead, until someone scrolls, or null: something long that's read from its beginning
var _start: Control
var _start_at := -1

# It's looked for in every frame, as all that's above it may still get higher or lower
func start_at(what: Control) -> void:
	_start = what
	set_process(true)

# Back to what's last, and on with whatever comes next
func go_to_end() -> void:
	_let_go_of_start()
	_follows = true
	_go_to_end()

func _let_go_of_start() -> void:
	if _start or _settles > 0: set_process(false)
	_start = null
	_settles = 0

# Where it's to be, once everything has its place
func _stay() -> void:
	if _start and is_ancestor_of(_start):
		_start_at = clampi(floori(_start.global_position.y - global_position.y) + scroll_vertical, 0, ceili(_room()))
		scroll_vertical = _start_at
		# If it's gone, nothing glides away from there
		_goal = _start_at
	elif _follows: scroll_vertical = ceili(_last_room)

func _go_to_end() -> void:
	_last_room = _room()
	_stay.call_deferred()

# Only what the player does counts, not lines that take up more or less room once they know how wide they are
func _notice(value: float) -> void:
	if _room() != _last_room or _start and roundi(value) == _start_at: return
	_let_go_of_start()
	_follows = value >= _last_room - CLOSE

# How far it goes beyond the room it has, at the top and the bottom together
var beyond := 0.0

# How high what's in it gets at most, before it scrolls
var highest := INF

# How much higher the menu has to be for all of it to be seen
func get_wanted() -> float:
	var wanted := 0.0
	for child in get_children(): if child is Control and not child is ScrollBar: wanted = maxf(wanted, child.get_combined_minimum_size().y)
	return maxf(minf(wanted - beyond, highest) - get_combined_minimum_size().y, 0)

static func give_room(to: MarginContainer, room: Vector4) -> void:
	for i in 4: to.add_theme_constant_override([&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"][i], int(room[i]))

func _tell() -> void:
	var node := get_parent()
	while node != null and not node is UiSheet: node = node.get_parent()
	if node: (node as UiSheet).queue_sort()

# Has the list around something scroll to it, if there is one
static func bring_into_view(what: Control) -> void:
	var node := what.get_parent()
	while node and not node is UiScroll: node = node.get_parent()
	if node and what.is_inside_tree(): (node as UiScroll).bring_in(what)

# Panels keep fingers and the wheel to themselves otherwise, and nothing would scroll there
static func let_through(panel: PanelContainer) -> void:
	var node := panel.get_parent()
	while node is Control and not node is UiScroll: node = node.get_parent()
	if panel.mouse_filter != MOUSE_FILTER_STOP: return
	if node is UiScroll: panel.mouse_filter = MOUSE_FILTER_PASS
	# What nothing in it needs isn't for the world behind it either
	else: panel.mouse_force_pass_scroll_events = false

# With room at the edges for the line around what has the focus, and for the bar, which is in the room around the menu
static func around(children: Variant, gap := 16) -> Dictionary: return beside_bar(H.column(children, gap, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL }))
static func at_end(children: Variant, gap := 16, is_even := false) -> Dictionary: return beside_bar(H.column(children, gap, { &"size_flags_horizontal": H.FILL }), { &"is_at_end": true }, is_even)

# How wide the room for the bar is, and how far what's in it stays away from that
const WIDTH := 8
const BESIDE_BAR := 4
# How far it goes into the bar's room for as much room on the right as on the left, in panels that have next to none of their own.
# There's no bar in those.
const INTO_BAR := 2

static func beside_bar(inner: Dictionary, set_on := {}, is_even := false) -> Dictionary:
	const EDGE := 4
	var right := -INTO_BAR if is_even else BESIDE_BAR
	return H.room(Vector4(-EDGE, -EDGE, -BESIDE_BAR - WIDTH, -EDGE), [H.of(UiScroll, { &"beyond": EDGE * 2.0, &"has_bar": not is_even }.merged(set_on), H.room(Vector4(EDGE, EDGE, right, EDGE), inner, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL })), H.of(ScrollFade)], { &"size_flags_vertical": H.FILL, &"size_flags_horizontal": H.FILL })
