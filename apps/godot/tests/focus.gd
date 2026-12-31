extends "res://tests/checks.gd"
# Where the keys and a controller begin on a page of the menu or in a question, and that they're back there after what came of it

const PAGES: Array[StringName] = [&"list", &"catches", &"camps", &"friends", &"party", &"camp", &"new-camp", &"own-camp", &"settings", &"character", &"account", &"map"]
const LOOKS := 0.1

# Whose camp takes a moment to be read
class Slow extends UiExample:
	signal answers
	func read_own_camp() -> Variant:
		await answers
		return super()
	# What nobody should do by pressing the same button twice
	var did: Array[String] = []
	func _do(what: String) -> bool:
		did.append(what)
		return true
	func join(_target: Dictionary) -> void: _do("join")
	func move(_target: Dictionary) -> void: _do("move")
	func leave() -> void: _do("leave")
	func drop_friend(_id: String) -> bool: return _do("drop friend")
	func unblock(_id: String) -> bool: return _do("unblock")
	func leave_party() -> bool: return _do("leave party")
	func end_party() -> bool: return _do("end party")
	func call_party() -> bool: return _do("call party")
	func set_party_public(_on: bool) -> bool: return _do("party public")
	func set_comes_along(_on: bool) -> bool: return _do("comes along")
	func sign_out() -> bool: return _do("sign out")
	func sign_in() -> void: _do("sign in")
	func open_sign_in() -> void: _do("open sign in")
	func cancel_sign_in() -> void: _do("cancel sign in")

var ui: GameUi
var game := Slow.new()

func run() -> void:
	Ui.is_calm = true
	Ui.game = game
	game.fill("signed-in", "playing")
	ui = GameUi.new()
	root.add_child(ui)
	for device: StringName in [&"keys", &"pad"]:
		ui.set_device(device)
		for page in PAGES:
			ui.show_page(page)
			await _settle()
			if page == &"own-camp":
				is_equal(_on(), "Back", "%s: there's nothing else yet" % device)
				game.answers.emit()
				await create_timer(LOOKS * 3).timeout
			# There's nothing to press among the catches
			if page == &"catches": continue
			if page == &"account":
				is_equal(_on(), "Back", "%s: nobody signs out by pressing the same button twice" % device)
				continue
			is_true(_on() not in ["Back", "Close", ""], "%s: %s begins on %s" % [device, page, _on()])
	await _careful()
	await _question()
	await _comes_back()
	await _stays()
	await _never_lost()
	await _sent_out()
	await _signs_out()
	await _writes_on()
	await _stays_in()
	await _asks_in_sight()
	await _into_lists()
	await _goes_on()
	ui.queue_free()
	await process_frame

# Pressing the button that led to a page once more does nothing that can't be taken back, whoever is there
func _careful() -> void:
	var friends := func(there: Dictionary) -> Dictionary: return { &"friends": UiState.the.friends.merged({ friends = [], asking = [], asked = [], blocked = [] }, true).merged(there, true) }
	var asked := [UiExample.acquaintance("b1", "Clover", UiExample.bun)]
	var blocked := [UiExample.acquaintance("c1", "Grumble", UiExample.bear, { isGuest = false })]
	var me := { id = "m1", name = "Shot", look = UiExample.ginger, player = "p1", isOnline = true, inMenu = false, camp = null }
	var other := { id = "m2", name = "Biscuit", look = UiExample.fox, player = null, isOnline = true, inMenu = false, camp = { code = "BCDFGH", name = "Mochi's camp" } }
	var party := func(there: Dictionary) -> Dictionary: return { &"party": UiState.the.party.merged({ you = "m1", leader = "m1", waiting = [], members = [me] }, true).merged(there, true) }
	var cases := {
		"friends, only one asked": [&"friends", friends.call({ asked = asked })],
		"friends, only one blocked": [&"friends", friends.call({ blocked = blocked })],
		"friends, one asked and one blocked": [&"friends", friends.call({ asked = asked, blocked = blocked })],
		"alone in a party": [&"party", party.call({})],
		"leads one that's elsewhere": [&"party", party.call({ members = [me, other] })],
		"leads one that's offline": [&"party", party.call({ members = [me, other.merged({ isOnline = false, camp = null }, true)] })],
		"follows someone elsewhere": [&"party", party.call({ leader = "m2", members = [other, me] })],
		"follows someone offline": [&"party", party.call({ leader = "m2", members = [me, other.merged({ isOnline = false, camp = null }, true)] })],
		"other camps": [&"camps", {}],
		"an account": [&"account", {}],
	}
	var channels: Dictionary = UiState.the.channels
	UiState.the.change({ &"channels": channels.merged({ &"party": {} }, true) })
	for what: String in cases:
		var before := {}
		for name: StringName in cases[what][1]: before[name] = UiState.the.get(name)
		UiState.the.change(cases[what][1])
		ui.show_page(&"list")
		await _settle()
		ui.show_page(cases[what][0])
		await _settle()
		game.did.clear()
		var on := _on()
		var one := root.gui_get_focus_owner() as UiButton
		if one: one.pressed.emit()
		await _settle()
		is_true(on != "" and game.did.is_empty(), "%s: begins on %s, which does %s" % [what, on, game.did])
		ui.chat.close()
		ui.menu.close()
		UiState.the.change(before)
		await _settle()
	UiState.the.change({ &"channels": channels })

