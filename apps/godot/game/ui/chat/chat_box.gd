class_name ChatBox
extends UiView
# The chat: bubbles in a corner on top of the world, and a panel with a field to type into once it's opened. Props: `edges`, how
# much of the screen it leaves free, and `place`, which corner it's in, see UiSheet.

# How many lines show while it isn't open. On phones there's less room.
const RECENT := 5
const RECENT_TOUCH := 3
# Each of them goes this long after it was said, however often the chat is opened and closed meanwhile, in ms. What's older only
# shows in the open chat.
const STAYS := 12_000
const WIDTH := 384.0
const HIGHEST := 464.0
# Between the panel and what's in it, how high a line to write in is, and the line around the panel
const ROOM := 6
const ONE_LINE := 32
const BORDER := 1
# Between whom it's for, the field and the button, how much of the row the field gets at least, for a few words to be seen in it, and how long
# the name of whoever it's for gets where there's room
const GAP := 6
const FIELD := 96.0
const LONGEST := 130.0
# For the bar of what scrolls, at the right
const BAR := 12
# How much of a phone its keyboard leaves free
const ABOVE_KEYBOARD := 0.48

signal opened(on: bool)

var is_open := false
var _text := ""
# The suggestion that's highlighted, which stays the same one when others come and go, and whether the player went there
var _choice := {}
var _has_moved := false
var _is_choice_new := false
var _room_before := 0.0
# How many rows of the list are made so far. Those that can be seen come first and the others in the frames after that, so nobody waits
# for a long list while they type.
var _made := 0
# Whoever is in the list, in the order they were in when it came up for this text
var _order := []
var _ordered_for := ""
var _pointed_out := ""
# Everyone who was in the list for this command, by their names, as they may leave before it's sent
var _seen := {}
# What was sent before, to go through with the arrows
var _sent := SentLines.new()
# Whether the player has typed something of the text, and not only brought it back
var _has_typed := false
# The text for which the suggestions were closed
var _closed_for: Variant = null
var _field: UiField
var _panel: Control
var _lines: UiScroll
var _rows: Control
# What's on top of the world while it's closed
var _said: Control
var _wait := Timer.new()
# The newest line there is, and the one that a list begins with that they asked for last, by their keys, or -1
var _last := -1
var _list := -1
# What others last knew about the player writing, see _tell_writing
var _told := []
var _was_signed_in := false

func mounted() -> void:
	watch(&"chat", &"players", &"friends", &"party", &"party_invites", &"whisper_to", &"to_party", &"phase", &"bars")
	watch_screen()
	AboveWorld.chat = self
	_follow(UiState.the.changed, _hear)
	_was_signed_in = UiState.the.is_signed_in()
	_wait.one_shot = true
	_wait.timeout.connect(rerender)
	add_child(_wait)
	# There may be lines from before there was a chat
	_recent()

func _hear(name: StringName) -> void:
	ChatTalk.keep_up(name)
	if name in [&"players", &"friends", &"party"]: _sent.keep_up(ChatTalk.found_again)
	# Whatever was in the field before that was for somebody else, and undoing doesn't know that
	if name in [&"whisper_to", &"to_party"]: _forget_steps()
	# The player picked someone just now, whom what's there already is for as well
	if name == &"chat_opened":
		ChatTalk.has_picked()
		ChatTalk.follow(_text)
		open()
	if name == &"chat": _look_for_list()
	if name != &"account": return
	# Nor is anything they sent before for whoever has another account, or none
	if _was_signed_in != UiState.the.is_signed_in(): _sent.clear()
	# What they were about to write isn't for whoever sits here next either
	if _was_signed_in and UiState.the.is_guest():
		ChatTalk.is_cut_off = is_open or not UiState.the.whisper_to.is_empty() or UiState.the.to_party
		_write({ text = "", closes = false })
	_was_signed_in = UiState.the.is_signed_in()

func _look_for_list() -> void:
	var before := _last
	_last = UiState.the.chat[-1].key if UiState.the.chat else -1
	if _list >= 0: return
	for line: Dictionary in UiState.the.chat:
		if line.key <= before or line.tone != ChatTalk.LIST: continue
		_list = line.key
		return

