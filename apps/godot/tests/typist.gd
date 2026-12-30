extends RefCounted
# Types a line for one of several players in a test. There's only one interface in a game, so they get their own for as long as that takes.

# There's no world in these tests
class WithoutWorld:
	extends PawfireGame
	func respawn() -> void: session.respawn()

static func send(session: Session, line: String) -> Dictionary:
	var usual := UiState.the
	var game := Ui.game
	var talk := { wrote = ChatTalk.wrote, picked = ChatTalk.picked, begun_in = ChatTalk.begun_in, answers = ChatTalk.answers, is_cut_off = ChatTalk.is_cut_off }
	UiState.the = UiState.new()
	Ui.game = WithoutWorld.new(session)
	for part: String in talk: ChatTalk[part] = { to = {}, is_party = false } if part == "picked" else {} if part == "wrote" else false if part == "is_cut_off" else null
	var _bridge := SessionBridge.new(session)
	ChatTalk.keep_up(&"last_whisper")
	var left := ChatTalk.send(line)
	UiState.the = usual
	Ui.game = game
	for part: String in talk: ChatTalk[part] = talk[part]
	return left
