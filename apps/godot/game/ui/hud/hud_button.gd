class_name HudButton
extends UiButton
# Floats over the world, in a corner. It may have its key or something else small in its own corner, and a number of things that wait
# for an answer.

var corner := "":
	set(next):
		corner = next
		queue_redraw()
# Its code, or 0
var key := 0:
	set(next):
		key = next
		queue_redraw()
# What's written on it, which browsers only learn once it's typed
var words := "":
	set(next):
		words = next
		queue_redraw()
var count := 0:
	set(next):
		count = next
		queue_redraw()
# Whether it does what it does as soon as it's touched, not once the finger is gone. It's for thumbs only, then.
var is_quick := false:
	set(next):
		is_quick = next
		mouse_filter = MOUSE_FILTER_IGNORE if next else MOUSE_FILTER_STOP
# The finger on it is gone, wherever it went
signal lifted
var _finger := -1

# Their keys stay with the game
func _init() -> void: focus_mode = FOCUS_NONE

# `action` is what has a key for the same
static func of(icon: StringName, label: String, action: StringName, on_press: Callable, more := {}) -> Dictionary:
	var about := "%s (%s)" % [label, Keys.name_for(action)] if action else label
	var key := KeyCap.shown(action) if action else 0
	return H.of(HudButton, {
		&"theme_type_variation": &"Round", &"icon": UiIcon.of(icon), &"tooltip_text": about, &"accessibility_name": label, &"key": key, &"words": Keys.short_of(key) if key else "", &"size_flags_vertical": H.MIDDLE,
	}.merged(more, true), null, { &"pressed": on_press })

# While something covers them that has buttons of its own, such as the benchmark
static var are_covered := false

# Godot only makes clicks of the first finger, which may be the one that walks
func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch or event.device == InputEvent.DEVICE_ID_EMULATION or not is_visible_in_tree() or are_covered: return
	if event.pressed:
		if disabled or not (is_quick or event.index) or not get_global_rect().has_point(event.position): return
		_finger = event.index
		get_viewport().set_input_as_handled()
		if is_quick:
			self_modulate = Ui.color(&"primary")
			pressed.emit()
	elif event.index == _finger:
		_finger = -1
		lifted.emit()
		self_modulate = Color.WHITE
		get_viewport().set_input_as_handled()
		if not is_quick and get_global_rect().has_point(event.position): pressed.emit()

func _badge(words: String, at: Vector2, back: StyleBox, ink: Color, room: float, high: float) -> void:
	var font := get_theme_font(&"font", &"SmallInk")
	var letters := UiTheme.TEXT_SMALL
	var wide := maxf(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x, high - room * 2)
	var box := Rect2(at - Vector2(wide + room * 2, 0), Vector2(wide + room * 2, high))
	draw_style_box(back, box)
	draw_string(font, box.position + Vector2(room, (high + font.get_ascent(letters) - font.get_descent(letters)) / 2), words, HORIZONTAL_ALIGNMENT_CENTER, wide, letters, ink)

func _draw() -> void:
	const OUT := 4.0
	const KEY_HIGH := 17.0
	const SIGN := 11.0
	var low := size + Vector2(OUT, OUT + 2 - KEY_HIGH)
	if corner: _badge(corner, low, UiTheme.lined(UiTheme.box(Ui.color(&"muted"), 4), Ui.color(&"input")), Ui.color(&"muted-foreground"), 5, KEY_HIGH)
	if key in Keys.SIGNS:
		_badge("", low, UiTheme.box(Ui.color(&"foreground"), 5), Color.TRANSPARENT, 5, KEY_HIGH)
		PromptIcon.draw_sign(self, Keys.SIGNS[key], Rect2(low + Vector2(-(KEY_HIGH + SIGN) / 2, (KEY_HIGH - SIGN) / 2), Vector2(SIGN, SIGN)), Ui.color(&"card"))
	elif words: _badge(words, low, UiTheme.box(Ui.color(&"foreground"), 5), Ui.color(&"card"), 5, KEY_HIGH)
	if count: _badge(str(count), Vector2(size.x + OUT, -OUT), UiTheme.box(Ui.color(&"primary"), UiTheme.ROUND), Ui.color(&"primary-foreground"), 5, 20)
