class_name CampList
extends UiView
# The camps to go to: everyone's is always on top, then one's own where there's a place to make one. Props: join(target), make(),
# which is empty where there's another entry for that.

const TAG_NAMES := { chill = "Chill", newcomers = "Newcomers", talkative = "Talkative", quiet = "Quiet", fishing = "Fishing", roleplay = "Roleplay" }
const ISLAND_NAMES := { small = "Small", medium = "Medium", large = "Large", huge = "Huge" }
const NO_SUCH_CAMP := "There's no camp with that code. Codes have six letters and numbers."

var _typed := ""
var _is_wrong := false
# The button for the map of each camp, by its code: it stays the same one when the list is drawn again
var _maps := {}

func mounted() -> void:
	watch(&"camps", &"is_camps_unreachable", &"account", &"error", &"camp", &"phase", &"is_moving")
	watch_screen()
	# What couldn't be read while the connection was lost can be again
	_follow(UiState.the.changed, func(name: StringName) -> void:
		if name != &"phase" or not UiState.the.is_camps_unreachable or UiState.the.is_lost(): return
		UiState.the.change({ &"is_camps_unreachable": false })
		Ui.game.read_camps())

static func target_of(camp: Dictionary) -> Dictionary: return { code = camp.code, name = camp.name } if camp.code != null else {}

func _peek(camp: Dictionary) -> void:
	const WIDTH := 304.0
	var button: UiButton = _maps[camp.code]
	var side := floorf(minf(minf(WIDTH, Ui.size.x - 40), UiPopover.most_room(button) - UiTheme.POPOVER_ROOM * 2))
	var popover := UiPopover.open(button, func() -> Variant: return IslandPicture.of(camp.island, camp.seed, { &"custom_minimum_size": Vector2(side, side), &"radius": UiTheme.IN_POPOVER }))
	popover.never_scrolls()

func _row(camp: Dictionary, is_mine: bool) -> Dictionary:
	var state := UiState.the
	var is_here: bool = not state.is_in_menu() and state.about().get("code", 0) == camp.code
	# There's always room for its owner
	var is_full: bool = not is_mine and camp.players >= camp.size
	var facts: Array[String] = []
	if is_here: facts.append("You're here")
	if not camp.isPublic: facts.append("With an invite")
	if camp.accountsOnly: facts.append("Account needed")
	if Camps.is_hub(camp): facts.append("For everyone")
	for tag: String in camp.tags: facts.append(TAG_NAMES[tag])
	for i in range(1, facts.size()): facts[i] = facts[i].left(1).to_lower() + facts[i].substr(1)
	var fact := func(icon: StringName, text: String) -> Dictionary: return H.row([H.icon(icon, 14, &"muted-foreground"), H.label(text, &"Muted")], 4)
	var button := H.button("", &"CampHere" if is_here else &"CampButton", func() -> void: props.join.call(target_of(camp)), {
		&"size_flags_horizontal": H.FILL, &"disabled": is_here, &"accessibility_name": camp.name, &"is_rash": not state.is_in_menu(),
	}.merged({} if is_here else { &"is_off": state.is_busy() or is_full or (camp.accountsOnly and state.is_guest()) }), H.column([
		H.column([
			H.row([
				UiSnug.of(People.name_of(camp.name), People.official_badge() if Camps.is_hub(camp) and not Ui.is_tiny() else null),
				H.icon(&"users"),
				H.label("Full" if is_full and not is_here else "%d / %d" % [camp.players, camp.size], &"Bold"),
			]),
			H.text(", ".join(facts), &"Muted") if facts else null,
		], 0),
		H.of(HFlowContainer, { &"theme_override_constants/h_separation": 12, &"theme_override_constants/v_separation": 0 }, [
			fact.call(&"mic" if camp.voice else &"mic-off", "Voice chat" if camp.voice else "No voice chat"),
			fact.call(&"tree-palm", ISLAND_NAMES[camp.island] + " island"),
		]),
	], 4, { &"alignment": BoxContainer.ALIGNMENT_CENTER }))
	var peek := H.made(H.button("", &"Outline", func() -> void: _peek(camp), { &"icon": &"map", &"least": Vector2(36, 36), &"theme_type_variation": &"CampMap", &"tooltip_text": "Look at the map", &"accessibility_name": "Map of " + camp.name }), func(node: Node) -> void: _maps[camp.code] = node)
	return H.keyed(camp.code, H.row([button, peek]))

func _join_code() -> void:
	var code := Camps.parse_code(_typed)
	_is_wrong = not code
	rerender()
	if code: props.join.call({ code = code, name = "" })

func _type(text: String) -> void:
	_typed = text
	_is_wrong = false
	rerender()

func render() -> Variant:
	var state := UiState.the
	var answer := state.camps
	var mine: Variant = answer.get("mine")
	var problem := state.unless_lost(state.error if state.error else "Can't reach the camps. Check your connection." if state.is_camps_unreachable else "")
	var own: Variant = null
	if state.account and props.make.is_valid():
		var inner := _row(mine, true) if mine else H.button("Sign in to make your own", &"Outline", props.make, { &"mark": &"new-camp", &"icon": &"tent", &"least": Vector2(0, 56) }) if state.is_guest() \
			else H.button("Make your own camp", &"Outline", props.make, { &"mark": &"new-camp", &"icon": &"tent", &"least": Vector2(0, 56), &"is_off": answer.is_empty() })
		own = H.column([H.label("Your camp", &"BoldLarge"), inner])
	var official: Array = answer.get("camps", []).filter(Camps.is_hub)
	var open: Array = answer.get("camps", []).filter(func(one: Dictionary) -> bool: return not Camps.is_hub(one) and (not mine or one.code != mine.code))
	var row := func(camp: Dictionary) -> Dictionary: return _row(camp, false)
	var coming := H.panel(&"MutedBox", null, { &"custom_minimum_size": Vector2(0, 86) })
	return [UiScroll.around([
		H.text(problem, &"Problem") if problem else null,
		H.column([
			# The mark is up here where the name needs all the room there is
			H.row([H.label("Official camp", &"BoldLarge"), People.official_badge() if Ui.is_tiny() else null]),
			official.map(row) if answer else coming,
		]),
		own,
		H.column([
			H.label("Open camps", &"BoldLarge"),
			coming if not answer else open.map(row) if open else People.nobody("No other camps are open right now."),
		]),
		H.column([
			H.label("Join with a code", &"BoldLarge"),
			H.row([
				H.of(UiField, { &"shown": _typed, &"placeholder_text": "Code", &"max_length": Camps.CODE_LENGTH * 2, &"accessibility_name": "Join with a code" }, null, { &"typed": _type, &"sent": _join_code }),
				H.button("Join", &"Outline", _join_code, { &"icon": &"log-in", &"is_off": state.is_busy() or not _typed.strip_edges() }),
			]),
			H.text(NO_SUCH_CAMP, &"Problem") if _is_wrong else null,
		]),
	], 20), H.every(MenuLists.REFRESH, Ui.game.read_camps)]
