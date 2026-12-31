class_name PartyPage
extends ActingView
# Those who stay together wherever they go, or the parties there are to join. Props: join(target), write(), introduce()

const STAY := "Stay together at any camp, and talk to each other wherever you are."

var _is_ending := false
# Those that anyone can join, once they're known
var _public: Variant = null

func mounted() -> void:
	watch(&"party", &"party_invites", &"error", &"my_name", &"phase", &"chat")
	watch_screen()

func _read() -> void:
	var there: Variant = await Ui.game.read_public_parties()
	if there == null or not is_inside_tree(): return
	_public = there
	rerender()

func _set_ending(on: bool) -> void:
	_is_ending = on
	rerender()

func _end() -> void:
	_set_ending(false)
	run(Ui.game.end_party)

func _write() -> void:
	props.write.call()
	UiState.the.write_to()

func _own() -> Array:
	var state := UiState.the
	var party := state.party
	var leads: bool = party.leader == party.you
	var others := state.party_others()
	var leader: String = ""
	for one: Dictionary in party.members: if one.id == party.leader: leader = one.name
	var is_menu := state.is_in_menu()
	var is_any := func(check: Callable) -> bool: return others.any(check)
	return [
		Rows.group("%d of %d" % [party.members.size(), Parties.PARTY_SIZE], party.members.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, H.view(MemberRow, { &"member": one, &"run": run, &"join": props.join })))),
		H.text("Waiting for " + ", ".join(party.waiting.map(func(one: Dictionary) -> String: return one.name)), &"Muted") if party.waiting else null,
		H.text("Invite friends who are online under Friends, or let anyone join." if is_menu else "Invite anyone at this camp in the list of players, or friends elsewhere under Friends.", &"Muted") if not others and not party.waiting else null,
		Rows.group("", [
			Rows.switch_row("Anyone can join", party.isPublic, func(on: bool) -> void: run(Ui.game.set_party_public.bind(on)), "Everyone comes along when you go to %s camp, also to private ones." % ("a" if is_menu else "another"), false, true) if leads \
				else Rows.switch_row("Go along with " + leader, party.comesAlong, func(on: bool) -> void: run(Ui.game.set_comes_along.bind(on)), "", false, true),
		]),
		People.sure("End the party for everyone?", &"x", "End party", _end, _set_ending.bind(false)) if _is_ending else People.buttons([
			People.small(&"hand", "Bring everyone", run.bind(Ui.game.call_party), { &"kind": &"Primary", &"is_rash": true }) if leads and not is_menu and is_any.call(func(one: Dictionary) -> bool: return one.isOnline and not one.player) else null,
			People.small(&"message-circle", "Message", _write) if is_any.call(func(one: Dictionary) -> bool: return one.isOnline) else null,
			People.small(&"log-out", "Leave party", run.bind(Ui.game.leave_party), { &"is_rash": true }),
			People.small(&"x", "End party", _set_ending.bind(true), { &"is_rash": true }) if leads and others else null,
		]),
	]

func _none() -> Array:
	var rows: Array = [People.nobody("Looking for some..." if _public == null else "There are none right now.")]
	if _public: rows = _public.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, People.row(one, {
		&"status": "%d of %d" % [one.size, Parties.PARTY_SIZE], &"buttons": People.short(&"headset", "Join party", run.bind(Ui.game.join_party.bind(one.id, one.name, one.look)), false, "Join party", true),
	})))
	return [
		H.column([H.text(STAY, &"Large"), H.button("Create a party", &"Primary", run.bind(Ui.game.create_party), { &"icon": &"plus", &"least": Vector2(0, 40) })], 16),
		Rows.group("Public parties", rows),
	]

func render() -> Variant:
	var state := UiState.the
	if not state.called(): return UiScroll.around([
		H.text(STAY + " Pick a name first, for the others to know you.", &"Large"), H.button("Pick a name", &"Primary", props.introduce, { &"icon": &"pencil", &"least": Vector2(0, 40) }),
	])
	return [
		UiScroll.around([
			problem("That didn't work. Try again in a moment."),
			People.section("Invite you to their party", state.party_invites.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, AskingRow.invite(one, run)))),
			_own() if state.party else _none(),
		], 24),
		H.every(MenuLists.REFRESH, _read) if not state.party else null,
	]
