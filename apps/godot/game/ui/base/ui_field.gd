class_name UiField
extends LineEdit
# Something to type into. `shown` is what's in it, which `typed` tells about.

signal typed(text: String)
# Enter, or whatever a phone has for it
signal sent

var shown := "":
	set(next):
		shown = next
		# Whatever the player is typing comes back from the state the same
		if text != next: text = next

func _init() -> void:
	custom_minimum_size = Vector2(0, 36)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	context_menu_enabled = false
	select_all_on_focus = false
	text_changed.connect(func(next: String) -> void:
		shown = next
		typed.emit(next))
	text_submitted.connect(func(last: String) -> void:
		# What was typed right before it only comes afterwards otherwise
		if last != shown:
			shown = last
			typed.emit(last)
		sent.emit())
