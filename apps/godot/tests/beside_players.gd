extends "res://tests/checks.gd"
# The list of who is at the camp lies over who is in the party, and nothing of those is left next to it

func run() -> void:
	Ui.is_calm = true
	var game := UiExample.new()
	Ui.game = game
	root.min_size = Vector2i(200, 200)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(320, 568)]:
		root.size = size
		game.fill("signed-in", "playing")
		var ui := GameUi.new()
		root.add_child(ui)
		await _settle()
		var party := ui.hud.find_children("*", "PartyList", true, false)[0] as PartyList
		var button := ui.hud._players_button
		var at := button.get_global_rect()
		is_true(party.is_visible_in_tree() and party.size.y > 0, "%s: the party is there" % size)
		ui.hud.show_players()
		await _settle()
		is_true(ui.hud._players != null and not party.is_visible_in_tree(), "%s: not next to the list" % size)
		is_equal(button.get_global_rect(), at, "%s: what's above it stays where it is" % size)
		ui.hud._players.close()
		await _settle()
		is_true(party.is_visible_in_tree(), "%s: back after that" % size)
		ui.free()

func _settle() -> void: for i in 6: await process_frame
