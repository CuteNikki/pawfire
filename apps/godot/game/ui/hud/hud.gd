class_name Hud
extends UiView
# What's on top of the world while playing, and what the keys and the buttons of a controller do then. All of these come through
# `act`, whatever they were pressed on. Props: ui: GameUi

# What the number keys do without the wheel, from 1 on
const QUICK := ["wave", "cheer", "laugh", "dance", "sit", "lie"]
const TALKS := {
	&"near": { label = "Talk", action = &"talk", on = &"mic", off = &"mic-off" }, &"party": { label = "Talk to your party", action = &"party", on = &"headset", off = &"headset" },
}
const ROW := 36.0
const LOST := "Connection lost, reconnecting..."
const TICK := 0.5
# How far above the edge of the screen hints are
const HINTS := 80.0

# How high what's in the middle at the top is, and the hint at the bottom, each with the gap next to it. The rest is in `TopLeft`.
var _high: Dictionary[StringName, float] = { &"middle": 0.0, &"hint": 0.0 }
var _wheel: Wheel
var _wheel_name := &""
var _wheel_about := {}
var _table: TablePanel
var _players_button: HudButton
var _players: UiPopover
# Since when, in ms, or 0
var _players_held_at := 0
# Which camp they are at, which is null for everyone's camp and in the menu
var _camp_code: Variant = null
# Who the player is there
var _you := ""
var _offer := OfferButton.new()
var _neighbor := NeighborButton.new()
var _party_offer: PartyOffer
var _page := BrowserPage.new()

func mounted() -> void:
	# Nobody has a name before they have played
	Learned.begin(UiState.the.called() == "")
	watch(&"phase", &"players", &"camp", &"friends", &"party", &"party_invites", &"channels", &"light", &"board", &"snowball", &"ghost", &"is_photo", &"is_moving")
	watch_screen()
	watch_settings(&"keys", &"show_keys", &"performance", &"voice", &"walk_side", &"touch_size", &"touch_visibility")
	_follow(UiState.the.changed, _hear)
	_page.listen("visibilitychange", func(_event: Variant) -> void: Frames.forget())
	props.ui.chat.opened.connect(_make_room)
	props.ui.menu.page_changed.connect(func(page: StringName) -> void: _make_room(page != &""))
	for one: Array in [[_offer, AboveWorld.offer_slot], [_neighbor, AboveWorld.neighbor_slot]]:
		one[0].props = { &"open": open_wheel }
		one[1].add_child(one[0])

func _exit_tree() -> void:
	for one: Above in [_offer, _neighbor]: if is_instance_valid(one): one.queue_free()

func _process(_seconds: float) -> void: Frames.note()

func _hear(name: StringName) -> void:
	# Whoever it was about walked off, or the game has begun
	if _wheel and not _is_available(_wheel_name): _wheel.close()
	elif _wheel and _wheel_name == &"interact" and name in [&"neighbor", &"friends", &"party", &"muted", &"players", &"channels"]: _wheel.change(_entries())
	if name == &"phase" and not is_playing(): close_all()
	# Without a connection, loading the page again may be just what they want
	if name == &"phase": BrowserPage.ask_to_leave(UiState.the.phase == &"playing")
	if name == &"camp": _follow_camp()
	if name == &"offer": KeyTurns.offer.follow(OfferButton.asks())
	if name in [&"neighbor", &"friends", &"party", &"party_invites"]: _follow_accept()

# Another camp starts with nothing open, but for the chat, where they may be writing. One that only got a new code is no other one: everyone
# there is still who they were.
func _follow_camp() -> void:
	var code: Variant = UiState.the.about().get("code")
	var is_same_one: bool = _camp_code == code or _you == UiState.the.you
	_camp_code = code
	_you = UiState.the.you
	if is_same_one or not is_playing(): return
	close_all()
	props.ui.menu.close()

# Whose the key is that takes food, hugs and joins parties
func _follow_accept() -> void:
	var asks := NeighborButton.asks()
	KeyTurns.accept.follow(asks if asks or not is_instance_valid(_party_offer) else _party_offer.asks())

func _is_writing() -> bool: return props.ui.chat.is_open