# The last lines that are still to be seen while it's closed, without lists, which are read by then. Looks again once the first of
# them has to go.
func _recent() -> Array:
	var now := Time.get_ticks_msec()
	var recent := UiState.the.chat.filter(func(line: Dictionary) -> bool: return now < line.at + STAYS and line.tone != ChatTalk.LIST).slice(-(RECENT_TOUCH if Ui.device == &"touch" else RECENT))
	if recent and _wait.is_inside_tree(): _wait.start((recent[0].at + STAYS - now) / 1000.0 + 0.01)
	return recent

# --- Open and closed

func open(text := "") -> void:
	if text and text != _text:
		_text = text
		_end_walk()
		_forget()
		_seen.clear()
		if is_open:
			_field.shown = text
			_field.caret_column = text.length()
	if not is_open:
		is_open = true
		Ui.lend_cursor(self)
		ChatTalk.pick_reader(has_message())
		opened.emit(true)
		Ui.sound(&"open")
	H.fill(self, render())
	go_on()
	_field.caret_column = _text.length()

# Back into the field, where the player was in it. The focus alone isn't enough for that while an arrow is held.
func go_on() -> void:
	_field.grab_focus()
	_field.edit()

# What someone sends has a sound of its own
func close(is_sent := false) -> void:
	if not is_open: return
	is_open = false
	_list = -1
	if not _text: ChatTalk.begun_in = null
	# It's gone with the next frame, unless someone opens the chat again before that
	if is_instance_valid(_field) and _field.has_focus(): _field.release_focus()
	Ui.give_back_cursor(self)
	opened.emit(false)
	if not is_sent: Ui.sound(&"close")
	rerender()

func _exit_tree() -> void:
	Ui.give_back_cursor(self)
	Ui.game.write(false, "")
	_point_out("")

# Back to the game, which has the same keys. The menu doesn't need them, but phones do need the room.
func _done(is_sent: bool) -> void: if not UiState.the.is_in_menu() or Ui.device == &"touch": close(is_sent)

func _input(event: InputEvent) -> void:
	if is_open and event is InputEventMouseButton and event.pressed and is_instance_valid(_panel) and not _panel.get_global_rect().has_point(event.position): close()

# --- Typing

# Whether there's something for whoever is picked, sent or not. Commands say themselves whom they are for, but nothing that's typed for only
# someone may end up without them.
func has_message() -> bool: return _text.strip_edges() != "" and (ChatTalk.is_private() or not Commands.is_command(_text))

# Only what the player types counts as writing, not that they look at what they sent before, nor that something else is drawn anew
func _tell_writing() -> void:
	var seen := ChatTalk.who_sees(_text if is_open and _has_typed else "")
	var news := [seen.on, seen.to, _text]
	if news == _told: return
	_told = news
	Ui.game.write(seen.on, seen.to)

func _forget_steps() -> void: if is_open and is_instance_valid(_field): _field.forget_steps()

func _type(text: String) -> void:
	if text != _text:
		# As long as their name is there, it's about the same one
		var is_other := text.get_slice(" ", 0) != _text.get_slice(" ", 0)
		var before := _meant()
		var meant := {} if is_other or not Mentions.is_in(text, before) else before
		# A command that's undone wouldn't know anymore whom it was about
		if Commands.is_command(_text) and (before and not meant or is_other and _is_for_someone(_text)): _forget_steps()
		if is_other: _seen.clear()
		_text = text
		_forget()
		ChatTalk.meant = meant
		if not text and _sent.is_walking(): _pick_back()
	_closed_for = null
	rerender()

# What the player types themselves. Everything here happens before the next key, so there's no moment in which Enter would send a whisper
# to someone else.
func _hear_typed(text: String) -> void:
	_has_typed = true
	var is_anew := _is_anew(text)
	var typed := Commands.clean(text)
	if typed != text:
		var at := maxi(_field.caret_column + typed.length() - text.length(), 0)
		_field.shown = typed
		_field.caret_column = at
	_type(typed)
	if is_anew and _sent.is_walking(): _pick_back()
	_take_reader()

# Whether nothing of the line from before is left in it, as something else came instead of all of it at once. It isn't changed then, but
# another one.
func _is_anew(text: String) -> bool:
	if _field.was_all_picked: return true
	var after := text.substr(_field.caret_column)
	return not after and _text.left(1) != text.left(1)

# Whoever the line is for is picked as soon as that's clear
func _take_reader() -> void:
	ChatTalk.seen = _seen.values()
	var next := ChatTalk.take_reader(_text, _field.caret_column)
	if next: _write(next.merged({ closes = false }))
	else: ChatTalk.mean(_text)

