extends "res://tests/checks.gd"
# What comes of everything that can be typed into the chat: who hears what, what the chat says, what stays in the field, and which ways
# there are to go on. All of it is in expected/command-table.json, which -- --write makes anew: whatever is different in it then is
# something that players notice.

const TABLE := "res://tests/expected/command-table.json"
# A clock that stands still
const NOW := 5_000_000.0
# High enough for as many suggestions as there ever are
const WINDOW := Vector2i(1280, 900)

const NAMES: Array[String] = [
	"whisper", "w", "msg", "tell", "dm", "message", "reply", "r", "friend", "friends", "party", "p", "partychat", "pc", "mute", "unmute", "volume", "block", "unblock", "report", "camp", "invite", "camp-moderator",
	"time", "weather", "season", "gamerules", "gamerule", "seed", "respawn", "stuck", "help", "emote", "pat", "hug", "light", "lantern", "torch", "lamp", "floatie", "me", "afk", "away", "roll", "dice", "flip", "coin",
	"snowball", "cook", "map", "players", "photo", "fly", "vanish", "goto", "tp", "bring", "moderate", "announce", "wave", "dance", "sit", "stretch", "nope", "",
]
# What comes after every one of them
const AFTER: Array[String] = ["", " ", " x", " @", " @Bee", " bee", " @Bee hi there", "  @bee  hi ", " @Nobody", " @Dup", " Mo", " @Mo Mo", " @Mo Mo hi", " @Eve", " eve hi", " @Oz hi", " @Asker", " @Blocked", " @Inviter", " 50", " @Bee!"]
# And after some
const MORE := {
	volume = [" @Bee 50", " bee 52%", " @Bee 201", " @Bee -5", " @Bee loud", " @Bee 5 5", " @Mo Mo 0", " Dup 50"],
	time = [" night", " NIGHT", " sunrise", " here", " stop", " go", " berlin", " New York", " 18:30", " 7", " 25", " 7:77", " night please", " n", " b", " be", " new"],
	weather = [" rain", " Rain ", " rain now", " aurora", " stop", " go", " r", " s", " wet"],
	season = [" winter", " newyear", " stop", " w", " s", " autumn"],
	gamerules = [" timeCycle", " timecycle", " timecycle off", " timeCycle maybe", " dayMinutes", " dayMinutes 40", " dayMinutes 0", " dayMinutes 1441", " daym", " dayMinutes ", " dayMinutes 1", " weatherCycle on", " weatherMinutes 5", " seasonCycle off", " seasonDays calendar", " seasonDays 7", " seasonDays 101", " seasonDays c", " auroras always", " auroras sometimes", " auroras a", " gravity", " gravity 1"],
	gamerule = [" dayMinutes 40"],
	seed = [" new", " NEW", " 5", " 4294967296", " -1", " 1 2"],
	camp = [" bcd-fgh", " BCDFGH", " RRTTVV", " nope"],
	cook = [" corn", " Corn", " boot", " m", " corn please"],
	emote = [" wave", " WAVE", " dance", " dance disco", " dance waltz", " wave you", " gr", " d"],
	dance = [" disco", " Paws up", " kicks", " d", " waltz"],
	wave = [" you"],
	me = [" looks at @Bee", " looks at @B"],
	friend = [
		" list", " list x", " add", " add ", " add @", " add @Bee", " add bee", " add @Bee x", " add @Dup", " add @Eve", " accept", " accept ", " accept @", " accept @Asker", " accept @Bee", " decline Asker", " decline @", " remove @Eve", " remove @Oz", " remove @",
		" remove @Bee", " a", " ad", " asker", " @asker x", " @B", " nope @Bee", " Remove @Eve",
	],
	friends = [" add @Bee"],
	party = [
		" list", " create", " Create", " invite", " invite ", " invite @", " invite @Bee", " invite @Eve", " invite @Eve x", " invite @Nobody", " join", " join ", " join @", " join @Inviter", " join @Bee", " accept", " accept @Inviter", " accept @Inviter x",
		" decline", " decline @Inviter", " decline @Bee", " leave", " leave now", " public", " private", " go", " warp", " promote", " promote @Cat", " promote @Bee", " kick @Cat", " kick @", " kick Cat x", " disband", " c", " i", " p", " inviter", " @Cat", " @C", " nope",
	],
	p = [" invite @Bee"],
	pc = [" hi all"],
	announce = [" Good evening"],
	r = [" hi", " @Bee hi"],
}
# Lines that aren't commands, or not quite
const OTHERS: Array[String] = ["hello", "  hello  ", "", "   ", "@B", "hi @B", "hi @Bee", "hi @Mo", "  /time", " /map", "/ time", "//", "bee", "@Eve", "p"]

