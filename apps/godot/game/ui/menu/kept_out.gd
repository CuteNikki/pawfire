class_name KeptOutList
extends ActingView
# Everyone who can't come to the player's camp, to let them in again

var _list: Variant = null

func mounted() -> void: _read()

func _read() -> bool:
	var answer: Variant = await Ui.game.read_kept_out()
	if answer != null: _list = answer
	if answer == null: has_failed = true
	rerender()
	return answer != null

func _let_in(id: String) -> bool:
	if not await Ui.game.let_in(id): return false
	return await _read()

func render() -> Variant:
	var rows: Array = [Rows.inset(H.panel(&"MutedBox", null, { &"custom_minimum_size": Vector2(0, 40) }))]
	if _list != null: rows = _list.map(func(one: Dictionary) -> Dictionary: return People.row(one, {
		&"status": "Guest, for a day" if one.get("isGuest") else "", &"buttons": People.short("Let in", run.bind(_let_in.bind(one.id))),
	})) if _list else [People.nobody("Everyone can come.")]
	return H.column([
		H.text("Whoever bothers you here can be sent out: interact with them, or find them in the list of players.", &"Muted"),
		problem(),
		Rows.group("", rows),
	])
