extends "res://tests/checks.gd"
# The pages and windows for looking after a camp or the whole game, with example data: what they read and when, and what they say
# before something happens

class Asked extends UiExample:
	var said: Array[String] = []
	# What a camp should be like
	var sent: Array[Dictionary] = []
	# How long the server takes, in seconds
	var takes := 0.0
	# As from a server without camp moderators and histories
	var is_old := false
	func read_camp_history(camp: String, before: String) -> Dictionary:
		said.append("read history")
		return super(camp, before)
	func drop_camp_moderator(id: String, _name: String, camp: String) -> void:
		await Engine.get_main_loop().process_frame
		said.append("drop %s of %s" % [id, camp])
	func read_camp_moderators(camp: String) -> Variant:
		said.append("read camp moderators")
		return super(camp)
	func change_details(details: Dictionary) -> void:
		sent.append(details)
		super(details)
	func change_own_camp(details: Dictionary, events: Array) -> bool:
		sent.append(details)
		if takes: await Engine.get_main_loop().create_timer(takes).timeout
		return super(details, events)
	func read_own_camp() -> Variant:
		var own: Dictionary = super()
		if takes: await Engine.get_main_loop().create_timer(takes).timeout
		if is_old: own.erase("hasTeam")
		return own
	func stop_helping(camp: String) -> bool:
		said.append("stop helping " + camp)
		return true
	# What goes wrong with a new code
	var problem := ""
	func recode_camp(own: Dictionary) -> String:
		said.append("new code for %s, not %s" % [own.name, own.code])
		if takes: await Engine.get_main_loop().create_timer(takes).timeout
		return problem if problem else super(own)

const Scene := preload("res://tests/scenes/ui.gd")
var there: UiRoot
var asked: Asked

func run() -> void:
	Ui.is_calm = true
	await read_what_is_shown()
	await tell_players_apart()
	await show_whom_it_is_about()
	await change_the_hub()
	await say_what_changed()
	await ask_before_removing()
	await get_a_new_code()
	await know_old_servers()
	await sign_out_meanwhile()
	keep_words_apart()
	there.free()
	await fit_on_small_phones()
	Ui.game = UiGame.new()

# Shows something, as if it were a page of the menu
func show(what: Variant, is_old := false) -> void:
	if there: there.free()
	there = UiRoot.new()
	root.add_child(there)
	asked = Asked.new()
	asked.is_old = is_old
	Ui.game = asked
	asked.fill("signed-in", "playing")
	H.fill(there, what)
	await settle()

func settle() -> void: for i in 4: await process_frame

func press(words: String, within: Node = there) -> void:
	var button: UiButton = Scene._find(within, words)
	is_true(button != null, "there is '%s'" % words)
	if button: button.pressed.emit()
	await settle()

# What asks once more
func window() -> Node: return there.find_children("*", "AskingDialog", true, false)[0]

# Everything that is written there
func words() -> Array: return there.find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text.replace(EvenLines.UNBROKEN, " "))

func read_what_is_shown() -> void:
	for page: Dictionary in [H.view(CampPage), H.view(OwnCamp, { &"join": func(_to: Dictionary) -> void: pass })]:
		await show(page)
		var repeats := there.find_children("*", "UiEvery", true, false).size()
		is_equal(asked.said, [], "nobody reads a history that isn't shown")
		await press("History")
		is_equal(asked.said, ["read history"], "and it's read right when it is")
		await press("Camp")
		is_equal(there.find_children("*", "UiEvery", true, false).size(), repeats, "and not anymore after that")
		await press("History")
		is_equal(asked.said.size(), 2, "but again when it's shown again")

