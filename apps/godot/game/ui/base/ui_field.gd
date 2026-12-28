class_name UiField
extends LineEdit
# Something to type into. `shown` is what's in it, which `typed` tells about.

signal typed(text: String)
# Enter, or whatever a phone has for it
signal sent

# Whether a phone's keyboard stays open while something else is tapped
var keeps_keyboard := false

var shown := "":
	set(next):
		# Drawn again before the field has told about the newest letters, which would take them out
		if next == shown: return
		shown = next
		# Whatever the player is typing comes back from the state the same
		if text != next: text = next

func _init() -> void:
	custom_minimum_size = Vector2(0, 36)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	context_menu_enabled = false
	# See PhoneFields. Godot's own keyboard for pages doesn't open on iPhones.
	add_to_group(&"fields")
	if OS.has_feature("web"): virtual_keyboard_enabled = false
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