func _question() -> void:
	ui.show_page(&"camp")
	await _settle()
	var picked: UiButton = ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.accessibility_name == "Voice chat")[0]
	picked.grab_focus()
	UiState.the.change({ &"asking": { about = "block", id = "someone", name = "Hazel" } })
	await _settle()
	is_true(_on() not in ["Close", "Back", "", "Voice chat"], "a question begins on %s" % _on())
	UiState.the.change({ &"asking": {} })
	await _settle()
	is_equal(_on(), "Voice chat", "and leads back to where they were")

func _comes_back() -> void:
	var usual := root.size
	const LARGE := Vector2i(1280, 720)
	for how: Array in [[LARGE, &"party"], [LARGE, &"settings"], [LARGE, &"camps"], [Vector2i(640, 360), &"settings"]]:
		root.size = how[0]
		ui.set_device(&"keys")
		var page: StringName = how[1]
		ui.show_page(&"list")
		await _settle()
		ui.show_page(page)
		await _settle()
		ui.show_page(&"list")
		await _settle()
		var at := root.gui_get_focus_owner() as UiButton
		is_equal(at.mark if at else &"", page, "back at what leads to it")
		var list: UiScroll = ui.menu.find_children("*", "UiScroll", true, false)[0]
		is_true(not at or list.get_global_rect().encloses(at.get_global_rect()), "%s: which can be seen" % root.size)
	root.size = usual
	await _settle()

# What was pressed may be gone afterwards, wherever that was. The next key begins anew, and does nothing else.
func _never_lost() -> void:
	ui.set_device(&"keys")
	for page: StringName in PAGES + ([&""] as Array[StringName]):
		if page in [&"catches", &"own-camp"]: continue
		UiState.the.change({ &"phase": &"playing" if page else &"menu" })
		ui.show_page(page)
		await _settle()
		var first := _on()
		for key: Key in [KEY_DOWN, KEY_TAB, KEY_ENTER] if page != &"map" else [KEY_TAB, KEY_ENTER]:
			root.gui_release_focus()
			game.did.clear()
			await _press(key)
			is_equal([_on(), ui.menu.page, game.did], [first, page, []], "%s goes on where %s begins" % [OS.get_keycode_string(key), page if page else &"home"])
	UiState.the.change({ &"phase": &"playing" })
	await _settle()
	# Nobody wants them while playing
	for key: Key in [KEY_DOWN, KEY_ENTER]:
		root.gui_release_focus()
		await _press(key)
		is_equal(_on(), "Chat message" if key == KEY_ENTER else "", "no page, nothing to go through")
	ui.chat.close()
	# A click shows nothing of it
	ui.show_page(&"camps")
	await _settle()
	root.gui_release_focus()
	await _settle()
	is_equal(_on(), "", "nothing comes by itself")
	ui.menu.close()
	await _settle()