func _forget() -> void:
	_choice = {}
	_is_choice_new = true
	_made = 0
	_has_moved = false
	ChatTalk.meant = {}
	ChatTalk.follow(_text)

# Whom the line is about: the one who is highlighted once their whole name is there
func _meant() -> Dictionary: return _choice.someone if _is_whole(_choice) else ChatTalk.meant

# Whether it's about someone whose whole name is typed already
func _is_whole(one: Dictionary) -> bool: return one.has("someone") and _typed().to_lower().ends_with(one.someone.name.to_lower())

# How much of a name is typed, which all of those found begin with. "Mo Mo" ends with "Mo" too, but isn't about them.
func _name_typed(found: Array[Dictionary]) -> String:
	var name: String = found[0].someone.name.to_lower() if found[0].has("someone") else ""
	for length in range(name.length(), 0, -1): if _typed().to_lower().ends_with(name.left(length)): return name.left(length)
	return ""

func _write(next: Dictionary) -> void:
	var is_sent := _text.strip_edges() != ""
	_type(next.text)
	if is_open and is_instance_valid(_field):
		_field.shown = next.text
		_field.caret_column = next.get("at", next.text.length())
	if next.closes: _done(is_sent)

func _typed() -> String: return _text.left(_field.caret_column) if is_instance_valid(_field) else _text

func _suggested() -> Array[Dictionary]:
	if not is_open or _closed_for == _text: return []
	var found := ChatTalk.suggest(_typed(), _sent.commands)
	for one in found: if one.has("someone"): _seen[one.someone.name] = one.someone
	return _in_order(found)

# Whoever is in the list stays where they are in it for as long as it's about the same text, however far they walk meanwhile
func _in_order(found: Array[Dictionary]) -> Array[Dictionary]:
	var is_someone := func(way: Dictionary) -> bool: return way.has("someone")
	if not found.any(is_someone): return found
	var people := WhoIsWho.friends_first(found.filter(is_someone).map(func(way: Dictionary) -> Dictionary: return way.someone))
	if _ordered_for != _typed(): _order = []
	_ordered_for = _typed()
	for one: Dictionary in people: if not _order.any(Circle.same_person.bind(one)): _order.append(one)
	# The party comes before everyone in it
	var sorted := found.filter(func(way: Dictionary) -> bool: return not is_someone.call(way))
	for one: Dictionary in _order: sorted.append_array(found.filter(func(way: Dictionary) -> bool: return is_someone.call(way) and Circle.same_person(way.someone, one)))
	return sorted

# Marks those in the list who have the same name as someone else in it, or as a friend who isn't there
static func _with_shared(found: Array[Dictionary]) -> Array[Dictionary]:
	var names := found.map(func(one: Dictionary) -> String: return one.someone.name if one.has("someone") else "")
	for one in found: if one.has("someone"): one.is_shared = WhoIsWho.is_shared(one.someone.name, names) or WhoIsWho.is_like_friend(one.someone)
	return found

# Has the world show which of several with the same name is highlighted, or nobody
func _point_out(id: String) -> void:
	if id == _pointed_out: return
	_pointed_out = id
	Ui.game.point_out(id)

# What comes next where there's nothing to pick from, see Commands.hint
func _hint() -> Dictionary: return ChatTalk.hint(_typed()) if is_open and _closed_for != _text else {}

# What's above a list that others lead to, or nothing, and one list back, or to the messages
func _heading() -> Dictionary: return ChatTalk.heading(_typed()) if is_open and _closed_for != _text else {}
func _go_back(heading: Dictionary) -> void: _write({ text = heading.back, closes = false })

# How much room there is for suggestions
func _room_for_found() -> float: return _most_high() - _form_high() - ROOM * 2 - BORDER * 2

# The first part of them, and more with each frame
func _made_by_now(found: Array[Dictionary], at: int) -> Array[Dictionary]:
	_made = maxi(_made + Suggestions.MOST, at + 1)
	if _made < found.size() and not get_tree().process_frame.is_connected(rerender): get_tree().process_frame.connect(rerender, CONNECT_ONE_SHOT)
	return found.slice(0, _made)

