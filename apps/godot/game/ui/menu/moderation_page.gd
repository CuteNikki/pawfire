class_name ModerationPage
extends ActingView
# For those who look after the whole game: what was reported, who plays, and what was done. Props: go(): closes the menu, to see
# where the player went

var _found := {}
var _tab := "Reports"
var _search := ""
var _announced := ""
# Whether a developer looks for another game moderator, and what they typed
var _is_picking := false
var _wanted := ""
var _was_asking := false

func mounted() -> void:
	watch(&"players", &"ghost", &"reports", &"you", &"phase", &"account_role")
	watch_screen()
	watch_settings(&"keys")
	# Right after something was done, or reported
	_follow(UiState.the.changed, func(name: StringName) -> void:
		var is_asking := not UiState.the.asking.is_empty()
		if name == &"reports" or name == &"asking" and _was_asking and not is_asking: _read()
		_was_asking = is_asking)

func _read() -> void:
	if UiState.the.asking: return
	var answer := await Ui.game.read_moderation()
	has_failed = answer.is_empty()
	if answer: _found = answer
	rerender()

func _does(action: Callable) -> void:
	var worked: bool = await action.call()
	await _read()
	if worked: return
	has_failed = true
	rerender()

func _pick(tab: String) -> void:
	_tab = tab.get_slice(" (", 0)
	rerender()

static func _reason(one: Dictionary) -> String:
	var name: String = ModerationCalls.REASON_NAMES[one.reason]
	return "%s, %s" % [name, one.note] if one.note else name

func _ask(target: Dictionary, name: String, more := {}) -> void:
	UiState.the.change({ &"asking": { about = "measure", target = target, name = name, measure = "warn" }.merged(more) })

func _look_into(id: String) -> void:
	Ui.game.look_into(id)
	props.go.call()

# In the menu that the game opens with, there's nowhere to go from and nobody to be invisible for
static func _is_at_camp() -> bool: return not UiState.the.is_in_menu()

func _go_to(player: String) -> void:
	Ui.game.go_to(player)
	props.go.call()

func _report(report: Dictionary) -> Dictionary:
	var before := int(report.before)
	var facts := "At %s. " % report.camp
	facts += "Warned, kicked or banned %s before." % ("once" if before == 1 else "%d times" % before) if before else "Nothing before."
	if not report.player: facts += " Not playing right now."
	return H.keyed(report.id, People.row(report, {
		&"status": "%sReported by %s, %s" % ["Guest. " if report.isGuest else "", report.by, ModerationCalls.moment_of(report.at)],
		&"buttons": People.short(&"check", "Done", _does.bind(Ui.game.close_report.bind(report.id)), false, "Done with the report about " + report.name, true),
		&"below": [
			H.panel(&"MutedBox", H.column([
				H.text(_reason(report), &"Bold"), H.text(facts, &"Muted"), report.lines.map(func(line: String) -> Dictionary: return H.text('"%s"' % line)), ReportSound.of(report),
			], 4)),
			People.buttons([
				People.small(&"eye-off", "Join unseen", _look_into.bind(report.id), { &"is_rash": true }) if report.player and _is_at_camp() else null,
				People.small(&"gavel", "Do something", _ask.bind({ report = report.id }, report.name, { reason = report.reason, look = report.look })),
			]),
		],
	}))

func _playing(one: Dictionary) -> Dictionary:
	var state := UiState.the
	var role: Variant = state.my_role() if state.my_role() else null
	var is_below := Moderation.outranks(role, one.role)
	var facts: Array = [one.camp.name]
	if one.isGuest: facts.append("guest")
	for ban: String in one.bars: facts.append(ModerationCalls.MEASURE_NAMES[ban])
	return H.keyed(one.player, People.row(one, {
		&"mark": People.role_badge(one.role), &"status": ", ".join(facts),
		&"below": People.buttons([
			People.small(&"navigation", "Go to", _go_to.bind(one.player), { &"is_rash": true }) if _is_at_camp() else null,
			People.small(&"hand", "Bring", Ui.game.bring.bind(one.player), { &"is_off": not is_below or not state.players.has(one.player), &"is_rash": true }) if _is_at_camp() else null,
			People.small(&"gavel", "Warn or ban", _ask.bind({ player = one.player }, one.name, { look = one.look }), { &"is_off": not is_below }),
		], 3) if one.player != state.you else null,
	}))

