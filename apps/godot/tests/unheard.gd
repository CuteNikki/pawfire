extends "res://tests/checks.gd"
# What's typed into the chat while there's no connection: it stays in the field if nobody would hear of it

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

func run() -> void:
	var game := Game.new()
	Ui.game = game
	var state := UiState.the
	state.change({
		&"phase": &"reconnecting", &"you": "me", &"account_role": "developer", &"party": { you = "p", leader = "p", members = [] },
		&"players": { me = { name = "Ada", role = "developer" }, b = { name = "Bee", role = null } }, &"camp": { about = Camps.EVERYONES_CAMP, mayChange = true },
	})
	for line: String in SENT:
		var before := state.chat.size()
		is_equal(ChatTalk.send(line), { text = line, closes = false }, "'%s' stays in the field" % line)
		is_equal([game.done, state.chat.size(), state.chat[-1].parts[0].text], [[], before + 1, ChatTalk.UNHEARD], "nothing is sent, and it says so")
	for line in ANYWAY:
		ChatTalk.send(line)
		is_true(state.chat.is_empty() or state.chat[-1].parts[0].text != ChatTalk.UNHEARD or line.strip_edges() == "", "'%s' works anyway" % line)
		state.change({ &"whisper_to": {}, &"to_party": false, &"chat": [] })
	game.done = []
	var picked := ChatTalk.complete({ kind = "weather", word = "rain" }, "/weather ra", "")
	is_equal([picked.text, picked.at, picked.closes, game.done], ["/weather ra", 11, false, []], "nor is a suggestion lost")
	game.hears = true
	for line: String in SENT:
		game.done = []
		is_equal([ChatTalk.send(line).text, game.done], ["", [SENT[line]]], "'%s' is sent with a connection" % line)
		state.change({ &"whisper_to": {}, &"to_party": false })
	Ui.game = UiGame.new()