# Scrolls to the one that's highlighted once it's another one, or there's more or less room, and not whenever something is drawn anew, as the player may look
# through them with the wheel or a finger
func _show_choice(at: int, room: float) -> void:
	if not _is_choice_new and room == _room_before: return
	_is_choice_new = false
	_room_before = room
	await get_tree().process_frame
	if is_instance_valid(_rows) and at >= 0 and at < _rows.get_child_count(): UiScroll.bring_into_view(_rows.get_child(at))

# How high all of it gets
func _most_high() -> float: return Ui.room().y * ABOVE_KEYBOARD if Ui.device == &"touch" else minf(HIGHEST, Ui.size.y * 0.7)

# As high as what's in it, which may be several lines
func _form_high() -> float: return maxf(ONE_LINE, _field.size.y if is_instance_valid(_field) else 0.0) + ROOM * 2

func _is_choice(one: Dictionary) -> bool: return Circle.same_person(one.someone, _choice.someone) if one.has("someone") and _choice.has("someone") else one == _choice

# Which of them is highlighted. None if that one is gone, so that it's never suddenly somebody else, or if several have the
# whole name that is typed and nobody was picked yet.
func _highlighted(found: Array[Dictionary]) -> int:
	if not found: return -1
	if not _choice:
		var typed := _name_typed(found)
		var whole := found.filter(func(one: Dictionary) -> bool: return typed and one.has("someone") and one.someone.name.to_lower() == typed)
		if typed and ChatTalk.meant.get("name", "").to_lower() == typed: _choice = { someone = ChatTalk.meant }
		elif whole.size() > 1 and not found[0].has("is_mention"): _choice = { someone = { name = whole[0].someone.name } }
		else: _choice = found[0]
	var at := found.find_custom(_is_choice)
	# In a message it's only a name to write
	if at < 0 and found[0].has("is_mention"):
		_choice = found[0]
		return 0
	return at

func _go_to(one: Dictionary) -> void:
	_choice = one
	_is_choice_new = true
	_has_moved = true

# The keyboard of a phone sends no keys, so the suggestions haven't had a say in it there
func _on_sent() -> void:
	var found := _suggested()
	var at := _highlighted(found)
	if at < 0 or not _enter(found[at]): _submit()

func _submit() -> void:
	var line := _text
	_list = -1
	# Whoever sends something wants to see what comes of it, wherever they were reading
	if is_instance_valid(_lines): _lines.go_to_end()
	_highlighted(_suggested())
	ChatTalk.meant = _meant()
	ChatTalk.seen = _seen.values()
	var kept := ChatTalk.sent(line) if line.strip_edges() else {}
	var next := ChatTalk.send(line)
	# Whoever is asked first whether that's really meant for them hasn't sent it to them yet
	if kept and not next.has("is_shown") and not ChatTalk.is_asking() and not _has_failed_in_private(line, kept.text, next.text): _sent.add(kept)
	if next.text != line: _end_walk()
	_write(next)
	# What's wrong with a line that stays is said where the suggestions for it would be
	if line and _text == line: _closed_for = line if not next.has("is_shown") else null

# Such a line isn't kept: whoever brings it back when that one is gone, and takes the command away, would tell everyone. It's still in the
# field, to be corrected.
func _has_failed_in_private(line: String, message: String, left: String) -> bool:
	if not left in [line, message]: return false
	return _is_for_someone(line) or ChatTalk.is_private() and (Commands.is_public(line, ChatTalk.circle()) or not Commands.is_command(line))

# Whether there's a command in it that is, or could be, for someone
func _is_for_someone(line: String) -> bool:
	var who := ChatTalk.circle()
	return Commands.is_private(line, who) or Commands.is_lost(line, who)

func _complete(picked: Dictionary) -> void:
	_list = -1
	var next := ChatTalk.complete(picked, _typed(), _text.substr(_typed().length()))
	if next.has("sent"):
		_sent.add(ChatTalk.sent(next.sent))
		_end_walk()
	_write(next)
	_forget()
	if picked.has("someone") and picked.has("line") and not picked.has("is_mention"): ChatTalk.meant = picked.someone
	# Whoever it was about before is meant again, and nobody else with that name
	if picked.has("meant"): ChatTalk.meant = picked.meant
	# There's nothing to pick after /partychat, nor mostly after /reply
	if is_open: _take_reader()

