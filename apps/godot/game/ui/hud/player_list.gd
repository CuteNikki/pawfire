class_name PlayerList
extends ActingView
# Everyone at the camp, with those who wait for an answer on top. Props: whisper(id, name)

const WIDTH := 352.0

func mounted() -> void:
	watch(&"players", &"friends", &"party_invites", &"camp", &"you")
	watch_screen()

func render() -> Variant:
	var state := UiState.the
	var place := func(id: String) -> int: return 0 if id == state.you else 1 if Ui.game.relation_to(id) == "friend" else 2
	var ids := state.players.keys()
	# Friends are easy to find, however many others there are
	ids.sort_custom(func(a: String, b: String) -> bool:
		if place.call(a) != place.call(b): return place.call(a) < place.call(b)
		return state.players[a].name.naturalnocasecmp_to(state.players[b].name) < 0)
	var asking: Array = state.friends.get("asking", [])
	return H.column([
		H.column([H.room(Vector4(14, 14, 14, 14), H.column([
			problem("That didn't work. Try again in a moment.") if has_failed else null,
			People.section("Invite you to their party", state.party_invites.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, AskingRow.invite(one, run)))),
			People.section("Want to be friends", asking.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, H.view(AskingRow, { &"one": one, &"run": run })))),
		], 16)), H.line()], 0) if state.party_invites or asking else null,
		H.room(Vector4(14, 12, 14, 0), UiSnug.of(People.name_of(state.about().get("name", ""), &"Lead"), People.official_badge() if state.camp and Camps.is_hub(state.about()) else null)),
		H.room(Vector4(8, 8, 8, 8), H.column(ids.map(func(id: String) -> Dictionary: return H.keyed(id, H.view(PlayerRow, { &"id": id, &"whisper": props.whisper }))), 0)),
		H.room(Vector4(14, 0, 14, 12), H.text("Nobody else is here right now.", &"Muted")) if ids.size() == 1 else null,
	], 0, { &"custom_minimum_size": Vector2(minf(WIDTH, Ui.size.x - 40), 0) })