func _players() -> Array:
	var wanted := _search.strip_edges().to_lower()
	var there: Array = _found.playing.filter(func(one: Dictionary) -> bool: return not wanted or wanted in one.name.to_lower() or wanted in one.camp.name.to_lower())
	return [
		H.of(UiField, { &"shown": _search, &"placeholder_text": "Search by name or camp", &"accessibility_name": "Search players" }, null, { &"typed": func(text: String) -> void:
			_search = text
			rerender() }),
		People.section("%d playing" % _found.playing.size(), there.map(_playing)) if there else Rows.group("", [People.nobody("Nobody here has that name.")]),
	]

func _measure(taken: Dictionary) -> Dictionary:
	var what: Array[String] = [ModerationCalls.MEASURE_NAMES[taken.measure] + (" " + ModerationCalls.describe_until(taken.until) if taken.isOn else "")]
	if taken.isGuest: what.append("guest")
	if taken.liftedBy: what.append("ended by " + taken.liftedBy)
	return H.keyed(taken.id, People.row(taken, {
		&"status": ", ".join(what), &"buttons": People.short(&"undo-2", "End it", _does.bind(Ui.game.lift_measure.bind(taken.id)), false, "End it for " + taken.name, true) if taken.isOn else null,
		&"below": H.column([
			H.text("%s. By %s, %s" % [_reason(taken), taken.by, ModerationCalls.moment_of(taken.at)], &"Muted"),
			# What got them an automatic ban
			H.text('"%s"' % taken.tried) if taken.get("tried") else null,
		], 4),
	}))

func _measures() -> Array:
	if not _found.measures: return [Rows.group("", [People.nobody("Nobody had to be warned, kicked or banned yet.")])]
	return [["Going on", true], ["Over", false]].map(func(part: Array) -> Variant: return People.section(part[0], _found.measures.filter(func(one: Dictionary) -> bool: return one.isOn == part[1]).map(_measure)))

# Everyone who plays whom a developer could pick to look after the whole game. That's asked again, in a window of its own.
func _pick_game_moderator() -> Dictionary:
	# More are found by typing
	const CHOICES := 8
	var toggle := func(on: bool) -> void:
		_is_picking = on
		rerender()
	if not _is_picking: return People.small(&"shield", "Add a game moderator", toggle.bind(true))
	var wanted := _wanted.strip_edges().to_lower()
	var some: Array = _found.playing.filter(func(one: Dictionary) -> bool: return not one.isGuest and not one.role and (not wanted or wanted in one.name.to_lower()))
	var choose := func(one: Dictionary) -> void:
		UiState.the.change({ &"asking": { about = "game-moderator", id = one.player, name = one.name, look = one.look, camp = one.camp.name, since = one.get("since", 0) } })
	# Where names are the same, there's more to tell them apart
	var is_twice := func(one: Dictionary) -> bool: return some.any(func(other: Dictionary) -> bool: return other.player != one.player and Moderation.is_name_of(other.name, one.name))
	return H.column([
		H.of(UiField, { &"shown": _wanted, &"placeholder_text": "Players with an account", &"accessibility_name": "Search players with an account" }, null, { &"typed": func(text: String) -> void:
			_wanted = text
			rerender() }),
		Rows.group("", some.slice(0, CHOICES).map(func(one: Dictionary) -> Dictionary: return H.keyed(one.player, People.row(one, {
			&"status": one.camp.name,
			&"buttons": People.short(&"check", "Choose", choose.bind(one), false, "Make %s a game moderator" % one.name),
			&"below": H.text(ModerationCalls.describe_since(one.since), &"Muted") if one.get("since") and is_twice.call(one) else null,
		}))) if some else [People.nobody("Nobody who plays with an account has that name.")]),
		People.small(&"check", "Done", toggle.bind(false)),
	], 12)

