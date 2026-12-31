extends "res://tests/checks.gd"
# After reporting someone, players only hear that they can block them if they can

class MadeUpApi extends Api:
	func ask(_method: String, _path: String, _body: Variant = null, _more: Dictionary = {}) -> Dictionary:
		await get_tree().process_frame
		return { status = HTTPClient.RESPONSE_OK, bytes = PackedByteArray(), body = { result = "done" } }

const THANKS := "Thank you, a game moderator will look at what Cat did"

func run() -> void:
	var session := Session.new(Storage.new("user://test-reported"), "http://127.0.0.1:1")
	root.add_child(session)
	session.api = MadeUpApi.new(session.storage, session.api.origin)
	session.add_child(session.api)
	var look := Looks.known_look({})
	var cat := { id = "f1", name = "Cat", look = look, player = "p2" }
	for one: Array in [
		["with an account", "signed-in", null, [], true],
		["who is blocked already", "signed-in", null, [cat], false],
		["who looks after the game", "signed-in", "moderator", [], false],
		["as a guest, who can't block anyone", "guest", null, [], false],
	]:
		session.account = one[1]
		session.players = { p2 = { name = "Cat", look = look, role = one[2] } }
		session.friends = { friends = [], asking = [], asked = [], blocked = one[3] }
		await session.moderation.report("p2", "Cat", "spam", "")
		is_equal("".join(session.chat.lines[-1].parts.map(func(part: Dictionary) -> String: return part.text)), THANKS + (". You can also block them" if one[4] else ""), one[0])
	session.queue_free()
	await process_frame
