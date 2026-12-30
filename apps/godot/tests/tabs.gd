extends "res://tests/checks.gd"
# No tab is cut off, wherever there are any and however narrow the menu or the window is

const PAGES: Array[StringName] = [&"camp", &"new-camp", &"own-camp", &"moderation", &"settings", &"character"]
const SIZES: Array[Vector2i] = [Vector2i(320, 568), Vector2i(360, 740), Vector2i(390, 844), Vector2i(568, 320), Vector2i(639, 800), Vector2i(640, 800), Vector2i(767, 700), Vector2i(844, 390), Vector2i(1280, 720), Vector2i(1920, 1080)]
const REPORTS := 128

func run() -> void:
	Ui.is_calm = true
	root.min_size = Vector2i(200, 200)
	var game := UiExample.new()
	Ui.game = game
	var seen := {}
	for phase: String in ["menu", "playing"]:
		for size in SIZES:
			root.size = size
			game.fill("signed-in", phase)
			if phase == "playing": UiState.the.change({ &"players": UiState.the.players.merged({ UiState.the.you: UiState.the.players[UiState.the.you].merged({ isOwner = true }, true) }, true) })
			var ui := GameUi.new()
			root.add_child(ui)
			for page in PAGES:
				ui.show_page(page)
				await _settle()
				for row in _rows(ui.menu):
					var where := "%s, %s, %s" % [phase, page, size]
					seen[page] = maxi(seen.get(page, 0), row.get_child_count())
					_fits(row, where)
			ui.free()
	is_equal(seen, { &"camp": 5, &"new-camp": 3, &"own-camp": 5, &"moderation": 5, &"settings": 5, &"character": 4 }, "all pages with tabs were looked at")
	await _others()

func _rows(from: Node) -> Array[Control]:
	var found: Array[Control] = []
	for one: UiButton in from.find_children("*", "UiButton", true, false):
		if one.is_visible_in_tree() and String(one.theme_type_variation).begins_with("Tab") and one.get_parent() not in found: found.append(one.get_parent())
	return found

func _fits(row: Control, where: String) -> void:
	var end := 0.0
	for one: UiButton in row.get_children():
		var needs := one.get_theme_font(&"font").get_string_size(one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, one.get_theme_font_size(&"font_size")).x + one.get_theme_stylebox(&"normal").get_minimum_size().x
		is_true(needs <= one.size.x, "%s: \"%s\" needs %.1f and has %.1f" % [where, one.text, needs, one.size.x])
		is_near(one.position.x, end, "%s: \"%s\" begins where the one before it ends" % [where, one.text], 0.5)
		end = one.position.x + one.size.x
	is_true(end <= row.size.x + 0.5, "%s: all of them are within the track" % where)

# With numbers in them, and less and less room
func _others() -> void:
	var there := Control.new()
	there.theme = UiTheme.make()
	root.add_child(there)
	for wide: int in [260, 300, 340, 380, 420, 500, 620]:
		H.fill(there, H.column(Tabs.bar(["Reports (%d)" % REPORTS, "Players", "Bans", "History", "Tools"], "Players", Callable()), 0, { &"size": Vector2(wide, 40) }))
		await _settle()
		for row in _rows(there): _fits(row, "%d wide" % wide)
	there.free()

func _settle() -> void: for i in 6: await process_frame
