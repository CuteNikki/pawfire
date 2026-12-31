class_name KeptOutList
extends ActingView
# Everyone who can't come to a camp, to let them in again. Props: camp, see CampTeamCalls

var _list: Variant = null

func mounted() -> void:
	_read()
	watch(&"phase")
	watch_screen()

func _read() -> bool:
	var answer: Variant = await Ui.game.read_kept_out(props.camp)
	if answer != null: _list = answer
	if answer == null: has_failed = true
	rerender()
	return answer != null

func _let_in(id: String) -> bool:
	if not await Ui.game.let_in(props.camp, id): return false
	return await _read()

func render() -> Variant:
	var rows: Array = [Rows.inset(H.panel(&"MutedBox", null, { &"custom_minimum_size": Vector2(0, 40) }))]
	if _list != null: rows = _list.map(func(one: Dictionary) -> Dictionary: return H.keyed(one.id, People.row(one, {
		&"status": "Guest, for a day" if one.get("isGuest") else "", &"buttons": People.short(&"door-open", "Let in", run.bind(_let_in.bind(one.id)), false, "Let %s in" % one.name, true),
	}))) if _list else [People.nobody("Everyone can come.")]
	return Rows.group("Kept out", rows, { &"about": H.column([
		H.text("Whoever bothers you here can be sent out: interact with them, or find them in the list of players.", &"Muted"), problem(),
	]) })