# Whoever is sent out still types or walks for a moment, and none of that is for the menu that comes up
func _sent_out() -> void:
	for device: StringName in [&"keys", &"pad"]:
		ui.set_device(device)
		for page: StringName in [&"", &"friends"]:
			UiState.the.change({ &"phase": &"playing", &"error": "" })
			await _settle()
			if page: ui.show_page(page)
			else:
				ChatTalk.write_to_everyone()
				ui.chat.open("I was just")
			await _settle()
			game.did.clear()
			UiState.the.change({ &"phase": &"menu" })
			UiState.the.change({ &"error": "You were sent out of the camp." })
			var what := "%s, %s" % [device, page if page else &"typing"]
			await _press(KEY_SPACE)
			await _settle()
			is_equal(_on(), "", "%s: nothing takes the focus" % what)
			for key: Key in [KEY_SPACE, KEY_ENTER, KEY_W]: await _press(key)
			await _hold(KEY_DOWN)
			ui._pad._press_in(ui.menu, &"south")
			ui._pad._press_in(ui.menu, &"south")
			await _settle()
			is_equal([_on(), ui.menu.page, game.did], ["", &"", []], "%s: what they still press does nothing" % what)
			if device == &"pad": ui._pad._move(ui.menu, Vector2.DOWN)
			else: await _press(KEY_DOWN if page else KEY_TAB)
			is_equal([_on(), game.did], ["Play now", []], "%s: until they begin with the menu" % what)
			if device == &"pad": ui._pad._press_in(ui.menu, &"south")
			else: await _press(KEY_ENTER)
			is_equal(game.did, ["join"], "%s: and then it's as usual" % what)
	ui.set_device(&"keys")
	UiState.the.change({ &"phase": &"playing", &"error": "" })
	await _settle()
	ui.show_page(&"list")
	await _settle()
	UiState.the.change({ &"phase": &"menu" })
	await _settle()
	is_equal(_on(), "Play now", "whoever leaves goes on from there")
	UiState.the.change({ &"phase": &"playing" })
	await _settle()

# Every further press of the key that signed out would open the browser to sign in again
func _signs_out() -> void:
	var before := {}
	for one: StringName in [&"account", &"person", &"connected", &"signing_in"]: before[one] = UiState.the.get(one)
	for device: StringName in [&"keys", &"pad"]:
		ui.set_device(device)
		var south := func() -> void:
			if device == &"pad": ui._pad._press_in(ui.menu, &"south")
			else: await _press(KEY_ENTER)
		# At a camp that one is only at with an account, the game is in its menu again
		for is_left: bool in [false, true]:
			var what := "%s, %s" % [device, "out of the camp" if is_left else "at the camp"]
			UiState.the.change(before.merged({ &"phase": &"playing", &"error": "" }))
			await _settle()
			ui.show_page(&"account")
			await _settle()
			_called("Sign out").grab_focus()
			game.did.clear()
			await south.call()
			UiState.the.change({ &"account": &"guest", &"person": {}, &"connected": {} })
			if is_left: UiState.the.change({ &"phase": &"menu" })
			await _settle()
			is_equal(_on(), "", "%s: nothing takes the focus" % what)
			for i in 3: await south.call()
			await _hold(KEY_ENTER)
			is_equal([_on(), game.did], ["", ["sign out"]], "%s: signing out once is all that comes of it" % what)
			if device == &"pad": ui._pad._move(ui.menu, Vector2.DOWN)
			else: await _press(KEY_DOWN)
			is_equal([_on(), game.did], ["Play now" if is_left else "Back", ["sign out"]], "%s: until they go on" % what)
	ui.set_device(&"keys")
	UiState.the.change({ &"phase": &"playing", &"error": "" })
	await _settle()
	# Nor does any other page begin on what opens the browser
	for signing_in: Dictionary in [{}, { state = "waiting", code = "ABCD-EFGH", address = "https://pawfire.xyz/link" }]:
		UiState.the.change({ &"signing_in": signing_in })
		for page: StringName in [&"account", &"friends", &"own-camp"]:
			ui.show_page(page)
			await _settle()
			is_equal(_on(), "Back", "%s of a guest%s" % [page, ", signing in" if signing_in else ""])
	ui.menu.close()
	UiState.the.change(before)
	await _settle()

# However often it's pressed, what's behind a question can't be reached
func _stays_in() -> void:
	ui.show_page(&"camp")
	await _settle()
	UiState.the.change({ &"asking": { about = "block", id = "someone", name = "Hazel" } })
	await _settle()
	for key: Key in [KEY_TAB, KEY_DOWN, KEY_UP, KEY_LEFT, KEY_RIGHT]:
		var seen := {}
		for i in 8:
			await _press(key)
			seen[root.gui_get_focus_owner()] = ui.asking.is_ancestor_of(root.gui_get_focus_owner())
		is_true(not seen.values().has(false), "%s stays in the question" % OS.get_keycode_string(key))
		if key == KEY_TAB: is_equal(seen.size(), 3, "all of it can be reached")
	UiState.the.change({ &"asking": {} })
	await _settle()
	ui.show_page(&"character")
	await _settle()
	var presets: UiButton = ui.menu.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.accessibility_name == "Presets")[0]
	presets.grab_focus()
	await _press(KEY_ENTER)
	for i in 40:
		await _press(KEY_TAB)
		if not UiPopover.opened or not UiPopover.opened.is_ancestor_of(root.gui_get_focus_owner()):
			is_true(false, "Tab stays among the presets, but was on %s" % _on())
			break
	is_true(UiPopover.opened != null, "they are still there")
	UiPopover.opened.close()
	ui.menu.close()
	await _settle()

