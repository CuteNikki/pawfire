class_name UiButton
extends Button
# A button that can have others things in it than text and an icon, and is then as large as they are. It sounds, too.

func _ready() -> void:
	mouse_entered.connect(func() -> void: if not disabled and Ui.device == &"keys": Ui.sound(&"tick"))
	pressed.connect(func() -> void: Ui.sound(&"click"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_CHILD_ORDER_CHANGED: _fit.call_deferred()

# What's in it, inside of its margins
func _fit() -> void:
	if not is_inside_tree(): return
	var room := get_theme_stylebox(&"normal")
	var start := Vector2(room.get_margin(SIDE_LEFT), room.get_margin(SIDE_TOP))
	var ends := Vector2(room.get_margin(SIDE_RIGHT), room.get_margin(SIDE_BOTTOM))
	for child in get_children():
		if not child is Control: continue
		child.position = start
		child.size = size - start - ends
