class_name UiScroll
extends ScrollContainer
# What scrolls below a title. As large as the menu around it lets it be, which is what's in it if there's room, see UiSheet.
# Goes to the pictures with fingers, the wheel, and with whatever has the focus.

func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	# Always with room for the bar, or what's in it would change its size along with it
	vertical_scroll_mode = SCROLL_MODE_RESERVE
	follow_focus = true
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	child_entered_tree.connect(func(child: Node) -> void:
		if child is Control and not child is ScrollBar: child.minimum_size_changed.connect(_tell))

# Whether it's always at the last line, until someone scrolls up
var is_at_end := false:
	set(next):
		is_at_end = next
		if next: get_v_scroll_bar().changed.connect(_go_to_end)

var _last_most := 0.0

func _go_to_end() -> void:
	var bar := get_v_scroll_bar()
	if scroll_vertical >= _last_most - bar.page - 4: set_deferred(&"scroll_vertical", ceili(bar.max_value))
	_last_most = bar.max_value

func get_wanted() -> float:
	var wanted := 0.0
	for child in get_children(): if child is Control and not child is ScrollBar: wanted = maxf(wanted, child.get_combined_minimum_size().y)
	return maxf(wanted - get_combined_minimum_size().y, 0)

func _tell() -> void:
	var node := get_parent()
	while node != null and not node is UiSheet: node = node.get_parent()
	if node: (node as UiSheet).queue_sort()

# Panels keep fingers and the wheel to themselves otherwise, and nothing would scroll there
static func let_through(panel: PanelContainer) -> void:
	var node := panel.get_parent()
	while node is Control and not node is UiScroll: node = node.get_parent()
	if node is UiScroll and panel.mouse_filter == MOUSE_FILTER_STOP: panel.mouse_filter = MOUSE_FILTER_PASS

# With room at the edges for the line around what has the focus, and for the bar, which is in the room around the menu
static func around(children: Variant, gap := 16) -> Dictionary: return beside_bar(H.column(children, gap, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL }))
static func at_end(children: Variant, gap := 16) -> Dictionary: return beside_bar(H.column(children, gap, { &"size_flags_horizontal": H.FILL }), { &"is_at_end": true })

static func beside_bar(inner: Dictionary, set_on := {}) -> Dictionary:
	const EDGE := 4
	const BAR := 12
	const WIDTH := 6
	return H.room(Vector4(-EDGE, -EDGE, -BAR, -EDGE), H.of(UiScroll, set_on, H.room(Vector4(EDGE, EDGE, BAR - WIDTH, EDGE), inner, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL })), { &"size_flags_vertical": H.FILL, &"size_flags_horizontal": H.FILL })