class Records extends UiGame:
	var did: Array = []
	var lines: Array = []
	var relations := { blocked = "blocked" }
	var line_is_there := true
	func _note(what: String, given: Array = []) -> void: did.append(" ".join(PackedStringArray([what] + given.map(func(one: Variant) -> String: return str(one)))))
	func now() -> float: return NOW
	func is_heard() -> bool: return line_is_there
	func has_account() -> bool: return UiState.the.is_signed_in()
	func relation_to(id: String) -> String: return relations.get(id, "")
	func add_line(title: String, text: String, tone := "") -> void: lines.append("|".join([title, text, tone]))
	func whereabouts() -> Dictionary:
		var others := {}
		for id: String in UiState.the.players: if id != "me": others[id] = { x = float(id.unicode_at(0) * 7 % 13), z = 0.0 }
		return { you = { x = 0.0, z = 0.0 }, others = others }
	func respawn() -> void: _note("respawn")
	func change_details(details: Dictionary) -> void: _note("details", [details.island, "5" if details.seed == 5 else "another"])
	func change_sky(change: Dictionary) -> void: _note("sky", [change.keys(), change.values().map(func(one: Variant) -> Variant: return "here" if one is String and one == DeviceZone.find() else one)])
	func invite_to(code: String) -> String: return "link " + code
	func accept_friend(id: String) -> bool:
		_note("accept", [id])
		return true
	func drop_friend(id: String) -> bool:
		_note("drop", [id])
		return true
	func unblock(id: String) -> bool:
		_note("unblock", [id])
		return true
	func ask_player(id: String, name: String) -> void: _note("ask", [id, name])
	func block_player(id: String, name: String) -> void: _note("block", [id, name])
	func create_party() -> bool:
		_note("create party")
		return true
	func leave_party() -> bool:
		_note("leave party")
		return true
	func end_party() -> bool:
		_note("end party")
		return true
	func set_party_public(on: bool) -> bool:
		_note("party is public", [on])
		return true
	func call_party() -> bool:
		_note("call party")
		return true
	func go_to_leader() -> void: _note("go to leader")
	func promote_member(id: String) -> bool:
		_note("promote", [id])
		return true
	func remove_member(id: String) -> bool:
		_note("remove", [id])
		return true
	func invite_to_party(id: String, name: String, _look := {}) -> bool:
		_note("invite", [id, name])
		return true
	func join_party_of(id: String, name: String) -> bool:
		_note("join party of", [id, name])
		return true
	func decline_party(id: String) -> bool:
		_note("decline party", [id])
		return true
	func set_hidden(on: bool) -> void: _note("hide", [on])
	func set_flying(on: bool) -> void: _note("fly", [on])
	func go_to(id: String) -> void: _note("go to", [id])
	func bring(id: String) -> void: _note("bring", [id])
	func announce(text: String) -> void: _note("announce", [text])
	func say(text: String) -> void: _note("say", [text])
	func whisper(text: String, id: String) -> void: _note("whisper", [id, text])
	func say_action(text: String) -> void: _note("me", [text])
	func roll(of: String) -> void: _note("roll", [of])
	func say_to_friend(text: String, id: String) -> void: _note("whisper to friend", [id, text])
	func say_to_party(text: String) -> void: _note("to party", [text])
	func emote(name: String, move := "") -> void: _note("emote", [name, move])
	func snowball() -> void: _note("snowball")
	func set_light(on: bool) -> void: _note("light", [on])
	func toggle_floatie() -> void: _note("floatie")
	func set_away(on: bool) -> void: _note("away", [on])
	func touch_someone(touch: String, id: String) -> void: _note(touch, [id])
	func cook(food: String) -> void: _note("cook", [food])
	func set_muted(id: String, _name: String, on: bool) -> void: _note("mute", [id, on])
	func set_volume(id: String, percent: int) -> void: _note("volume", [id, percent])
	# The menu says which camp it goes to
	func join(target: Dictionary) -> void: _note("join", [target.code])
	func move(target: Dictionary) -> void: _note("move", [target.code])

var ui: GameUi
var chat: ChatBox
var game := Records.new()

func _one(id: String, name: String, more := {}) -> Dictionary: return { id = id, name = name, look = {}, role = null, number = 0.0, isOwner = false, isCampModerator = false, afk = false }.merged(more, true)

func _friend(id: String, name: String, player: Variant, is_online := true) -> Dictionary:
	return { id = id, name = name, look = {}, player = player, isOnline = is_online, inMenu = false, camp = null, invites = false, inParty = false, member = null, takesCampInvites = true, takesPartyInvites = true, takesWhispers = true }

