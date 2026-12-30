class_name CampModerators
extends ActingView
# Whom the owner has picked to help with this camp only. Props: camp: see CampTeamCalls, name, is_here: whether the player is at it

var _list: Variant = null
# Who helps of those who are here, to read the list again once that's someone else
var _helping := []

func mounted() -> void:
	watch(&"players", &"phase")
	watch_screen()
	_helping = _here()
	_follow(UiState.the.changed, func(name: StringName) -> void:
		var is_answered := name == &"asking" and not UiState.the.asking
		if not is_answered and (name != &"players" or _here() == _helping): return
		_helping = _here()
		_read())
	_read()

static func _here() -> Array: return UiState.the.players.keys().filter(func(id: String) -> bool: return UiState.the.camp_rank(id) == CampTeam.CAMP_MODERATOR)

func _read() -> bool:
	var answer: Variant = await Ui.game.read_camp_moderators(props.camp)
	if answer != null: _list = answer
	has_failed = answer == null
	rerender()
	return answer != null

# Everyone at the camp whom its owner could pick
static func _others() -> Array:
	var state := UiState.the
	var ids := state.players.keys().filter(func(id: String) -> bool: return id != state.you and not state.camp_rank(id))
	ids.sort_custom(func(one: String, two: String) -> bool: return state.players[one].name.naturalnocasecmp_to(state.players[two].name) < 0)
	if not ids: return [People.nobody("Nobody else is here right now whom you could pick.")]
	return ids.map(func(id: String) -> Dictionary:
		var one: Dictionary = state.players[id]
		return People.row(one, { &"buttons": People.short(&"tent-tree", "Pick", func() -> void: state.change({ &"asking": { about = "camp-moderator", id = id, name = one.name } })) }))

func _ask(about: String, id: String, name: String, look := {}) -> void: UiState.the.change({ &"asking": { about = about, id = id, name = name, look = look, camp = props.name } })

func render() -> Variant:
	var is_owner: bool = props.camp == CampTeamCalls.OWN
	var about := "Only at this camp, they send visitors out and change its name, tags, time, weather and season."
	if is_owner: about += " You can pick up to %d, with an account." % CampTeam.MOST
	var rows: Array = [Rows.inset(H.panel(&"MutedBox", null, { &"custom_minimum_size": Vector2(0, 40) }))]
	if _list != null: rows = _list.map(func(one: Dictionary) -> Dictionary: return People.row(one, {
		&"mark": People.camp_badge(), &"buttons": People.short(&"user-minus", "Remove", _ask.bind("drop-camp-moderator", one.id, one.name, one.look if one.look else {}), false, "Remove %s as a camp moderator" % one.name) if is_owner else null,
	})) if _list else [People.nobody("None yet.")]
	return H.column([
		Rows.group("Camp moderators of " + props.name, rows, { &"about": H.column([H.text(about, &"Muted"), problem()]) }),
		Rows.group("Pick a camp moderator", _others()) if is_owner and props.is_here else null,
		H.text("To pick someone, join your camp while they are there. You find them here then.", &"Muted") if is_owner and not props.is_here else null,
		H.button("Stop being a camp moderator here", &"Outline", _ask.bind("stop-helping", props.camp, props.name), { &"icon": &"user-minus", &"size_flags_horizontal": H.FILL }) if props.is_here and UiState.the.camp_rank() == CampTeam.CAMP_MODERATOR else null,
	], 24)