# Whether the key is for a party they were invited to only just now, which comes up whatever they are doing
func is_just_invited() -> bool: return not NeighborButton.asks() and KeyTurns.accept.is_new()

static func is_playing() -> bool: return not UiState.the.is_in_menu()
func has_wheel() -> bool: return _wheel != null
func wheel() -> Wheel: return _wheel

# The list of players would lie on top of whatever opens next
func _make_room(is_open: bool) -> void:
	if is_open and _players: _players.close()
	rerender()

func close_all() -> void:
	if _wheel: _wheel.close()
	if UiPopover.opened: UiPopover.opened.close()
	UiState.the.change({ &"is_photo": false, &"asking": {} })

# --- The wheels

func _is_available(name: StringName) -> bool:
	if not is_playing(): return false
	match name:
		&"cook": return OfferButton.wheel() == &"cook"
		&"games": return OfferButton.wheel() == &"games" or TablePanel.is_between()
		&"interact": return UiState.the.neighbor.get("id") == _wheel_about.id if _wheel else not UiState.the.neighbor.is_empty()
	return true

func _entries() -> Array:
	match _wheel_name:
		&"cook": return Wheels.foods()
		&"games": return Wheels.games()
		&"interact": return Wheels.interactions(_wheel_about.id, _wheel_about.gives, _wheel_about.dances)
	return Wheels.emotes()

# `key` is the one that is held for it, if it's not a button
func open_wheel(name: StringName, action := &"") -> void:
	if _wheel: _wheel.close()
	if not _is_available(name): return
	if _players: _players.close()
	if name == &"emotes": Learned.master(&"emotes")
	var neighbor := UiState.the.neighbor
	_wheel_name = name
	_wheel_about = { id = neighbor.id, name = neighbor.name, gives = neighbor.get("hungry", false), dances = neighbor.get("dances", false) } if name == &"interact" else {}
	var wheel := Wheel.new()
	wheel.entries = _entries()
	wheel.is_held = action != &""
	if action: wheel.key = Keys.of(action)
	if name == &"interact": wheel.middle = { name = neighbor.name }
	elif name == &"emotes": wheel.middle = Wheels.stop()
	wheel.picked.connect(_pick)
	wheel.closed.connect(func() -> void:
		_wheel = null
		if name == &"interact": Ui.game.keep_neighbor(false)
		rerender())
	_wheel = wheel
	# Whoever it's about stays the same until it's closed
	if name == &"interact": Ui.game.keep_neighbor(true)
	props.ui.add_child(wheel)
	rerender()

func _pick(id: String) -> void:
	match _wheel_name:
		&"cook": Ui.game.cook(id)
		&"games": Ui.game.play_game(id)
		&"interact": Wheels.pick_interaction(id, _wheel_about.id, _wheel_about.name)
		_: Wheels.pick_emote(id)

# --- Keys and buttons

# Does what there's a key for, once it's pressed and once it's let go of. Returns whether that was something.
func act(action: StringName, is_down: bool) -> bool:
	if action == &"talk" or action == &"party": return _talk_key(&"near" if action == &"talk" else &"party", is_down)
	if action == &"players":
		_hold_players(is_down)
		return true
	if not is_down: return false
	var state := UiState.the
	match action:
		&"emotes": open_wheel(&"emotes", action)
		&"interact":
			if not TablePanel.is_on(): open_wheel(&"games" if TablePanel.is_between() else &"interact", action)
			elif _table: _table.give_up()
		&"offer":
			if state.board: Ui.game.next_at_table()
			else: OfferButton.take(func() -> void: open_wheel(OfferButton.wheel(), action))
		&"accept": return NeighborButton.accept() or (is_instance_valid(_party_offer) and _party_offer.accept())
		&"light": Ui.game.set_light(not state.light)
		&"chat": props.ui.chat.open()
		&"map": props.ui.menu.open_map()
		&"photo": state.change({ &"is_photo": not state.is_photo })
		&"fly" when state.my_role(): Ui.game.set_flying(not state.ghost.flying)
		&"hide" when state.my_role(): Ui.game.set_hidden(not state.ghost.hidden)
		_: return false
	return true