# With the arrows, and whether they had somewhere to go
func _go(way: int, found: Array[Dictionary], at: int) -> bool:
	# In the menu, there's a list before anything is typed. Down is the way into that, and up leads to what was sent before.
	var has_list := found and (_text or _has_moved or way > 0)
	if not has_list and _go_through(way): return true
	# While playing there's nothing else for them to go to
	if not found: return not UiState.the.is_in_menu()
	_go_to(found[posmod((at if way > 0 else maxi(at, 0)) + way, found.size())])
	return true

# --- What was sent before

# Whether they have somewhere to go there. Before the first line there's nothing, but after the last one, the menu goes on below the chat.
func _go_through(way: int) -> bool:
	ChatTalk.seen = _seen.values()
	if not _sent.is_walking(): ChatTalk.picked = { to = UiState.the.whisper_to, is_party = UiState.the.to_party }
	var line := _sent.go(way, ChatTalk.with_readers(_text).merged({ at = _field.caret_column, closed_for = _closed_for }), ChatTalk.can_go_again)
	if line: _put(line)
	return not line.is_empty() or way < 0 and _sent.is_walking()

# Has a line in the field as it was, with whom it's for. Commands aren't for anyone who is picked, and nor is nothing.
func _put(line: Dictionary) -> void:
	var readers := line if line.has("to") and line.text else ChatTalk.picked
	ChatTalk.show_reader(readers.to, readers.is_party)
	_has_typed = false
	_text = line.text
	_field.shown = _text
	_field.caret_column = line.get("at", _text.length())
	ChatTalk.answers = line.answers
	_forget()
	ChatTalk.begun_in = line.begun_in
	ChatTalk.meant = line.meant
	_seen.clear()
	for one: Dictionary in line.seen: _seen[one.name] = one
	# The arrows go on through the lines until this one is changed
	_closed_for = line.get("closed_for", _text)

# A line for more to read than those who were picked before doesn't make the next one be for all of them too
func _pick_back() -> void:
	var before := ChatTalk.picked
	if ChatTalk.secrecy_of(before.to, before.is_party) > ChatTalk.secrecy_of(UiState.the.whisper_to, UiState.the.to_party): ChatTalk.show_reader(before.to, before.is_party)

func _end_walk() -> void:
	if _sent.is_walking(): _pick_back()
	_sent.end()

