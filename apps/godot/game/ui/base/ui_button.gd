class_name UiButton
extends Button
# A button that can have other things in it than text and an icon, and is then as large as they need it to be. It sounds, too.

# It took on the color that circles in it have, or lost it: see `behind`
signal colored

# How small it can get, whatever is in it
var least := Vector2.ZERO:
	set(next):
		least = next
		_fit()
# It can't be used for now, and looks like it. With `disabled` alone it looks as always.
var is_off := false:
	set(next):
		is_off = next
		disabled = next
		modulate.a = 0.5 if next else 1.0
# Whether it leads to something to type into, which phones have to know right as it's tapped: see PhoneFields
var opens_field := false:
	set(next):
		opens_field = next
		if next: add_to_group(&"fields")
		elif is_in_group(&"fields"): remove_from_group(&"fields")
# Whether what's in it makes up its size
var holds := true
# What a press sounds like
var clicks := &"click"
# Finds it again, such as after coming back from what it opened
var mark := &""
# Whether it does something at once that nobody should do by pressing the same button twice: it leaves, takes away, unblocks or lets
# others in. No page begins on it, see Menu.
var is_rash := false

# Has what it's in scroll to it
var seen := false:
	set(next):
		if next and not seen: _show_me.call_deferred()
		seen = next

var _is_accent := false

# What's behind an icon or a face in a circle: it has to stand out from the button it's in, if there is one, which gets the same
# color with the mouse on it. `redraw` is called whenever this may have changed.
static func behind(node: Control, redraw := Callable()) -> Color:
	var button := node.get_parent()
	while button and not button is UiButton: button = button.get_parent()
	if not button: return Ui.color(&"accent")
	if redraw and not button.colored.is_connected(redraw): button.colored.connect(redraw)
	return Ui.color(&"card" if button._is_accent else &"accent")

func _look_at_color() -> void:
	const BOXES: Array[StringName] = [&"normal", &"pressed", &"hover", &"disabled", &"hover_pressed"]
	var shown := get_theme_stylebox(BOXES[get_draw_mode()]) as StyleBoxFlat
	var next := shown != null and shown.bg_color.is_equal_approx(Ui.color(&"accent"))
	if next == _is_accent: return
	_is_accent = next
	colored.emit()

func _show_me() -> void:
	var node := get_parent()
	while node and not node is ScrollContainer: node = node.get_parent()
	if node and is_inside_tree(): (node as ScrollContainer).ensure_control_visible(self)

# Before whatever a press does, as that may change what it sounds like
func _init() -> void: pressed.connect(func() -> void: Ui.sound(clicks))

func _ready() -> void:
	draw.connect(_look_at_color)
	mouse_entered.connect(func() -> void: if not disabled and Ui.device == &"keys": Ui.sound(&"tick"))
	focus_entered.connect(func() -> void: if Ui.device == &"pad": Ui.sound(&"tick"))
	child_entered_tree.connect(_take_in)
	for child in get_children(): _take_in(child)

func _take_in(child: Node) -> void:
	if not child is Control: return
	child.minimum_size_changed.connect(_fit)
	_let_through.call_deferred(child)
	_fit.call_deferred()

# Whatever is in it is part of it for the mouse
static func _let_through(node: Node) -> void:
	if not is_instance_valid(node): return
	if node is Control: node.mouse_filter = MOUSE_FILTER_IGNORE
	for child in node.get_children(): _let_through(child)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED: _fit()

# What's in it goes inside of its margins
func _fit() -> void:
	if not is_inside_tree() or not holds: return
	var room := get_theme_stylebox(&"normal")
	var start := Vector2(room.get_margin(SIDE_LEFT), room.get_margin(SIDE_TOP))
	var around := start + Vector2(room.get_margin(SIDE_RIGHT), room.get_margin(SIDE_BOTTOM))
	var needed := least
	for child in get_children():
		if not child is Control or child.top_level: continue
		needed = needed.max(child.get_combined_minimum_size() + around)
		child.position = start
		child.size = size - around
	if custom_minimum_size != needed: custom_minimum_size = needed