func _game_moderator(one: Dictionary) -> Dictionary:
	return H.keyed(one.id, People.row(one, { &"mark": People.role_badge("moderator"), &"buttons": People.short(&"user-minus", "Remove", _does.bind(Ui.game.drop_game_moderator.bind(one.id)), false, "Remove %s as a game moderator" % one.name, true) }))

func _announce() -> void:
	var words := Texts.clean_text(_announced, Protocol.MAX_CHAT_LENGTH)
	if not words: return
	Ui.game.announce(words)
	_announced = ""
	rerender()

func _tools() -> Array:
	var state := UiState.the
	var is_developer := state.my_role() == "developer"
	var is_touch := Ui.device == &"touch"
	var key := func(name: StringName) -> String: return Keys.name_of(Keys.of(name))
	var is_pad := Ui.device == &"pad"
	var press := func(name: StringName, which: StringName) -> String: return Pad.name_of(which) if is_pad else key.call(name)
	var type := func(text: String) -> void:
		_announced = text
		rerender()
	return [
		Rows.group("", [
			Rows.switch_row("Invisible" if is_touch else "Invisible (%s)" % key.call(&"hide"), state.ghost.hidden, Ui.game.set_hidden),
			Rows.switch_row("Fly" if is_touch else "Fly (%s)" % key.call(&"fly"), state.ghost.flying, Ui.game.set_flying,
				"While flying, every tap on the jump button lifts you, and the one below it takes you down. Nothing is in your way." if is_touch else "While flying, %s goes up and %s down, and %s is faster. Nothing is in your way." % [press.call(&"jump", &"south"), press.call(&"sink", &"east"), press.call(&"run", &"r2")]),
			Rows.wide_row("Tell everyone who plays", H.row([
				H.of(UiField, { &"shown": _announced, &"max_length": Protocol.MAX_CHAT_LENGTH, &"placeholder_text": "Back in 5 minutes", &"accessibility_name": "Tell everyone who plays" }, null, { &"typed": type, &"sent": _announce }),
				People.short(&"send-horizontal", "Send", _announce, not _announced.strip_edges()),
			])) if is_developer else null,
		]) if _is_at_camp() else Rows.group("", [People.nobody("Being invisible, flying and telling everyone something work once you are at a camp.")]),
		Rows.group("Game moderators", _found.moderators.map(_game_moderator) if _found.moderators else [People.nobody("None yet.")], { &"about": H.text(
			"They look after the whole game, at every camp. Camp moderators are something else: owners pick those for their own camp.", &"Muted",
		) }) if is_developer else null,
		_pick_game_moderator() if is_developer else null,
		H.view(SharedBenchmarks) if is_developer else null,
	]

func render() -> Variant:
	if not UiState.the.my_role():
		# They don't anymore, or aren't signed in
		_found = {}
		return Rows.group("", [People.nobody("Only those who look after the game see this.")])
	var refresh := H.every(MenuLists.REFRESH, _read)
	if not _found: return [H.column([problem()]), refresh]
	var reports := "Reports (%d)" % _found.reports.size() if _found.reports else "Reports"
	return [H.column([
		H.text("For the whole game, at every camp.", &"Muted"),
		Tabs.of([
			[reports, Rows.group("", _found.reports.map(_report) if _found.reports else [People.nobody("Nothing was reported. All is well.")])],
			["Players", _players()], ["Bans", _measures()], ["History", H.view(StaffHistory)], ["Tools", _tools()],
		], reports if _tab == "Reports" else _tab, _pick, 24),
		problem(),
	], 16), refresh]