func _on_key(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed: return
	var key: Key = event.keycode
	# Whoever holds it only wants the text gone
	if key == KEY_BACKSPACE and not event.echo and not _text and (UiState.the.whisper_to or UiState.the.to_party):
		get_viewport().set_input_as_handled()
		_write_out_reader()
		return
	var found := _suggested()
	var at := _highlighted(found)
	var takes := true
	if key == KEY_ESCAPE:
		var heading := _heading()
		if heading: _go_back(heading)
		elif found: _closed_for = _text
		else: close()
	elif key == KEY_TAB:
		if found: _complete(found[maxi(at, 0)])
	elif key == KEY_UP or key == KEY_DOWN: takes = _go(-1 if key == KEY_UP else 1, found, at)
	elif at >= 0 and key in [KEY_ENTER, KEY_KP_ENTER] and not event.shift_pressed: takes = _enter(found[at])
	else: takes = false
	if not takes: return
	get_viewport().set_input_as_handled()
	rerender()

func _write_to_everyone() -> void:
	ChatTalk.write_to_everyone()
	ChatTalk.follow(_text)

# Whom it's for is in the field again, so whoever only wanted a wrong letter gone writes on to the same one. It's for everyone once they
# have taken that away as well.
func _write_out_reader() -> void:
	var to := UiState.the.whisper_to
	ChatTalk.write_to_everyone()
	_write({ text = "/w @" + to.name if to else "/pc", closes = false })
	# Others may have the same name
	if not to: return
	_seen[to.name] = to
	ChatTalk.meant = to

# Whether it finishes the text with the suggestion, instead of sending it
func _enter(one: Dictionary) -> bool:
	# A name that's already there is ready to be sent
	if one.get("whole", false): return false
	# Nothing was picked yet, so it only asks
	if not _has_moved and Commands.is_question(_text, ChatTalk.circle()): return false
	# Nor is there more to say
	if Commands.is_whole(_text, ChatTalk.circle()): return false
	_complete(one)
	return true

# --- With a controller

# Up and down go through the suggestions, and whether there are any
func goes_through(way: int) -> bool:
	var found := _suggested()
	if not found: return false
	_go(way, found, _highlighted(found))
	rerender()
	return true

# Picks the one that's highlighted, or sends a command that there's nothing more to say for. Otherwise that button is for typing.
func picks() -> bool:
	var found := _suggested()
	var at := _highlighted(found)
	if at < 0 and not Commands.is_whole(_text, ChatTalk.circle()): return false
	if at >= 0 and found[at].get("is_mention", false) and found[at].whole: return false
	if at < 0 or not _enter(found[at]): _submit()
	rerender()
	return true

# One list back, or out of the suggestions, before the chat closes
func steps_back() -> bool:
	var heading := _heading()
	if heading: _go_back(heading)
	elif _text and _suggested(): _closed_for = _text
	else: return false
	rerender()
	return true

# --- What it looks like

# Where there's something to read right now, or its panel. The lines are as wide as their words, in a column that's as wide as it gets.
func covers() -> Rect2:
	if is_open: return _panel.get_global_rect() if is_instance_valid(_panel) else Rect2()
	if not is_instance_valid(_said): return Rect2()
	var all := Rect2()
	for one: Control in _said.get_children():
		var rect := Rect2(one.global_position, Vector2(one.get_combined_minimum_size().x, one.size.y))
		all = all.merge(rect) if all else rect
	return all

# `room` is how wide it can get
func _reader(room: float) -> Dictionary:
	var state := UiState.the
	var whom: Dictionary = ChatTalk.answers if ChatTalk.answers else state.whisper_to
	var kind := &"ReaderWhisper" if whom else &"ReaderParty" if state.to_party else &"Reader"
	var ink := &"whisper-foreground" if whom else &"party-foreground" if state.to_party else &"foreground"
	var words: String = whom.name if whom else "Party" if state.to_party else "Everyone"
	var look := People.look_of(whom.id) if whom else {}
	var face: Variant = LookPicture.of(look, ChatLinesView.FACE_SMALL) if look else null
	# While someone else has the same name, there's the sign of what this one is to the player
	var is_shared: bool = whom and WhoIsWho.has_double(whom)
	var sign: StringName = WhoIsWho.sign_of(whom) if is_shared else &""
	const BETWEEN := 5
	const ICON := 14
	const CLOSE := 30
	var can_leave: bool = not ChatTalk.answers and (state.whisper_to or state.to_party)
	# With a face, it's as wide as without
	var beside := (ChatLinesView.FACE_SMALL + BETWEEN if look else 0.0) + (ICON + BETWEEN if sign else 0)
	var around := ICON + BETWEEN + (CLOSE + BETWEEN if can_leave else 0) + get_theme_stylebox(&"panel", kind).get_minimum_size().x
	var longest := minf(LONGEST, room - around) - beside
	var wide := minf(UiFonts.of(&"sans", 700).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.TEXT_SMALL).x + 1, longest)
	return H.panel(kind, H.row([
		face,
		H.icon(&"lock" if whom else &"headset" if state.to_party else &"users-round", ICON, ink),
		H.label(words, &"SmallBold", { &"theme_override_colors/font_color": Ui.color(ink), &"custom_minimum_size": Vector2(wide, 0), &"text_overrun_behavior": TextServer.OVERRUN_TRIM_ELLIPSIS, &"tooltip_text": WhoIsWho.words(whom) if is_shared else "" }),
		H.icon(sign, ICON, ink) if sign else null,
		H.button("", &"IconButton", _write_to_everyone, {
			&"icon": &"x", &"least": Vector2(CLOSE, CLOSE), &"focus_mode": FOCUS_NONE, &"accessibility_name": "Write to someone else" if state.is_in_menu() else "Talk to everyone again",
			&"theme_override_constants/icon_max_width": ICON,
		}) if can_leave else null,
	], BETWEEN), { &"size_flags_vertical": H.MIDDLE, &"custom_minimum_size": Vector2(0, ONE_LINE) })

