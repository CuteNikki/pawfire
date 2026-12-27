class_name ChatBox
extends UiView
# The chat: bubbles in a corner on top of the world, and a panel with a field to type into once it's opened. Props: `edges`, how
# much of the screen it leaves free, and `place`, which corner it's in, see UiSheet.

# How many lines show while it isn't open. On phones there's less room.
const RECENT := 5
const RECENT_TOUCH := 3
# They fade once nothing has been said for this long, in seconds
const FADE_AFTER := 12.0
const FADES := 0.5
const WIDTH := 384.0
const HIGHEST := 448.0
# How much of a phone its keyboard leaves free
const ABOVE_KEYBOARD := 0.48

# The last line that has shown already, in the menu or at the camp before
static var shown_up_to := -1

signal opened(on: bool)

var is_open := false
var _text := ""
var _picked := 0
# The text for which the suggestions were closed
var _closed_for: Variant = null
var _field: UiField
var _panel: Control
var _faded_at := -1
var _fade: Tween
var _wait := Timer.new()

func mounted() -> void:
	watch(&"chat", &"players", &"friends", &"party", &"party_invites", &"whisper_to", &"to_party", &"phase")
	watch_screen()
	_follow(UiState.the.changed, _hear)
	_faded_at = shown_up_to
	_wait.one_shot = true
	_wait.timeout.connect(_fade_out)
	add_child(_wait)

func _last() -> int: return UiState.the.chat[-1].key if UiState.the.chat else -1

func _hear(name: StringName) -> void:
	if name == &"chat_opened": open()
	if name != &"chat" or is_open: return
	shown_up_to = _last()
	if _fade: _fade.kill()
	modulate.a = 1
	_wait.start(FADE_AFTER)

func _fade_out() -> void:
	if is_open: return
	_fade = create_tween()
	_fade.tween_property(self, ^"modulate:a", 0.0, 0.0 if Ui.is_calm else FADES)
	_fade.tween_callback(func() -> void:
		_faded_at = _last()
		modulate.a = 1
		rerender())

# --- Open and closed

func open(text := "") -> void:
	if text: _text = text
	if not is_open:
		is_open = true
		if _fade: _fade.kill()
		modulate.a = 1
		Ui.lend_cursor(self)
		ChatTalk.pick_reader()
		opened.emit(true)
	H.fill(self, render())
	_field.grab_focus()
	_field.caret_column = _text.length()

func close() -> void:
	if not is_open: return
	is_open = false
	shown_up_to = _last()
	_faded_at = -1
	# It's gone with the next frame, unless someone opens the chat again before that
	if is_instance_valid(_field) and _field.has_focus(): _field.release_focus()
	Ui.give_back_cursor(self)
	_wait.start(FADE_AFTER)
	opened.emit(false)
	rerender()

func _exit_tree() -> void: Ui.give_back_cursor(self)

# Back to the game, which has the same keys. The menu doesn't need them, but phones do need the room.
func _done() -> void: if not UiState.the.is_in_menu() or Ui.device == &"touch": close()

func _input(event: InputEvent) -> void:
	if is_open and event is InputEventMouseButton and event.pressed and is_instance_valid(_panel) and not _panel.get_global_rect().has_point(event.position): close()

# --- Typing

func _type(text: String) -> void:
	_text = text
	_picked = 0
	_closed_for = null
	rerender()

func _write(next: Dictionary) -> void:
	_type(next.text)
	if is_open and is_instance_valid(_field):
		_field.shown = next.text
		_field.caret_column = next.get("at", next.text.length())
	if next.closes: _done()

func _typed() -> String: return _text.left(_field.caret_column) if is_instance_valid(_field) else _text

func _suggested() -> Array[Dictionary]:
	if not is_open or _closed_for == _text: return []
	return ChatTalk.suggest(_typed()).slice(0, Suggestions.MOST)

func _submit() -> void: _write(ChatTalk.send(_text))
func _complete(picked: Dictionary) -> void: _write(ChatTalk.complete(picked, _typed(), _text.substr(_typed().length())))
func _to_everyone() -> void: UiState.the.change({ &"whisper_to": {}, &"to_party": false })