# Developers decide about everyone's camp, but not on who can come or on its island
func change_the_hub() -> void:
	await show(H.view(CampPage))
	asked.go_to_hub()
	await settle()
	is_true("Room for" in words() and "Voice chat" in words() and "Tags" in words(), "what developers decide: %s" % [words()])
	is_equal(["Who can come" in words(), Scene._find(there, "Island") != null, Scene._find(there, "100") != null], [false, false, true], "what they don't, and room for all")
	is_equal(there.find_children("*", "LineEdit", true, false).map(func(one: LineEdit) -> String: return one.text), ["Everyone's camp"], "what it's called")
	await press("Weather")
	is_true("Season" in words(), "and the sky as before")
	var others := UiState.the.players.duplicate(true)
	others[UiState.the.you].role = "moderator"
	UiState.the.change({ &"players": others, &"camp": UiState.the.camp.merged({ mayChange = false }, true) })
	await settle()
	is_true(not "Room for" in words() and not "Season" in words(), "nobody else does: %s" % [words()])

# What else is sent along may be older than what the camp is like by then, so the server only takes what's said to have changed
func say_what_changed() -> void:
	for page: Dictionary in [H.view(CampPage), H.view(OwnCamp, { &"join": func(_to: Dictionary) -> void: pass })]:
		await show(page)
		for label: String in ["Only players with an account", "Voice chat"]:
			there.find_children("*", "UiButton", true, false).filter(func(one: UiButton) -> bool: return one.accessibility_name == label)[0].pressed.emit()
			await settle()
		for option: String in ["Everyone", "With an invite", "2", "8", "Quiet", "Chill"]: await press(option)
		var name_field: SettledField = there.find_children("*", "SettledField", true, false)[0]
		name_field.settled.emit("Foxes")
		await settle()
		await press("Island")
		await press("Another one")
		await press("Use this island")
		await press("Switch")
		var parts := asked.sent.map(func(one: Dictionary) -> Array: return one.get("changed", []))
		var told := {}
		for part: Array in parts: told[",".join(part)] = true
		is_equal(told.keys(), ["accountsOnly", "voice", "isPublic", "size", "tags", "name", "island,seed"], "only what they changed")
		for one in asked.sent: is_true(Camps.parse_details(one) != {}, "with everything that older servers need: %s" % [one])
	asked.sent.clear()
	ChatTalk.send("/seed 5")
	is_equal(asked.sent.map(func(one: Dictionary) -> Array: return [one.changed, one.seed]), [[["seed"], 5]], "and the seed from the chat")

func tell_players_apart() -> void:
	await show([H.view(ModerationPage, { &"go": func() -> void: pass }), H.view(AskingDialog)])
	await press("Tools")
	await press("Add a game moderator")
	var apart: Array = asked.read_moderation().playing.filter(func(one: Dictionary) -> bool: return one.name.to_lower() == "biscuit")
	var since := apart.map(func(one: Dictionary) -> String: return ModerationCalls.describe_since(one.since))
	is_equal(words().filter(func(text: String) -> bool: return text.begins_with("Account since")).size(), 2, "since when they have an account is there for the two with one name")
	await press("Make biscuit a game moderator")
	is_equal(UiState.the.asking.id, "p8", "asks about the one who was chosen")
	var said := window().find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text.replace(EvenLines.UNBROKEN, " "))
	is_true("At Mochi's camp" in said and since[1] in said and since[0] not in said, "and says which of them: %s" % [said])
	is_equal(window().find_children("*", "LookPicture", true, false).map(func(one: LookPicture) -> Dictionary: return one.props.look), [UiExample.bun], "with a picture")
	UiState.the.change({ &"asking": {} })