const ACTIONS: Array[StringName] = [&"emotes", &"interact", &"offer", &"accept", &"light", &"chat", &"talk", &"party", &"players", &"map", &"photo", &"fly", &"hide"]

func _action_of(code: int) -> StringName:
	for action in ACTIONS: if Keys.of(action) == code: return action
	return &""

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_playing() or not event is InputEventKey: return
	var code := Keys.code_of(event)
	var action := _action_of(code)
	if not event.pressed:
		if action: act(action, false)
		return
	if props.ui.is_covered() or event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
	# A key that is held only does it once, but isn't for anything else either
	var is_mine := action != &""
	if not event.echo:
		if action: act(action, true)
		elif event.unicode == "/".unicode_at(0): props.ui.chat.open("/")
		elif code >= KEY_1 and code < KEY_1 + QUICK.size(): Ui.game.emote(QUICK[code - KEY_1])
		else: return
		is_mine = true
	if is_mine: get_viewport().set_input_as_handled()

# Nothing is held anymore in another window
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN: Frames.forget()
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_WM_WINDOW_FOCUS_OUT: return
	for action: StringName in [&"talk", &"party", &"players"]: act(action, false)
	if _wheel: _wheel.close()

# --- Talking

func _say_why(channel: StringName) -> void:
	var why := "Guests can only listen. Sign in from the menu to talk"
	if UiState.the.channels[channel].get("unseen"): why = "You can't talk while you listen without being seen"
	elif channel == &"near" and UiState.the.ghost.hidden: why = "You can't talk while nobody sees you"
	Ui.game.add_line("", why, "error")

func _has_talk(channel: StringName) -> bool: return Settings.of(&"voice") and not UiState.the.channels[channel].is_empty()

func _talk_key(channel: StringName, is_down: bool) -> bool:
	if not is_down:
		# Lets go of it in any case, or they would be heard without knowing
		if _has_talk(channel): Ui.game.press_talk(channel, false)
	elif _has_talk(channel):
		if UiState.the.channels[channel].listens_only: _say_why(channel)
		elif not Ui.game.is_barred("voice"): Ui.game.press_talk(channel, true)
	elif channel == &"near" and Settings.of(&"voice") and UiState.the.about().get("voice") == false:
		Ui.game.add_line("", "The owner has turned the voice chat off at this camp", "error")
	return true

func _talk(channel: StringName) -> void:
	if UiState.the.channels[channel].listens_only: _say_why(channel)
	elif not Ui.game.is_barred("voice"): Ui.game.set_talking(not UiState.the.channels[channel].is_on, channel)

func _talk_button(channel: StringName) -> Variant:
	if not _has_talk(channel): return null
	var now: Dictionary = UiState.the.channels[channel]
	var how: Dictionary = TALKS[channel]
	# Hard to miss, as others hear them now
	return H.keyed(channel, HudButton.of(how.on if now.is_on else how.off, how.label, how.action, _talk.bind(channel), {
		&"theme_type_variation": &"RoundOn" if now.is_on else &"Round", &"is_off": not now.is_connected and not now.listens_only,
	}))

# --- Who is here

func show_players() -> void:
	if _players or not is_instance_valid(_players_button): return
	_players = UiPopover.open(_players_button, func() -> Variant: return H.view(PlayerList, { &"whisper": _whisper }), 0, &"List")
	Ui.sound(&"open")
	_players.closed.connect(func() -> void:
		_players = null
		Ui.sound(&"close"))

func _whisper(id: String, name: String) -> void:
	if _players: _players.close()
	Wheels.write_to(id, name)

# There for as long as it's held, or after a tap until the next one
func _hold_players(is_down: bool) -> void:
	if is_down and _players: _players.close()
	elif is_down:
		_players_held_at = Time.get_ticks_msec()
		show_players()
	elif _players_held_at:
		if _players and Time.get_ticks_msec() - _players_held_at >= Wheel.TAP: _players.close()
		_players_held_at = 0

# Keys go to what has the focus in it first, where Tab is for going on to the next
func _input(event: InputEvent) -> void:
	if not _players or not event is InputEventKey or not event.pressed or event.echo or Keys.code_of(event) != Keys.of(&"players"): return
	_players.close()
	get_viewport().set_input_as_handled()

