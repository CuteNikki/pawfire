class_name HomeList
extends MenuList
# What the game opens with: where to go from here. Props: open(page), join(target).

func mounted() -> void:
	watch(&"phase", &"account", &"target", &"camps", &"error", &"is_unsupported", &"my_name", &"look", &"friends", &"party", &"party_invites", &"catches", &"person", &"account_role", &"has_pad")
	watch_screen()

func render() -> Variant:
	var state := UiState.the
	var target := state.target
	# Without a name for as long as that isn't known
	var camp: String = (target.name if target.get("name") else "The camp") if target else state.hub_name()
	var answer := state.camps
	var there := 0
	if answer:
		var mine: Variant = answer.get("mine")
		for one: Dictionary in answer.camps + ([mine] if mine else []): if one.code == target.get("code"): there = one.players
	var problem := "This browser has no WebGL, which the game needs. Is hardware acceleration on?" if state.is_unsupported else state.error
	var is_joining := state.phase == &"joining"
	var status := ""
	if answer: status = answer.mine.name if answer.get("mine") else "Make one of your own"
	elif state.is_guest(): status = "Make one of your own"
	return [H.column([
		MenuEntries.main("Joining..." if is_joining else "Play now", "%s, %d there now" % [camp, there] if there else camp, func() -> void: props.join.call(target), { &"mark": Menu.PLAY, &"is_off": is_joining or state.is_unsupported }),
		H.text(problem, &"Problem") if problem else null,
		MenuEntries.entries([
			MenuEntries.entry(&"signpost", "Camps", MenuEntries.count(answer.camps.size(), "camp") + " to visit" if answer else "", props.open.bind(&"camps"), { &"mark": &"camps" }) if state.account else null,
			MenuEntries.entry(&"tent", "Your camp", status, props.open.bind(&"own-camp"), { &"mark": &"own-camp" }) if state.account else null,
			MenuLists.moderation(props.open),
		] + MenuLists.own(props.open), MenuEntries.columns(true), is_tight),
		MenuEntries.footer([MenuLists.account_and_quit(props.open)], true) if state.account or WindowMode.can_change() else null,
	], 12 if Ui.is_small() else 8 if is_tight else 16), MenuLists.refresh()]