# Asking once more takes more room than the button it was
func _asks_in_sight() -> void:
	root.min_size = Vector2i(200, 200)
	var before := root.size
	for high: int in [720, 800]:
		root.size = Vector2i(1280, high)
		ui.show_page(&"camp")
		await _settle()
		_called("Island").pressed.emit()
		await create_timer(LOOKS).timeout
		_called("Another one").pressed.emit()
		await _settle()
		_called("Use this island").grab_focus()
		await _press(KEY_ENTER)
		await _settle()
		is_equal(_on(), "Cancel", "%d high: it goes on with the question" % high)
		for called: String in ["Cancel", "Switch"]:
			var one := _called(called)
			var box := one.get_global_rect()
			var node := one.get_parent()
			while not node is ScrollContainer: node = node.get_parent()
			is_true((node as Control).get_global_rect().encloses(box), "%d high: %s is in sight, at %s" % [high, called, box])
		ui.menu.close()
		await _settle()
	root.size = before

# Down from the tabs, a controller gets to all there is on the page
func _into_lists() -> void:
	var before := root.size
	root.size = Vector2i(1280, 800)
	ui.set_device(&"pad")
	ui.show_page(&"camp")
	await _settle()
	_called("Camp").grab_focus()
	var seen: Array[String] = []
	for i in 5:
		ui._pad._move(ui.menu, Vector2.DOWN)
		await process_frame
		seen.append(_on())
	is_equal(seen, ["Copy invite", "New code", "Name", "With an invite", "Only players with an account"], "nothing is left out below the tabs")
	ui.menu.close()
	await _settle()
	ui.set_device(&"keys")
	root.size = before

# What a controller was on may be gone by itself or by pressing it. It's never nowhere, and doesn't press what's there now as well.
func _goes_on() -> void:
	var before := {}
	for one: StringName in [&"party", &"party_invites", &"friends"]: before[one] = UiState.the.get(one)
	ui.set_device(&"pad")
	UiState.the.change({ &"party": {}, &"party_invites": [], &"phase": &"playing" })
	ui.show_page(&"party")
	await create_timer(LOOKS * 2).timeout
	_called("Create a party").grab_focus()
	var me := { id = "m1", name = "Shot", look = UiExample.ginger, player = "p1", isOnline = true, inMenu = false, camp = null }
	UiState.the.change({ &"party": { id = "c", leader = "m1", you = "m1", members = [me], waiting = [], isPublic = false, comesAlong = true } })
	await _settle()
	is_true(_on() != "", "after creating a party it's on something")
	is_true(not root.gui_get_focus_owner().get(&"is_rash"), "which does nothing at once, but was %s" % _on())
	game.did.clear()
	_called("Leave party").grab_focus()
	await _settle()
	UiState.the.change({ &"party": {} })
	await _settle()
	is_equal(_on(), "Create a party", "after leaving it, it's on what's there instead")
	var pressed := [0]
	_called("Create a party").pressed.connect(func() -> void: pressed[0] += 1)
	ui._pad._press_in(ui.menu, &"south")
	is_equal(pressed[0], 0, "but the same press twice doesn't do that, too")
	await create_timer(AccountPage.TWICE / 1000.0 + LOOKS).timeout
	ui._pad._press_in(ui.menu, &"south")
	is_equal(pressed[0], 1, "and a while later it does")
	# In the middle of a long list, it stays there
	var many := range(20).map(func(i: int) -> Dictionary: return UiExample.friend("f%d" % i, "Friend %d" % i, UiExample.fox))
	UiState.the.change({ &"friends": UiState.the.friends.merged({ friends = many, asking = [], asked = [], blocked = [] }, true) })
	ui.show_page(&"friends")
	await _settle()
	var middle := _called("More about Friend 10")
	middle.grab_focus()
	await _settle()
	var list := PadInput._list_of(middle)
	var at := list.scroll_vertical
	is_true(at > 0, "it's in the middle of the list")
	UiState.the.change({ &"friends": UiState.the.friends.merged({ friends = many.filter(func(one: Dictionary) -> bool: return one.name not in middle.accessibility_name) }, true) })
	await _settle()
	var on := root.gui_get_focus_owner()
	is_true(on != null and on != middle and PadInput.is_in_sight(on) and absi(list.scroll_vertical - at) < list.size.y / 2, "with one of them gone, it goes on next to that: on %s, %d from there" % [_on(), list.scroll_vertical - at])
	# The benchmark takes the place of the menu, and gives it back
	ui.menu.close()
	UiState.the.change({ &"phase": &"menu" })
	await _settle()
	for state: Array in [[&"before", "Start"], [&"result", "Copy report"]]:
		var benchmark := UiExample.benchmark(state[0])
		ui.add_child(benchmark)
		ui.instead = benchmark
		await _settle()
		is_equal(_on(), state[1], "the benchmark, %s, begins on something" % state[0])
		ui.instead = null
		benchmark.queue_free()
		await _settle()
		is_equal(_on(), "Play now", "and so does the menu after it")
	# Those who use keys see nothing by itself
	ui.set_device(&"keys")
	root.gui_release_focus()
	await _settle()
	is_equal(_on(), "", "nothing comes by itself with keys")
	ui.menu.close()
	UiState.the.change(before.merged({ &"phase": &"playing" }))
	await _settle()

