extends "res://tests/checks.gd"
# What's typed into the chat while there's no connection: it stays in the field if nobody would hear of it, and if the connection
# breaks before the server had it, the chat says so

class Game extends UiGame:
	var hears := false
	var done: Array[String] = []
	func is_heard() -> bool: return hears
	func say(text: String) -> void: done.append(text)
	func say_to_party(text: String) -> void: done.append(text)
	func whisper(text: String, _player: String) -> void: done.append(text)
	func say_action(text: String) -> void: done.append(text)
	func announce(text: String) -> void: done.append(text)
	func change_sky(change: Dictionary) -> void: done.append(change.type)
	func cook(food: String) -> void: done.append(food)
	func set_light(_on: bool) -> void: done.append("light")
	func emote(name: String, _move := "") -> void: done.append(name)

# What each does once it's heard
const SENT := {
	"hello": "hello", "/w bee psst": "psst", "/pc over here": "over here", "/me waves": "waves", "/announce Hi all": "Hi all",
	"/time night": "time", "/weather rain": "weather", "/season fall": "season", "/gamerules dayMinutes 40": "rule", "/cook corn": "corn",
}
const ANYWAY: Array[String] = ["/help", "/time", "/weather", "/gamerules", "/seed", "/w bee", "/pc", "/friend", "/party", "/light", "/wave", "", " "]

# A line to a server that never says anything anymore
class Silent extends Connection:
	func _init() -> void:
		line = SilentLine.new()
		has_greeted = true
class SilentLine extends Line:
	func state() -> WebSocketPeer.State: return WebSocketPeer.STATE_OPEN
	func send(_text: String) -> void: pass
	func close() -> void: pass

func _break_off() -> void:
	var session := Session.new(Storage.new("user://test-unheard"), "http://127.0.0.1:1")
	root.add_child(session)
	var game := PawfireGame.new(session)
	var errors_of := func() -> Array: return session.chat.lines.filter(func(line: Dictionary) -> bool: return line.tone == "error").map(func(line: Dictionary) -> String: return line.parts[0].text)
	session.friends = { friends = [{ id = "f", name = "Moss", player = null }] }
	session.lobby.connection = Silent.new()
	game.say_to_party("Where are you all?")
	game.say_to_friend("Psst", "f")
	session.lobby.connection.closed(-1)
	await process_frame
	is_equal(errors_of.call(), [PawfireGame.UNHEARD_BY % ["the party", "Where are you all?"], PawfireGame.UNHEARD_BY % ["Moss", "Psst"]], "from the menu, into silence")
	for what: String in ["leave", "move"]:
		session.chat.lines = []
		session.connection = Silent.new()
		session.phase = "playing"
		session.players = { x = { name = "Bee" } }
		game.say("Bye")
		game.whisper("See you", "x")
		game.say_action("waves")
		if what == "leave": session.leave()
		else:
			session.next = Silent.new()
			session.arrive()
		await process_frame
		is_equal(errors_of.call(), [PawfireGame.UNHEARD % "Bye", PawfireGame.UNHEARD_BY % ["Bee", "See you"], PawfireGame.UNHEARD % "waves"], "to %s takes along what may be lost" % what)
	session.queue_free()

func run() -> void:
	var game := Game.new()
	Ui.game = game
	var state := UiState.the
	state.change({
		&"phase": &"reconnecting", &"you": "me", &"account_role": "developer", &"party": { id = "party", you = "p", leader = "p", members = [] },
		&"players": { me = { name = "Ada", role = "developer" }, b = { name = "Bee", role = null } }, &"camp": { about = Camps.EVERYONES_CAMP, mayChange = true },
	})
	for line: String in SENT:
		var before := state.chat.size()
		is_equal(ChatTalk.send(line), { text = line, closes = false }, "'%s' stays in the field" % line)
		is_equal([game.done, state.chat.size(), state.chat[-1].parts[0].text], [[], before + 1, ChatTalk.UNHEARD], "nothing is sent, and it says so")
	state.change({ &"chat": [] })
	for line in ANYWAY:
		ChatTalk.send(line)
		is_true(state.chat.is_empty() or state.chat[-1].parts[0].text != ChatTalk.UNHEARD or line.strip_edges() == "", "'%s' works anyway" % line)
		state.change({ &"whisper_to": {}, &"to_party": false, &"chat": [] })
	game.done = []
	var picked := ChatTalk.complete(ChatTalk.suggest("/weather ra")[0], "/weather ra", "")
	is_equal([picked.text, picked.at, picked.closes, game.done], ["/weather ra", 11, false, []], "nor is a suggestion lost")
	game.hears = true
	for line: String in SENT:
		game.done = []
		is_equal([ChatTalk.send(line).text, game.done], ["", [SENT[line]]], "'%s' is sent with a connection" % line)
		state.change({ &"whisper_to": {}, &"to_party": false })
	await _break_off()
	Ui.game = UiGame.new()
