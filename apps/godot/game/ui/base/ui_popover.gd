class_name UiPopover
extends Control
# Something small on top of everything, next to what opened it: UiPopover.open(button, func() -> Variant: return H..., 200).
# It goes away with a press next to it, with what goes back, and once `close` is called.

const GAP := 6
const EDGE := 8
const MOST_TALL := 520.0

static var opened: UiPopover

var anchor: Control
var content: Callable
var width := 0.0
var kind := &"Popover"
signal closed
var _panel := PanelContainer.new()
var _scroll := UiScroll.new()

static func open(by: Control, shows: Callable, its_width := 0.0, its_kind := &"Popover") -> UiPopover:
	if opened: opened.close()
	var popover := UiPopover.new()
	popover.anchor = by
	popover.content = shows
	popover.width = its_width
	popover.kind = its_kind
	opened = popover
	Ui.root.add_child(popover)
	return popover

# How much room there is for one below something, or above it: that has the most of both
static func room_below(by: Control) -> float: return Ui.size.y - Ui.safe.w - by.get_global_rect().end.y - GAP - EDGE
static func room_above(by: Control) -> float: return by.get_global_rect().position.y - Ui.safe.y - GAP - EDGE
static func most_room(by: Control) -> float: return minf(maxf(room_below(by), room_above(by)), MOST_TALL)

# For a picture, which is only as large as there's room for: no bar next to it, nor any room for one
func never_scrolls() -> void:
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	refresh()

func _init() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _exit_tree() -> void: Ui.give_back_cursor(self)

func _ready() -> void:
	Ui.lend_cursor(self)
	_panel.theme_type_variation = kind
	add_child(_panel)
	# Up to the line around the panel, or the one around what has the focus would be cut off
	var around := MarginContainer.new()
	UiScroll.give_room(around, -Vector4.ONE * _room())
	_panel.add_child(around)
	around.add_child(_scroll)
	around.add_child(ScrollFade.new())
	_scroll.has_bar = _room() == 0
	anchor.tree_exiting.connect(close, CONNECT_ONE_SHOT)
	refresh()
	_place()
	if Ui.device == &"pad": _focus_first.call_deferred()
	# Once the text in it knows how many lines it takes
	get_tree().process_frame.connect(_place)

# How far what's in it is from the line around it. What has no room there has its own.
func _room() -> float:
	var box := _panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	return maxf(box.content_margin_left - box.border_width_left, 0)

func _focus_first() -> void:
	var picked := _scroll.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.seen and one.focus_mode == FOCUS_ALL)
	var first: Control = picked[0] if picked else _first_of(_scroll)
	if first: first.grab_focus()

# Whatever comes first in it, as not everything has buttons
func _first_of(node: Node) -> Control:
	if node is Control and node != _scroll and node.focus_mode == FOCUS_ALL and not (node is ScrollBar or node is BaseButton and node.disabled): return node
	for child in node.get_children():
		var found := _first_of(child)
		if found: return found
	return null

# Whether it lies over something, or a part of that
func covers(what: Control) -> bool: return _panel.get_global_rect().intersects(what.get_global_rect())

# Has it show what's new
func refresh() -> void:
	var room := _room()
	var is_barred := _scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_RESERVE
	# The room for a bar is there without one as well
	H.fill(_scroll, H.room(Vector4(room, room, room - UiScroll.WIDTH if room and is_barred else room, room), H.of(UiPopoverContent, {}, content.call()), { &"size_flags_horizontal": H.FILL }))

func _place() -> void:
	if not is_instance_valid(anchor): return
	var room := _panel.get_theme_stylebox(&"panel")
	var by := anchor.get_global_rect()
	var inner := _scroll.get_child(0) as Control
	var beyond := _room() * 2
	var wanted := maxf(width, inner.get_combined_minimum_size().x - beyond + room.get_minimum_size().x)
	# It can't be narrower than that, and would stick out on one side
	wanted = minf(maxf(wanted, _panel.get_combined_minimum_size().x), size.x - EDGE * 2)
	var tall := inner.get_combined_minimum_size().y - beyond + room.get_minimum_size().y
	var below := room_below(anchor)
	var above := room_above(anchor)
	var is_below := minf(tall, MOST_TALL) <= below or below >= above
	var height := minf(minf(tall, MOST_TALL), below if is_below else above)
	var at := Vector2(clampf(by.position.x if by.get_center().x < size.x / 2 else by.end.x - wanted, EDGE, size.x - EDGE - wanted), by.end.y + GAP if is_below else by.position.y - GAP - height)
	# On phones it takes nearly all of the width
	const NEARLY := 0.85
	if wanted > size.x * NEARLY: at.x = (size.x - wanted) / 2
	_panel.position = at.round()
	_panel.size = Vector2(wanted, height).ceil()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed: close()

func _input(event: InputEvent) -> void:
	if not Ui.goes_back(event, self): return
	get_viewport().set_input_as_handled()
	close()

func close() -> void:
	if opened == self: opened = null
	if is_queued_for_deletion(): return
	if is_instance_valid(anchor) and anchor.is_inside_tree() and anchor.focus_mode != FOCUS_NONE: anchor.grab_focus(Ui.device != &"pad")
	closed.emit()
	queue_free()