func _called(words: String) -> UiButton:
	for one: UiButton in ui.find_children("*", "UiButton", true, false): if one.accessibility_name == words and one.is_visible_in_tree(): return one
	return null

func _press(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame

# The chat stays open for whoever writes to their party or a friend, who go on in the middle of a word
func _writes_on() -> void:
	const AT := 5
	var before := { &"party": UiState.the.party, &"whisper_to": UiState.the.whisper_to, &"to_party": UiState.the.to_party }
	var friend: Dictionary = UiState.the.friends.friends[0]
	var whom := {
		"a party": { &"party": { id = "c", leader = "you", you = "you", members = [], waiting = [], isPublic = false, comesAlong = true }, &"to_party": true, &"whisper_to": {} },
		"a friend": { &"to_party": false, &"whisper_to": { id = friend.id, friend = friend.id, name = friend.name } },
	}
	for what: String in whom:
		UiState.the.change(whom[what])
		ui.chat.open("I was just about")
		var field: UiField = ui.chat._field
		field.caret_column = AT
		await _settle()
		game.did.clear()
		UiState.the.change({ &"phase": &"menu" })
		UiState.the.change({ &"error": "You were sent out of the camp." })
		await _settle()
		is_equal([_on(), field.caret_column, field.text, field.is_editing()], ["Chat message", AT, "I was just about", true], "%s: the field stays as it was" % what)
		for key: Key in [KEY_ENTER, KEY_TAB, KEY_DOWN]:
			root.gui_release_focus()
			await _press(key)
			is_equal([_on(), field.caret_column, field.text, field.is_editing(), game.did], ["Chat message", AT, "I was just about", true, []], "%s: %s goes back into it" % [what, OS.get_keycode_string(key)])
		root.gui_release_focus()
		await _press(KEY_ESCAPE)
		await _settle()
		is_equal([ui.chat.is_open, _on()], [false, ""], "%s: Escape closes it" % what)
		ui.show_page(&"friends")
		await _settle()
		ui.menu.close()
		ui.chat.open()
		await _settle()
		is_equal(_on(), "Chat message", "%s: nor does the menu take it from whoever writes from one of its pages" % what)
		ui.chat.close()
		ui.chat._write({ text = "", closes = false })
		UiState.the.change({ &"phase": &"playing", &"error": "" })
		await _settle()
	UiState.the.change(before)

# What's still sent for a key that was down before
func _hold(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	event.echo = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

# Somebody was quicker than the page
func _stays() -> void:
	ui.menu.close()
	await _settle()
	ui.show_page(&"own-camp")
	await _settle()
	ui.menu.close()
	await _settle()
	game.answers.emit()
	await create_timer(LOOKS * 3).timeout
	is_equal([_on(), ui.menu.page], ["", &""], "nothing happens to a page that's gone")

# What it's called for those who can't see it
func _on() -> String:
	var one := root.gui_get_focus_owner()
	if not one: return ""
	return one.accessibility_name if one.accessibility_name else String(one.get(&"text")) if one.get(&"text") else String(one.name)

func _settle() -> void: for i in 4: await process_frame
