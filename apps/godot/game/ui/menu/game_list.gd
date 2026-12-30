class_name GameList
extends UiView
# What Escape opens while playing. Props: open(page), close().

# How many entries there usually are
const USUAL := 8

func mounted() -> void:
	watch(&"account", &"camps", &"look", &"my_name", &"friends", &"party", &"party_invites", &"catches", &"person", &"players", &"camp", &"reports", &"account_role", &"has_pad")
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
	var is_small := Ui.is_small()
	var entries: Array = [
		entry.call(&"camp", &"tent", "Camp", "%d of %d here" % [state.players.size(), about.size] if about else ""),
		entry.call(&"map", &"map", "Map", "See who is where", { &"action": &"map" }),
		entry.call(&"camps", &"signpost", "Other camps", others) if state.account else null,
		MenuLists.moderation(props.open),
	] + MenuLists.own(props.open)
	# As in HomeList: with more than usual they are closer together, and what's below them can always be seen
	var is_tight := Ui.is_short() and not is_small and entries.size() - entries.count(null) > USUAL
	var gap := 12 if is_small or is_tight else 20
	var footer := MenuEntries.footer([
		MenuLists.account(props.open) if state.account else null,
		MenuEntries.footer_entry(&"flame-kindling", "Back to the fire", respawn),
		MenuEntries.footer_entry(&"log-out", "Leave the camp", Ui.game.leave),
		MenuLists.quit(),
	])
	return [H.column([UiScroll.around([
		H.of(TextureRect, { &"texture": UiIcon.logo(), &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, &"custom_minimum_size": Vector2(0, 36 if is_small else 70) }),
		MenuEntries.main("Keep playing", about.get("name", ""), props.close),
		MenuEntries.entries(entries, MenuEntries.columns(false), is_tight),
		footer if is_small else null,
	], gap), null if is_small else footer], gap), MenuLists.refresh()]