# The same for everything that's asked about someone. The one it's about may leave meanwhile.
func show_whom_it_is_about() -> void:
	await show(H.view(AskingDialog))
	var before := UiState.the.players
	var two := { x = { name = "Hazel", look = UiExample.fox, role = null, afk = false }, y = { name = "Hazel", look = UiExample.bun, role = null, afk = false } }
	UiState.the.change({ &"players": before.merged(two) })
	for about: String in ["report", "measure", "block", "send-out", "keep-out", "camp-moderator", "drop-camp-moderator", "stop-helping", "new-code"]:
		UiState.the.change({ &"asking": { about = "measure", target = { player = "y" }, name = "Hazel" } if about == "measure" else { about = about, id = "a camp" if about in ["stop-helping", "new-code"] else "y", name = "Hazel" } })
		await settle()
		var looks := func() -> Array: return window().find_children("*", "LookPicture", true, false).map(func(one: LookPicture) -> Dictionary: return one.props.look)
		var wanted := [] if about in ["stop-helping", "new-code"] else [UiExample.bun]
		is_equal(looks.call(), wanted, about + " shows whom")
		UiState.the.change({ &"players": before })
		await settle()
		is_equal(looks.call(), wanted, about + " after they left")
		UiState.the.change({ &"asking": {} })
		UiState.the.change({ &"players": before.merged(two) })
		await settle()
	UiState.the.change({ &"players": before })

func know_old_servers() -> void:
	for is_old: bool in [false, true]:
		await show(H.view(OwnCamp, { &"join": func(_to: Dictionary) -> void: pass }), is_old)
		is_equal(Scene._find(there, "History") == null, is_old, "an old server has no history")
		await press("People")
		is_equal(asked.said, [] if is_old else ["read camp moderators"], "nor camp moderators")
		is_equal(there.find_children("*", "KeptOutList", true, false).size(), 1, "but who is kept out")

# While a page is open, or something is about to be written: none of it is for whoever sits there next
func sign_out_meanwhile() -> void:
	var become := func(account: StringName) -> void:
		var state := UiState.the
		var role: Variant = "developer" if account == &"signed-in" else null
		state.change({ &"account": account, &"account_role": role if role else "", &"players": state.players.merged({ p1 = state.players.p1.merged({ role = role }, true) }, true) })
		await settle()
	await show([H.view(ModerationPage, { &"go": func() -> void: pass }), H.view(OwnCamp, { &"join": func(_to: Dictionary) -> void: pass })])
	is_true("Grumble" in words() and "RRTTVV" in words(), "who was reported, and the own camp: %s" % [words()])
	await become.call(&"guest")
	is_equal(["Grumble" in words(), "RRTTVV" in words()], [false, false], "a guest sees neither")
	there.find_children("*", "OwnCamp", true, false)[0]._own = {}
	await become.call(&"signed-in")
	is_true("Grumble" in words() and "RRTTVV" in words(), "and both are asked for anew")
	# What waits for the server is only for the camp it was meant for
	asked.takes = 0.3
	asked.sent.clear()
	for label: String in ["Voice chat", "Only players with an account"]: await press(label)
	await become.call(&"guest")
	await become.call(&"signed-in")
	var own_camp: OwnCamp = there.find_children("*", "OwnCamp", true, false)[0]
	await create_timer(1.0).timeout
	is_equal(asked.sent.map(func(one: Dictionary) -> Array: return one.changed), [["voice"]], "what somebody changed before them doesn't get to their camp")
	is_true(own_camp._own.camp.voice, "nor do they see it")
	asked.takes = 0.0
	await press("Voice chat")
	is_equal(asked.sent.size(), 2, "and they can change theirs")
	await show(H.view(ChatBox, { &"edges": Vector4.ZERO, &"place": Vector2.ZERO }))
	var chat: ChatBox = there.find_children("*", "ChatBox", true, false)[0]
	for is_open: bool in [true, false]:
		chat.open("a secret for Biscuit")
		await settle()
		is_equal([chat._text, chat._field.text], ["a secret for Biscuit", "a secret for Biscuit"], "about to be sent")
		if not is_open: chat.close()
		await become.call(&"guest")
		is_equal([chat._text, chat._field.text if is_open else ""], ["", ""], "isn't there anymore")
		await become.call(&"signed-in")
	chat.close()

