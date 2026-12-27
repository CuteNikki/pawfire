class_name GameList
extends UiView
# What Escape opens while playing. Props: open(page), close().

func mounted() -> void:
	watch(&"account", &"camps", &"look", &"my_name", &"friends", &"party", &"party_invites", &"catches", &"person", &"players", &"camp", &"reports")
	watch_screen()
	watch_settings(&"keys", &"show_keys")

func render() -> Variant:
	var state := UiState.the
	var about := state.about()
	var others := ""
	if state.camps:
		var count: int = state.camps.camps.filter(func(one: Dictionary) -> bool: return one.code != about.get("code")).size()
		others = MenuEntries.count(count, "camp") + " to visit" if count else "Make one, or use a code"
	var entry := func(page: StringName, icon: StringName, title: String, status: String, more := {}) -> Dictionary:
		return MenuEntries.entry(icon, title, status, props.open.bind(page), more.merged({ &"mark": page }))
	var respawn := func() -> void:
		Ui.game.respawn()
		props.close.call()
	return [UiScroll.around([
		H.of(TextureRect, { &"texture": UiIcon.logo(&"logo-dark" if Ui.is_dark else &"logo"), &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, &"custom_minimum_size": Vector2(0, 32 if Ui.is_small() else 56) }),
		MenuEntries.main("Keep playing", about.get("name", ""), props.close),
		MenuEntries.entries([
			entry.call(&"camp", &"tent", "Camp", "%d of %d here" % [state.players.size(), about.size] if about else ""),
			entry.call(&"map", &"map", "Map", "See who is where", { &"action": &"map" }),
			entry.call(&"camps", &"signpost", "Other camps", others) if state.account else null,
			entry.call(&"moderation", &"shield", "Moderation", MenuEntries.count(state.reports, "open report") if state.reports else "Players, bans and tools", { &"asks": state.reports > 0 }) if state.my_role() else null,
		] + MenuLists.own(props.open), (3 if Ui.size.x >= 560 else 2) if Ui.is_small() else 2 if Ui.size.y < MenuEntries.ROOMY else 1),
		MenuEntries.footer([
			MenuLists.account(props.open) if state.account else null,
			MenuEntries.footer_entry(&"flame-kindling", "Back to the fire", respawn),
			MenuEntries.footer_entry(&"log-out", "Leave the camp", Ui.game.leave),
		]),
	], 12 if Ui.is_small() else 20), MenuLists.refresh()]
