class_name CharacterPage
extends UiView
# The player's name and character. Props: is_home, is_introducing: whether they are on their way to a camp, but have to say who
# they are first, and join().

var _presets: UiButton
# Whose classics there are to see: those of the animal the player is, until they look at another
var _species := ""
var _popover: UiPopover
var _field: LineEdit

func mounted() -> void:
	watch(&"my_name", &"bad_name", &"phase", &"target", &"error", &"is_unsupported", &"kept", &"look")
	watch_screen()
	Ui.game.set_posing(true)
	tree_exiting.connect(Ui.game.set_posing.bind(false))
	UiState.the.changed.connect(_refresh_presets)
	tree_exiting.connect(func() -> void: UiState.the.changed.disconnect(_refresh_presets))

func _can_join() -> bool: return UiState.the.phase == &"menu" and not UiState.the.is_unsupported and UiState.the.called() != ""

func _join() -> void: if props.is_introducing and _can_join(): props.join.call()

# On a phone, Done is how the keyboard is closed, and there's still an animal to pick below it
func _on_sent() -> void: if Ui.device != &"touch": _join()

func _name_field() -> Dictionary:
	return H.column([
		H.label("Name", &"Bold") if not Ui.is_flat() else null,
		H.of(UiField, { &"shown": UiState.the.my_name, &"placeholder_text": "Your name", &"max_length": Protocol.MAX_NAME_LENGTH, &"accessibility_name": "Name", &"cleans": Texts.clean_text.bind(Protocol.MAX_NAME_LENGTH) }, null, {
			&"typed": Ui.game.change_name, &"sent": _on_sent,
			# The keyboard of a phone would cover the rest
			&"made": func(field: LineEdit) -> void:
				_field = field
				if props.is_introducing and Ui.device != &"touch": field.grab_focus.call_deferred(),
		}),
		H.text(NameCalls.PROBLEM, &"Problem") if UiState.the.bad_name and UiState.the.bad_name == UiState.the.called() else null,
	])

func _open_presets() -> void:
	const WIDTH := 296.0
	_species = UiState.the.look.species
	_popover = UiPopover.open(_presets, _all_presets, WIDTH)

func _refresh_presets(name: StringName) -> void: if name in [&"look", &"kept"] and is_instance_valid(_popover): _popover.refresh()

func _pick_species(species: String) -> void:
	_species = species
	_popover.refresh()

# The player's own characters, and some to start with
func _all_presets() -> Variant:
	var state := UiState.the
	var is_now := func(look: Dictionary) -> bool: return Looks.is_same_look(look, state.look)
	var is_kept := state.kept.any(is_now)
	var own: Array = range(state.kept.size()).map(func(i: int) -> Dictionary:
		var look: Dictionary = state.kept[i]
		return H.of(OwnPreset, { &"look": look, &"is_picked": is_now.call(look), &"number": i + 1 }, null, { &"pressed": func() -> void: Ui.game.change_look(look), &"dropped": func() -> void: Ui.game.drop_look(look) }))
	if state.kept.size() < Saves.KEPT_LOOKS:
		own.append(H.of(PlusButton, { &"is_off": is_kept, &"tooltip_text": "This character is saved" if is_kept else "Save this character", &"accessibility_name": "Save this character" }, null, { &"pressed": Ui.game.keep_look }))
	for i in range(own.size(), 4): own.append(H.of(Control, { &"size_flags_horizontal": H.FILL }))
	var classics: Array = Presets.ALL[_species]
	return H.room(Vector4(10, 8, 10, 10), H.column([
		H.row([H.label("Yours", &"Bold", { &"size_flags_horizontal": H.FILL }), H.label("%d/%d" % [state.kept.size(), Saves.KEPT_LOOKS], &"MutedNumber")]),
		H.grid(4, own, 10),
		H.space({ &"custom_minimum_size": Vector2(0, 2) }),
		Picks.animals("Classics", _species, _pick_species),
		H.keyed(_species, Picks.faces(4, classics.map(func(one: Dictionary) -> Dictionary: return one.look), classics.map(func(one: Dictionary) -> String: return one.name), func(i: int) -> bool: return is_now.call(classics[i].look), func(i: int) -> void: Ui.game.change_look(classics[i].look), 10)),
	], 10), { &"size_flags_horizontal": H.FILL })

func render() -> Variant:
	var state := UiState.the
	var target: String = "the camp" if state.target and not state.target.name else state.target.get("name", state.hub_name())
	# On a phone on its side they are next to each other, or there's hardly any room left to pick something
	var is_flat := Ui.is_flat()
	var wide := 0 if is_flat and props.is_introducing else H.FILL
	var tool := func(words: String, icon: StringName, on_press: Callable) -> Dictionary:
		return H.button("" if wide == 0 else words, &"Outline", on_press, { &"icon": icon, &"size_flags_horizontal": wide, &"accessibility_name": words, &"tooltip_text": words if wide == 0 else "" })
	var tools := [
		H.made(tool.call("Presets", &"cat", _open_presets), func(button: UiButton) -> void: _presets = button),
		tool.call("Surprise me", &"dices", func() -> void: Ui.game.change_look(Looks.random_look())),
	]
	var join: Variant = null
	# Without a name there's no going anywhere: the button says so, and goes to where to type one
	if props.is_introducing: join = H.button("Enter a name to join", &"Soft", func() -> void: if is_instance_valid(_field): _field.edit(), { &"icon": &"pencil", &"opens_field": true, &"least": Vector2(0, 40), &"size_flags_horizontal": H.FILL }) if not state.called() and state.phase == &"menu" \
		else H.button("Joining..." if state.phase == &"joining" else "Join " + target, &"Primary", _join, { &"icon": &"log-in", &"least": Vector2(0, 40), &"size_flags_horizontal": H.FILL, &"is_off": not _can_join() })
	var problem := H.text(state.error, &"Problem", { &"visible": props.is_introducing and state.error != "" })
	var gap := 12 if Ui.is_small() else 16
	return H.column([
		_name_field() if props.is_home else null,
		H.view(LookEditor, {}, { &"size_flags_vertical": H.FILL }),
		H.lines(tools + [problem] + ([join] if join else []), ([[0, 1, 3], [2]] if is_flat else [[0, 1], [2], [3]]) if join else [[0, 1]], Vector2(8, gap)),
	], gap)