# Who someone can be while they type
func _situations() -> Dictionary:
	var around := { b = _one("b", "Bee"), c = _one("c", "Cat"), m = _one("m", "Mo"), n = _one("n", "Mo Mo"), d1 = _one("d1", "Dup"), d2 = _one("d2", "Dup") }
	var sky := CampSky.open_sky(NOW, 0.0, func() -> float: return 0.5)
	sky.weather.picked = "rain"
	sky.season.season = "winter"
	var member := func(id: String, name: String, player: Variant) -> Dictionary: return { id = id, name = name, look = {}, player = player, isOnline = true, inMenu = false, camp = null }
	var party := { id = "party", you = "mm", leader = "mm", isPublic = false, comesAlong = false, waiting = [], members = [member.call("mm", "Ada", "me"), member.call("mc", "Cat", "c")] }
	var nobody := { friends = [], asking = [], asked = [], blocked = [], unheard = {}, muted = [] }
	var friends := nobody.merged({ friends = [_friend("f1", "Eve", null), _friend("f2", "Oz", null, false), _friend("f3", "Cat", "c")], asking = [{ id = "a1", name = "Asker", look = {}, player = null }], blocked = [{ id = "x1", name = "Blocked", look = {}, player = null, isGuest = false }] }, true)
	var invite := { id = "i1", name = "Inviter", look = {}, player = null }
	var usual := {
		&"phase": &"playing", &"you": "me", &"account": &"signed-in", &"account_role": "", &"my_name": "Ada", &"players": { me = _one("me", "Ada", { isOwner = true }) }.merged(around), &"friends": friends, &"party": {}, &"party_invites": [],
		&"camp": { about = Camps.EVERYONES_CAMP.merged({ code = "RRTTVV", name = "Ada's camp", island = "small", seed = 77 }, true), mayChange = true, sky = sky }, &"last_whisper": "b", &"ghost": { hidden = false, flying = false }, &"light": false,
		&"whisper_to": {}, &"to_party": false, &"asking": {}, &"is_photo": false, &"bars": {}, &"error": "", &"is_moving": false,
	}
	return {
		"owner, leads a party": usual.merged({ &"party": party }, true),
		"guest": usual.merged({ &"account": &"guest", &"friends": {}, &"players": { me = _one("me", "Ada") }.merged(around), &"camp": usual.camp.merged({ about = Camps.EVERYONES_CAMP, mayChange = false }, true), &"last_whisper": "", &"party_invites": [invite] }, true),
		"camp moderator, in a party": usual.merged({ &"players": { me = _one("me", "Ada", { isCampModerator = true }) }.merged(around), &"camp": usual.camp.merged({ mayChange = false }, true), &"party": party.merged({ leader = "mc" }, true), &"party_invites": [invite] }, true),
		"in the menu": usual.merged({ &"phase": &"menu", &"players": {}, &"camp": {}, &"party": party.merged({ isPublic = true }, true), &"last_whisper": "f1" }, true),
		"nobody yet, in the menu": usual.merged({ &"phase": &"menu", &"players": {}, &"camp": {}, &"friends": nobody, &"account": &"guest", &"last_whisper": "" }, true),
		"moderator, hidden": usual.merged({ &"players": { me = _one("me", "Ada", { role = "moderator" }) }.merged(around), &"ghost": { hidden = true, flying = true } }, true),
		"developer, whispers": usual.merged({ &"players": { me = _one("me", "Ada", { role = "developer" }) }.merged(around), &"whisper_to": { id = "b", name = "Bee" } }, true),
		"without a connection": usual.merged({ &"party": party, &"to_party": true }, true),
	}

func _lines() -> Array[String]:
	var lines: Array[String] = OTHERS.duplicate()
	for name in NAMES: for after: String in AFTER + MORE.get(name, []): lines.append("/" + name + after)
	lines.append_array(["/WHISPER @bee HI", "/Time", "/PARTY", "/w@Bee hi", "/tiem", "/wether snow", "/m", "/t", "/d", "/pa", "/s", "/st", "/la"])
	return lines

func run() -> void:
	Ui.game = game
	root.size = WINDOW
	ui = GameUi.new()
	root.add_child(ui)
	await process_frame
	chat = ui.chat
	var table := {}
	var situations := _situations()
	for situation: String in situations:
		var before: Dictionary = situations[situation]
		game.line_is_there = situation != "without a connection"
		var told := {}
		for line in _lines():
			_begin(before)
			var rows := _rows(line)
			told[line] = { sent = _outcome(before, func() -> void:
				_type(line)
				chat._submit()) }
			if rows: told[line].rows = rows
			if not rows: continue
			told[line].enter = _outcome(before, func() -> void:
				_type(line)
				_enter())
			told[line].picked = range(rows.size()).map(func(i: int) -> String: return _outcome(before, func() -> void:
				_type(line)
				chat._complete(chat._suggested()[i]) if i < chat._suggested().size() else null))
		table[situation] = told
		await process_frame
	await _deferred(situations)
	if "--write" in OS.get_cmdline_user_args(): _write(table)
	_compare(table)
	ui.free()

