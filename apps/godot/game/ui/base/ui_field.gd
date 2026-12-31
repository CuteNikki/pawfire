class_name UiField
extends LineEdit
# Something to type into. `shown` is what's in it, which `typed` tells about.

signal typed(text: String)
# Enter, or whatever a phone has for it
signal sent

# Whether a phone's keyboard stays open while something else is tapped
var keeps_keyboard := false

# What counts of something typed, such as a name without the spaces around it. It only gets into the field once they are done with it,
# as the next letters would be somewhere else otherwise.
var cleans := func(text: String) -> String: return text

# Whether all that was in it was picked before the newest letters came, which are instead of it then
var was_all_picked := false

var shown := "":
	set(next):
		# Drawn again before the field has told about the newest letters, which would take them out
		if next == shown or _is_typing(next): return
		shown = next
		# Whatever the player is typing comes back from the state the same
		if text != next: _put(next)

# Whether what's shown now can wait until they are done with the field
func _is_typing(next: String) -> bool: return has_focus() and text != next and cleans.call(text) == next

# What can be undone in it is only about this text from now on, not about any before it
func forget_steps() -> void: _put(text)

# The field keeps those steps when it gets another text, so it would bring back what was meant for something else
func _put(next: String) -> void:
	var at := caret_column
	set_block_signals(true)
	clear()
	set_block_signals(false)
	text = next
	caret_column = at

func _init() -> void:
	custom_minimum_size = Vector2(0, 36)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	context_menu_enabled = false
	# See PhoneFields. Godot's own keyboard for pages doesn't open on iPhones.
	add_to_group(&"fields")
	if OS.has_feature("web"): virtual_keyboard_enabled = false
	select_all_on_focus = false
	editing_toggled.connect(func(_is_on: bool) -> void: queue_redraw())
	text_changed.connect(_tell)
	# Letters are only told about with the next frame. When that takes a moment, Enter would be about what was there before them, so
	# keys tell about those first. Nobody else has heard of the key by then, as this is the first to listen.
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion: return
		_tell(text)
		was_all_picked = text != "" and get_selected_text() == text)
	text_submitted.connect(func(last: String) -> void:
		# Whoever has keys types on when it led nowhere. With a controller, Steam's keyboard would stay in front of the page.
		if not keeps_keyboard: keep_editing_on_text_submit = Ui.device == &"keys"
		_tell(last)
		sent.emit())

func _tell(newest: String) -> void:
	if newest == shown: return
	shown = newest
	typed.emit(newest)
	was_all_picked = false

# The field of the chat has no line around it, and no caret either while a controller only is at it
func _draw() -> void: if has_theme_stylebox(&"waits") and has_focus(true) and not is_editing(): draw_style_box(get_theme_stylebox(&"waits"), Rect2(Vector2.ZERO, size))