# Someone can only be picked again while they are there
func ask_before_removing() -> void:
	await show([H.view(CampModerators, { &"camp": CampTeamCalls.OWN, &"name": "Quiet corner", &"is_here": false }), H.view(AskingDialog)])
	await press("Remove Clover as a camp moderator")
	is_equal(asked.said, ["read camp moderators"], "one click removes nobody")
	is_true(words().any(func(text: String) -> bool: return text.begins_with("Remove Clover as a camp moderator of Quiet corner?")), "it asks, about the right camp")
	await press("Cancel")
	await press("Remove Clover as a camp moderator")
	await press("Remove", window())
	await settle()
	is_equal(asked.said, ["read camp moderators", "read camp moderators", "drop c2 of Quiet corner", "read camp moderators"], "and only then it does, and reads the list again")
	# The others ask the same, from the list of players and the wheel
	await show([H.view(PlayerRow, { &"id": "p2", &"whisper": func(_id: String, _name: String) -> void: pass }), H.view(AskingDialog)])
	await press("More about Biscuit")
	await press("Remove as camp moderator")
	is_equal([UiState.the.asking.about, UiState.the.asking.id], ["drop-camp-moderator", "p2"], "on the list of players")
	UiState.the.change({ &"asking": {} })
	Wheels.pick_interaction("drop-camp-moderator", "p2", "Biscuit")
	is_equal(UiState.the.asking.about, "drop-camp-moderator", "and on the wheel")
	is_equal(asked.said, [], "without doing it")
	UiState.the.change({ &"asking": { about = "stop-helping", id = "BCDFGH", name = "Mochi's camp" } })
	await settle()
	is_true("Stop being a camp moderator of Mochi's camp? Only its owner can pick you again." in words(), "those who help are asked as well")
	await press("Stop", window())
	is_equal([asked.said, UiState.the.asking], [["stop helping BCDFGH"], {}], "before they stop")

# Only its owner can, wherever they see its code
func get_a_new_code() -> void:
	const NEW := "New code"
	var usual := root.size
	# As large as a computer's, where the question is in the middle
	root.size = Vector2i(1280, 720)
	for page: Dictionary in [H.view(CampPage), H.view(OwnCamp, { &"join": func(_to: Dictionary) -> void: pass })]:
		await show([page, H.view(AskingDialog)])
		is_true("RRTTVV" in words(), "the code: %s" % [words()])
		await press(NEW)
		is_equal(asked.said, [], "one click changes nothing")
		is_true("Get a new code for Shot's camp? The old code and old invite links stop working. Whoever is at the camp stays." in words(), "it says what will happen: %s" % [words()])
		await press("Cancel")
		is_equal([asked.said, UiState.the.asking], [[], {}], "nor does thinking better of it")
		await press(NEW)
		asked.problem = CampCalls.NO_NEW_CODE
		asked.takes = 0.2
		var at: Rect2 = Scene._find(window(), "Get new code").get_global_rect()
		await press("Get new code", window())
		is_equal(Scene._find(window(), "Get new code").disabled, true, "nobody asks twice while the server thinks")
		await create_timer(0.4).timeout
		is_equal(asked.said, ["new code for Shot's camp, not RRTTVV"], "it's asked for once")
		is_equal([CampCalls.NO_NEW_CODE in words(), "RRTTVV" in words(), UiState.the.asking.about], [true, true, "new-code"], "what went wrong is right there")
		is_equal(Scene._find(window(), "Get new code").get_global_rect(), at, "and no button moves for it")
		asked.problem = ""
		asked.takes = 0.0
		await press("Get new code", window())
		await settle()
		is_equal([asked.said.size(), UiState.the.asking], [2, {}], "to be tried again")
		is_equal(["WWXXZZ" in words(), "RRTTVV" in words()], [true, false], "the new one takes its place: %s" % [words()])
		await press("History")
		is_true("Gave the camp a new code" in words(), "and the history says so: %s" % [words()])
	await show(H.view(CampPage))
	var others := UiState.the.players.duplicate(true)
	others[UiState.the.you].merge({ isOwner = false, isCampModerator = true }, true)
	UiState.the.change({ &"players": others })
	await settle()
	is_equal(["RRTTVV" in words(), Scene._find(there, NEW)], [true, null], "camp moderators only see the code")
	asked.go_to_hub()
	await settle()
	is_equal(Scene._find(there, NEW), null, "and everyone's camp has none")
	root.size = usual