func _on_key(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed: return
	var key: Key = event.keycode
	if key == KEY_BACKSPACE and not _text: _to_everyone()
	var found := _suggested()
	var takes := true
	if key == KEY_ESCAPE:
		if found: _closed_for = _text
		else: close()
	elif key == KEY_TAB:
		if found: _complete(found[mini(_picked, found.size() - 1)])
	elif found and key == KEY_DOWN: _picked = (_picked + 1) % found.size()
	elif found and key == KEY_UP: _picked = (_picked - 1 + found.size()) % found.size()
	elif found and key in [KEY_ENTER, KEY_KP_ENTER] and not event.shift_pressed: takes = _enter(found[mini(_picked, found.size() - 1)])
	else: takes = false
	if not takes: return
	get_viewport().set_input_as_handled()
	rerender()

# Whether it finishes the text with the suggestion, instead of sending it
func _enter(one: Dictionary) -> bool:
	# A name that's already there is ready to be sent
	if one.get("whole", false): return false
	# Nothing was picked yet, so it only asks
	if _picked == 0 and Commands.is_question(_text): return false
	# Nor is there more to say
	if one.kind == "command" and not one.command.needs and _text.strip_edges().to_lower() == Commands.usage_of(one.command): return false
	_complete(one)
	return true

# --- What it looks like

func _reader() -> Dictionary:
	var state := UiState.the
	var kind := &"ReaderWhisper" if state.whisper_to else &"ReaderParty" if state.to_party else &"Reader"
	var ink := &"whisper-foreground" if state.whisper_to else &"party-foreground" if state.to_party else &"foreground"
	var words: String = state.whisper_to.name if state.whisper_to else "Party" if state.to_party else "Everyone"
	const LONGEST := 130.0
	var wide := minf(UiFonts.of(&"sans", 700).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.TEXT_SMALL).x + 1, LONGEST)
	return H.panel(kind, H.row([
		H.icon(&"lock" if state.whisper_to else &"headset" if state.to_party else &"users-round", 14, ink),
		H.label(words, &"SmallBold", { &"theme_override_colors/font_color": Ui.color(ink), &"custom_minimum_size": Vector2(wide, 0), &"text_overrun_behavior": TextServer.OVERRUN_TRIM_ELLIPSIS }),
		H.button("", &"IconButton", _to_everyone, {
			&"icon": &"x", &"least": Vector2(24, 24), &"focus_mode": FOCUS_NONE, &"accessibility_name": "Write to someone else" if state.is_in_menu() else "Talk to everyone again",
			&"theme_override_constants/icon_max_width": 14,
		}) if state.whisper_to or state.to_party else null,
	], 5), { &"size_flags_vertical": H.MIDDLE, &"custom_minimum_size": Vector2(0, 28) })

func _form(is_alone: bool) -> Dictionary:
	var state := UiState.the
	var needs := ChatTalk.needs_reader()
	return H.keyed(&"form", H.panel(&"ChatFormAlone" if is_alone else &"ChatForm", H.row([
		_reader() if not needs else null,
		H.keyed(&"field", H.made(H.of(UiField, {
			&"shown": _text, &"max_length": Protocol.MAX_CHAT_LENGTH, &"theme_type_variation": &"ChatField", &"keep_editing_on_text_submit": true, &"keeps_keyboard": true, &"accessibility_name": "Chat message",
			&"placeholder_text": "Who is it for?" if needs else "Say something" if state.whisper_to or state.to_party else "Say something, or / for more",
		}, null, { &"typed": _type, &"sent": _submit, &"gui_input": _on_key }), func(field: UiField) -> void: _field = field)),
		H.button("", &"Send", _submit, { &"icon": &"send-horizontal", &"least": Vector2(32, 32), &"focus_mode": FOCUS_NONE, &"accessibility_name": "Send", &"size_flags_vertical": H.MIDDLE }),
	], 6)))

func render() -> Variant:
	var edges: Vector4 = props.edges
	var is_touch := Ui.device == &"touch"
	var width := minf(WIDTH, Ui.size.x - edges.x - edges.z)
	var lines := UiState.the.chat
	if not is_open:
		var recent := lines.slice(-(RECENT_TOUCH if is_touch else RECENT))
		if not recent or recent[-1].key <= _faded_at: return null
		return H.room(edges, H.column(ChatGroups.group(recent).map(ChatLinesView.in_world.bind(width)), 8, {
			&"alignment": BoxContainer.ALIGNMENT_BEGIN if props.place.y == 0 else BoxContainer.ALIGNMENT_END, &"custom_minimum_size": Vector2(width, 0),
			&"size_flags_horizontal": Control.SIZE_SHRINK_BEGIN if props.place.x == 0 else Control.SIZE_SHRINK_END, &"mouse_filter": MOUSE_FILTER_IGNORE,
		}), { &"mouse_filter": MOUSE_FILTER_IGNORE })
	var found := _suggested()
	var inner: Variant = null
	if found: inner = H.keyed(&"found", Suggestions.list(found, _picked, _complete))
	elif lines: inner = H.keyed(&"lines", UiScroll.at_end(ChatGroups.group(lines).map(ChatLinesView.in_panel.bind(width - 80)), 10))
	var body: Variant = H.keyed(&"body", H.room(Vector4(6, 6, 6, 6) if found else Vector4(12, 10, 12, 10), inner, { &"size_flags_vertical": H.FILL })) if inner else null
	# On phones it's at the top of what the keyboard leaves free while someone types
	var most := Vector2(width, Ui.size.y * ABOVE_KEYBOARD if is_touch else minf(HIGHEST, Ui.size.y * 0.7))
	return H.keyed(&"open", H.of(UiSheet, { &"edges": Ui.safe + Vector4(8, 8, 8, 8) if is_touch else edges, &"most": most, &"place": Vector2(0.5, 0) if is_touch else props.place },
		H.made(H.panel(&"ChatPanel", H.column([_form(not body), body] if is_touch else [body, _form(not body)], 0)), func(panel: Control) -> void: _panel = panel)))