static func asking() -> int: return UiState.the.friends.get("asking", []).size() + UiState.the.party_invites.size()

# --- What it looks like

static func placed(around: Vector4, inner: Variant, across: int, down: int, more := {}) -> Dictionary:
	var element := H.column(inner, 8, { &"size_flags_horizontal": across, &"size_flags_vertical": down, &"mouse_filter": MOUSE_FILTER_IGNORE }.merged(more))
	return H.room(around, element, { &"mouse_filter": MOUSE_FILTER_IGNORE })

static func edges(top: float, bottom: float) -> Vector4:
	var side := 12.0 if Ui.is_small() else 16.0
	return Ui.safe + Vector4(side, top, side, bottom)

func _row(is_touch: bool) -> Array:
	var state := UiState.the
	var about := state.about()
	var count := str(state.players.size())
	# With every button there can be, the narrowest phones have no room for it
	if not Ui.is_tiny() or not is_touch: count += " / %d" % about.get("size", Camps.USUAL_PLAYERS)
	var is_counting: bool = is_touch and Settings.of(&"performance") == &"fps"
	return [
		H.keyed(&"players", H.made(HudButton.of(&"users", "Players", &"players", show_players, {
			&"text": count, &"theme_type_variation": &"RoundWords", &"least": Vector2(0, ROW), &"count": 0 if is_touch else asking(),
		}), func(button: HudButton) -> void: _players_button = button)),
		_talk_button(&"party") if not is_touch else null,
		_talk_button(&"near"),
		H.keyed(&"light", HudButton.of(&"flame", "Light", &"light", func() -> void: Ui.game.set_light(not UiState.the.light), { &"theme_type_variation": &"RoundLit" if state.light else &"Round" })),
		# Everyone else has keys for these, and a mouse that looks around instead of clicking
		[
			H.keyed(&"emotes", HudButton.of(&"smile", "Emotes", &"", open_wheel.bind(&"emotes"))),
			H.keyed(&"chat", HudButton.of(&"message-circle", "Chat", &"", props.ui.chat.open, { &"opens_field": true })),
			H.keyed(&"menu", HudButton.of(&"menu", "Menu", &"", props.ui.show_page.bind(&"list"), { &"count": asking(), &"corner": "%d FPS" % Engine.get_frames_per_second() if is_counting else "" })),
			H.every(TICK, rerender) if is_counting else null,
		] if is_touch else null,
	]

static func ghost() -> Variant:
	var state := UiState.the
	if not state.ghost.hidden and not state.ghost.flying: return null
	# Whether they look into what someone says. Without that, nobody is heard while nobody sees them.
	var listens: bool = state.channels.near.get("unseen", false)
	return H.panel(&"Sign", H.row([
		H.row([H.icon(&"ear" if listens else &"eye-off"), H.label("Listening unseen" if listens else "Nobody sees you", &"Bold")], 6) if state.ghost.hidden else null,
		H.row([H.icon(&"feather"), H.label("Flying", &"Bold")], 6) if state.ghost.flying else null,
	], 12), H.THROUGH.merged({ &"size_flags_horizontal": H.MIDDLE }))

func _thumbs() -> Array:
	var is_right: bool = Settings.of(&"walk_side") == &"left"
	var large: float = Settings.TOUCH_SIZES[Settings.of(&"touch_size")]
	var seen: float = Settings.of(&"touch_visibility") / 100.0
	var button := func(icon: StringName, label: String, side: float, does: Callable, is_there: bool) -> Dictionary:
		return HudButton.of(icon, label, &"", does, {
			&"theme_type_variation": &"Thumb", &"icon_alignment": HORIZONTAL_ALIGNMENT_CENTER, &"is_quick": true, &"least": Vector2(side, side) * large, &"modulate": Color(1, 1, 1, seen if is_there else 0.0), &"disabled": not is_there, &"size_flags_horizontal": H.MIDDLE,
		})
	var down: Dictionary = button.call(&"chevrons-down", "Crouch", 56, Ui.game.sink.bind(true), true)
	down.on[&"lifted"] = Ui.game.sink.bind(false)
	const EDGE := 12.0
	return [placed(Ui.safe + Vector4(EDGE, 0, EDGE, EDGE * 2 * large), [
		button.call(&"snowflake", "Snowball", 56, Ui.game.snowball, UiState.the.snowball != &""),
		button.call(&"chevrons-up", "Jump", 72, Ui.game.jump, true),
		down,
	], Control.SIZE_SHRINK_END if is_right else Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_END)]