func _begin(before: Dictionary) -> void:
	ChatTalk.wrote = {}
	chat._sent.clear()
	ChatTalk.write_to_everyone()
	# So that who whispered last is news again
	UiState.the.change(before.merged({ &"last_whisper": "" }, true))
	UiState.the.change(before)
	ChatTalk._asked_at = -ChatTalk.READING
	ChatTalk.is_cut_off = false
	chat.open()
	_type("x")
	chat._write({ text = "", closes = false })
	game.did.clear()
	game.lines.clear()

# At once, as if it was pasted
func _type(line: String) -> void:
	chat._field.text = line
	chat._field.caret_column = line.length()
	chat._field._tell(line)

func _rows(line: String) -> Array:
	_type(line)
	return chat._suggested().map(func(one: Dictionary) -> String: return " / ".join(_words(Suggestions._inner(one))))

# Every text in a row, without the time that it is somewhere right now
static func _words(element: Variant) -> PackedStringArray:
	var words := PackedStringArray()
	if element is Array: for one: Variant in element: words.append_array(_words(one))
	elif element is Dictionary:
		if element.set.get(&"text"): words.append("a clock right now" if element.set.text.ends_with(" right now") else element.set.text.replace("\u00a0", " "))
		words.append_array(_words(element.children))
	return words

func _enter() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	root.push_input(event)

func _outcome(before: Dictionary, does: Callable) -> String:
	_begin(before)
	does.call()
	var state := UiState.the
	var said := PackedStringArray()
	if chat._text: said.append("stays: " + chat._text)
	if not chat.is_open: said.append("closed")
	for did: String in game.did: said.append("does: " + did)
	for line: String in game.lines: said.append("says: " + line)
	if state.whisper_to != before.whisper_to or state.to_party != before.to_party: said.append("to: " + ("party" if state.to_party else state.whisper_to.get("id", "everyone")))
	if state.asking: said.append("asks: %s %s" % [state.asking.about, state.asking.name])
	return "\n".join(said)

# What comes up once the chat is out of its way
func _deferred(situations: Dictionary) -> void:
	for line: String in ["/map", "/players", "/photo"]:
		_begin(situations["owner, leads a party"])
		_type(line)
		chat._submit()
		for i in 2: await process_frame
		is_equal([ui.menu.page, ui.hud._players != null, UiState.the.is_photo], [&"map" if line == "/map" else &"", line == "/players", line == "/photo"], line + " shows it")
		ui.menu.close()
		if ui.hud._players: ui.hud._players.close()
		UiState.the.change({ &"is_photo": false })
		await process_frame

# Each outcome is only there once, as most lines have the same as others
func _write(table: Dictionary) -> void:
	var texts := {}
	var number := func(text: String) -> int: return texts.get_or_add(text, texts.size())
	var kept := {}
	for situation: String in table:
		kept[situation] = {}
		for line: String in table[situation]:
			var one: Dictionary = table[situation][line]
			kept[situation][line] = [number.call(one.sent), one.get("rows", []).map(number), number.call(one.enter), one.picked.map(number)] if one.has("rows") else [number.call(one.sent)]
	var file := FileAccess.open(TABLE, FileAccess.WRITE)
	var lines := PackedStringArray()
	for situation: String in kept: lines.append("%s: {\n%s\n}" % [JSON.stringify(situation), ",\n".join(kept[situation].keys().map(func(line: String) -> String: return JSON.stringify(line) + ": " + JSON.stringify(kept[situation][line])))])
	file.store_string("{\n\"texts\": [\n%s\n],\n%s\n}\n" % [",\n".join(texts.keys().map(func(text: String) -> String: return JSON.stringify(text))), ",\n".join(lines)])

func _compare(table: Dictionary) -> void:
	var wanted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	var text := func(number: float) -> String: return wanted.texts[int(number)]
	for situation: String in table: for line: String in table[situation]:
		var got: Dictionary = table[situation][line]
		var one: Array = wanted[situation][line]
		var where := "%s: '%s'" % [situation, line]
		is_equal(got.sent, text.call(one[0]), where + " is sent")
		is_equal(got.get("rows", []), one[1].map(text) if one.size() > 1 else [], where + " offers")
		if one.size() == 1 or not got.has("rows"): continue
		is_equal(got.enter, text.call(one[2]), where + " and Enter")
		is_equal(got.picked, one[3].map(text), where + " and each of them picked")