func _form(is_alone: bool, wide: float) -> Dictionary:
	var state := UiState.the
	var needs := ChatTalk.needs_reader()
	# There's no room for more words on phones
	return H.keyed(&"form", H.panel(&"ChatFormAlone" if is_alone else &"ChatForm", H.row([
		_reader(wide - (BORDER + ROOM + GAP) * 2 - ONE_LINE - FIELD) if not needs or ChatTalk.answers else null,
		H.keyed(&"field", H.made(H.of(UiField, {
			&"shown": _text, &"max_length": Protocol.MAX_CHAT_LENGTH, &"theme_type_variation": &"ChatField", &"custom_minimum_size": Vector2(0, ONE_LINE), &"keep_editing_on_text_submit": true, &"keeps_keyboard": true, &"accessibility_name": "Chat message",
			&"placeholder_text": "Who is it for?" if needs else "Say something" if state.whisper_to or state.to_party or Ui.is_coarse or Ui.is_narrow() else "Say something, or / for more",
		}, null, { &"typed": _hear_typed, &"sent": _on_sent, &"gui_input": _on_key }), func(field: UiField) -> void: _field = field)),
		H.button("", &"Send", _submit, { &"icon": &"send-horizontal", &"least": Vector2(ONE_LINE, ONE_LINE), &"focus_mode": FOCUS_NONE, &"accessibility_name": "Send", &"size_flags_vertical": H.MIDDLE }),
	], GAP)))

func _in_panel(group: Dictionary, width: float) -> Dictionary:
	var element := ChatLinesView.in_panel(group, width)
	return H.made(element, _begin_with) if group.key == _list else element

func _begin_with(line: Control) -> void:
	var around := line.get_parent()
	while not around is UiScroll: around = around.get_parent()
	(around as UiScroll).start_at(line)

func render() -> Variant:
	_tell_writing()
	var edges: Vector4 = props.edges
	var is_touch := Ui.device == &"touch"
	# While it's open on a phone, it's on top of the party at the side
	if is_open and is_touch: edges = Ui.safe + Vector4(8, 8, 8, 8)
	var width := minf(WIDTH, Ui.size.x - edges.x - edges.z)
	var lines := UiState.the.chat
	if not is_open:
		_point_out("")
		var recent := _recent()
		if not recent: return null
		return H.room(edges, H.made(H.column(ChatGroups.group(recent).map(ChatLinesView.in_world.bind(width)), 8, {
			&"alignment": BoxContainer.ALIGNMENT_BEGIN if props.place.y == 0 else BoxContainer.ALIGNMENT_END, &"custom_minimum_size": Vector2(width, 0),
			&"size_flags_horizontal": Control.SIZE_SHRINK_BEGIN if props.place.x == 0 else Control.SIZE_SHRINK_END, &"mouse_filter": MOUSE_FILTER_IGNORE,
		}), func(column: Control) -> void: _said = column), { &"mouse_filter": MOUSE_FILTER_IGNORE })
	var found := _with_shared(_suggested())
	var inner: Variant = null
	var hint := _hint() if not found else {}
	var heading := _heading()
	if found:
		var at := _highlighted(found)
		var room := _room_for_found() - (Suggestions.HEAD if heading.get("title") else 0)
		var has_shared := found.any(func(one: Dictionary) -> bool: return one.get("is_shared", false))
		inner = [
			H.keyed(&"found", Suggestions.below(heading, _go_back.bind(heading), Suggestions.list(_made_by_now(found, at), at, room, _complete, func(rows: Control) -> void: _rows = rows))),
			H.keyed(&"again", H.every(WhoIsWho.AGAIN, rerender)) if has_shared else null,
		]
		_show_choice(at, room)
		_point_out(WhoIsWho.id_here(found[at].someone) if at >= 0 and found[at].get("is_shared", false) else "")
	elif hint: inner = H.keyed(&"hint", Suggestions.below(heading, _go_back.bind(heading), Suggestions.hint(hint)))
	elif lines: inner = H.keyed(&"lines", H.made(UiScroll.at_end(ChatGroups.group(lines).map(_in_panel.bind(width - 36)), 12, true), func(around: Control) -> void: _lines = around.get_child(0)))
	if not found: _point_out("")
	var body: Variant = H.keyed(&"body", H.room(Vector4(ROOM, ROOM, BAR, ROOM) if found or hint else Vector4(ROOM, 10, BAR, 10), inner, { &"size_flags_vertical": H.FILL })) if inner else null
	# On phones it's at the top of what the keyboard leaves free while someone types
	var form := _form(not body, width)
	return H.keyed(&"open", H.of(UiSheet, { &"edges": edges, &"most": Vector2(width, _most_high()), &"place": Vector2(0.5, 0) if is_touch else props.place },
		H.made(H.panel(&"ChatPanel", H.column([form, body] if is_touch else [body, form], 0)), func(panel: Control) -> void: _panel = panel)))