func render() -> Variant:
	if not is_playing(): return null
	var state := UiState.the
	var is_touch := Ui.device == &"touch"
	var has_menu: bool = props.ui.menu.page != &""
	var is_quiet := has_menu or _wheel != null
	# What there is to press in the world would only shine through a wheel
	for slot: Control in [AboveWorld.neighbor_slot, AboveWorld.offer_slot]: slot.modulate.a = 0.0 if _wheel else 1.0
	# Nor is anything there about the character, who poses for the page about it
	for one: Above in [_offer, _neighbor]: one.visible = props.ui.menu.page != &"character"
	# On phones, whichever way they are held, pages and wheels take the room of these, which would peek out behind them or lie in front of
	# who is dressed there. A phone that's upright has room for them above a wheel.
	var is_behind := has_menu and Ui.is_small() or _wheel and Ui.is_flat()
	var is_typing: bool = is_touch and props.ui.chat.is_open
	const EDGE := 12.0
	var top := edges(EDGE if Ui.is_small() else 16.0, EDGE)
	var below := top + Vector4(0, ROW + 8, 0, 0)
	var is_lost := state.is_lost()
	return [
		placed(top, [
			H.row(_row(is_touch), 8 if Ui.size.x > 380 else 5, { &"mouse_filter": MOUSE_FILTER_IGNORE, &"size_flags_horizontal": Control.SIZE_SHRINK_END }),
			# Small phones have no room for it in the row
			H.row(_talk_button(&"party"), 0, { &"size_flags_horizontal": Control.SIZE_SHRINK_END }) if is_touch and _has_talk(&"party") else null,
			H.view(PartyList, {}, { &"size_flags_horizontal": Control.SIZE_SHRINK_END }),
		], Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN, { &"visible": not (is_typing or is_behind) }),
		H.made(placed(below, [
			ghost() if not is_touch else null,
			# The menu says it itself
			H.panel(&"Sign", H.label(LOST, &"Bold"), H.THROUGH.merged({ &"size_flags_horizontal": H.MIDDLE })) if is_lost and not has_menu else null,
			H.made(H.view(PartyOffer, { &"is_quiet": is_quiet, &"followed": _follow_accept }), func(offer: PartyOffer) -> void: _party_offer = offer),
		], H.MIDDLE, Control.SIZE_SHRINK_BEGIN), _measure.bind(&"middle")),
		_thumbs() if is_touch and not has_menu and not state.board else null,
		H.made(placed(edges(0, TouchStick.room() if is_touch else HINTS), [H.view(HintRow, { &"is_quiet": is_quiet or not state.board.is_empty() or props.ui.instead != null, &"is_writing": _is_writing })], H.MIDDLE if not is_touch else Control.SIZE_SHRINK_BEGIN if Settings.of(&"walk_side") == &"left" else Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_END), _measure.bind(&"hint")),
		placed(edges(0, 16), [H.made(H.view(TablePanel, { &"open": open_wheel }, { &"visible": not is_quiet }), func(table: TablePanel) -> void: _table = table)], H.MIDDLE, Control.SIZE_SHRINK_END) if state.board else null,
	]

# The chat goes below what's there on phones, and above a hint in a narrow window
func _measure(room: Control, what: StringName) -> void:
	var inner := room.get_child(0) as Control
	var tell := func() -> void:
		var high := inner.get_combined_minimum_size().y
		_high[what] = high + 8 if high else 0.0
		props.ui.place_chat()
	inner.minimum_size_changed.connect(tell)
	tell.call()

func above_chat() -> float: return _high.middle
func below_chat() -> float: return HINTS + _high.hint if _high.hint else 0.0
