extends "res://tests/checks.gd"
# Pages that stay after they were left: they are the same ones when they come back, with whatever changed meanwhile, and begin anew

var ui := GameUi.new()

func run() -> void:
	Ui.is_calm = true
	root.size = Vector2i(402, 714)
	var example := UiExample.new()
	Ui.game = example
	example.fill("signed-in", "menu")
	root.add_child(ui)
	await _settle()
	UiState.the.change({ &"phase": &"playing" })
	ui.show_page(&"settings")
	await _settle()
	is_true(_button("Low") != null, "settings open with the graphics")
	var page := _seen_view(SettingsPage)
	var low := _button("Low")
	page.open("Controls")
	await _settle()
	is_true(not low.is_visible_in_tree(), "what was there is out of sight")
	is_equal(low.theme_type_variation, &"Option", "not picked yet")
	Settings.change({ &"auto_quality": false }.merged(Settings.qualities[&"low"]), false)
	await _settle()
	is_equal(low.theme_type_variation, &"Option", "nothing is made anew that nobody sees")
	page.open("Graphics")
	await _settle()
	is_equal(_button("Low"), low, "the same button is there again")
	is_equal(low.theme_type_variation, &"OptionOn", "with what changed meanwhile")
	page.open("Controls")
	await _settle()
	ui.menu.close()
	await _settle()
	is_true(not page.is_visible_in_tree(), "nothing is seen once the menu is closed")
	ui.show_page(&"list")
	await _settle()
	is_true(_seen_view(GameList) != null and not page.is_visible_in_tree(), "the list is")
	ui.show_page(&"settings")
	await _settle()
	is_equal(_seen_view(SettingsPage), page, "the same page is there again")
	is_equal(_button("Low"), low, "it begins with the graphics again")
	ui.show_page(&"friends")
	await _settle()
	var friends := _seen_view(FriendsPage)
	ui.show_page(&"list")
	await _settle()
	is_true(not is_instance_valid(friends), "other pages go")
	UiState.the.change({ &"phase": &"menu" })
	await _settle()
	is_true(_seen_view(HomeList) != null, "there is another list at home")
	is_true(_seen_view(GameList) == null, "the one from the camp is gone")
	is_true(not is_instance_valid(page), "and so are the settings from there")
	ui.free()

func _settle() -> void: for i in 4: await process_frame

func _seen_view(type: Script) -> UiView:
	for view: UiView in ui.menu.find_children("*", "MarginContainer", true, false).filter(func(one: Node) -> bool: return is_instance_of(one, type)): if view.is_visible_in_tree(): return view
	return null

func _button(words: String) -> UiButton:
	for button: UiButton in ui.menu.find_children("*", "UiButton", true, false): if button.is_visible_in_tree() and button.text == words: return button
	return null