# On a wheel, no name covers the number beside it, nor leaves its place, however long it is and wherever it lands
func keep_words_apart() -> void:
	var state := UiState.the
	var wheels: Array = [Wheels.foods(), Wheels.games()]
	for current: String in ["", "sit", "sleep"]:
		var all := Wheels.GROUPS.map(func(one: Array) -> Array: return one[2].map(func(emote: Array) -> Dictionary: return Wheels.slice(emote[0], Wheels._label_now(emote[0], emote[1], current), emote[2])))
		wheels.append(Wheels.emotes())
		wheels.append_array(all)
	for me: Array in [[true, "developer"], [false, "moderator"], [true, null]]:
		state.players[state.you].merge({ isOwner = me[0], isCampModerator = not me[0], role = me[1] }, true)
		state.players.p2.merge({ isCampModerator = false, role = null }, true)
		for is_helping: bool in [true, false]:
			state.players.p2.isCampModerator = is_helping and me[0]
			for more: bool in [true, false]: wheels.append(Wheels.interactions("p2", more, more))
	# Words that are only there now and then, next to as many others
	wheels.append(["Friends", "In your party", "Unmute", "Unblock", "Report"].map(func(label: String) -> Dictionary: return { label = label }))
	wheels.append(["Be friends", "No party invites", "Mute", "Block", "Report"].map(func(label: String) -> Dictionary: return { label = label }))
	var close: Array[String] = []
	for wheel: Array in wheels:
		var those: Array = [wheel] + wheel.filter(func(one: Dictionary) -> bool: return one.has("slices")).map(func(one: Dictionary) -> Array: return one.slices)
		for some: Array in those:
			for i in some.size():
				var spots := Wheel.layout(some[i].label, i, some.size())
				var where := "%s, %d of %d" % [some[i].label, i + 1, some.size()]
				if spots.lines.any(func(line: Rect2) -> bool: return line.intersects(spots.key)): close.append(where + " covers its number")
				for line: Rect2 in spots.lines:
					var nearest := Vector2.ZERO.clamp(line.position, line.end)
					if nearest.length() < Wheel.INNER: close.append(where + " is in the middle")
					var farthest := maxf(maxf(line.position.length(), line.end.length()), maxf(Vector2(line.end.x, line.position.y).length(), Vector2(line.position.x, line.end.y).length()))
					if farthest > Wheel.OUTER: close.append(where + " is outside")
	is_equal(close, [], "every name on a wheel has its place")

# What a field is for can be read on the narrowest phones, in the menu as it really is
func fit_on_small_phones() -> void:
	var size_was := root.size
	root.size = Vector2i(320, 640)
	var scene := Scene.new()
	scene.given = { page = "game:moderation" }
	root.add_child(scene)
	await create_timer(1.0).timeout
	for page: Array in [["Players"], ["History"], ["Tools", "Add a game moderator"]]:
		for step: String in page: await press(step, scene)
		for field: UiField in scene.find_children("*", "UiField", true, false):
			var room := field.size.x - field.get_theme_stylebox(&"normal").get_minimum_size().x
			var wide := field.get_theme_font(&"font").get_string_size(field.placeholder_text, HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size(&"font_size")).x
			is_true(wide <= room, "'%s' fits: %.0f of %.0f" % [field.placeholder_text, wide, room])
	scene.free()
	root.size = size_was
