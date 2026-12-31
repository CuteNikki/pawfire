extends "res://tests/checks.gd"
# The list of who is at the camp lies over some of who is in the party. Nothing of those is left next to it, and nobody else moves.

func run() -> void:
	Ui.is_calm = true
	var game := UiExample.new()
	Ui.game = game
	root.min_size = Vector2i(200, 200)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(320, 568)]:
		root.size = size
		game.fill("signed-in", "playing")
		# More than the list is high
		var members := range(7).map(func(i: int) -> Dictionary: return { id = "m%d" % (i + 2), name = "Bo" if i % 2 else "Juniper with a long name", look = UiExample.fox, player = null, isOnline = true, inMenu = false, camp = null })
		UiState.the.change({ &"friends": {}, &"party_invites": [], &"party": UiState.the.party.merged({ members = UiState.the.party.members.slice(0, 1) + members }, true) })
		var ui := GameUi.new()
		root.add_child(ui)
		ui.set_device(&"keys" if size.x > 1000 else &"touch")
		await _settle()
		var party := ui.hud.find_children("*", "PartyList", true, false)[0] as PartyList
		var rows := party.get_child(0).get_children()
		var places := rows.map(func(one: Control) -> Rect2: return one.get_global_rect())
		is_equal(rows.map(func(one: Control) -> float: return one.modulate.a), rows.map(func(_one: Control) -> float: return 1.0), "%s: all of the party is there" % size)
		ui.hud.show_players()
		await _settle()
		var list := UiPopover.opened._panel.get_global_rect()
		var gone := 0
		for one: Control in rows:
			var is_below := list.intersects(one.get_global_rect())
			gone += int(is_below)
			is_equal(one.modulate.a, 0.0 if is_below else 1.0, "%s: %s is %s with the list open" % [size, one.get_global_rect(), "gone" if is_below else "still there"])
		if size.x != 844: is_true(gone > 0, "%s: some are below the list" % size)
		if size.x != 320: is_true(gone < rows.size(), "%s: and some aren't" % size)
		is_true(party.is_visible_in_tree(), "%s: it's there" % size)
		is_equal(rows.map(func(one: Control) -> Rect2: return one.get_global_rect()), places, "%s: nobody moves" % size)
		UiPopover.opened.close()
		await _settle()
		is_equal(rows.map(func(one: Control) -> float: return one.modulate.a), rows.map(func(_one: Control) -> float: return 1.0), "%s: all are back after that" % size)
		ui.free()

func _settle() -> void: for i in 6: await process_frame
