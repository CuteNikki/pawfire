class_name UiSlider
extends HSlider
# A slider that only tells about what the player does with it

signal picked(value: float)
signal let_go(value: float)

# Where it is
var shown := 0.0:
	set(next):
		shown = next
		set_value_no_signal(next)

func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(60, 26)
	# The wheel is for the page, which gets it anyway. Fingers aren't, or it would scroll along with them.
	scrollable = false
	mouse_filter = MOUSE_FILTER_STOP
	value_changed.connect(func(next: float) -> void:
		picked.emit(next)
		Ui.sound(&"tick"))
	for change: Signal in [focus_entered, focus_exited]: change.connect(queue_redraw)
	drag_ended.connect(func(_has_changed: bool) -> void: let_go.emit(value))

# Godot only has the knob glow a little, which is hard to see
func _draw() -> void: if has_focus(true): draw_style_box(get_theme_stylebox(&"focus"), Rect2(Vector2.ZERO, size))
