extends "res://tests/checks.gd"
# The server ends the connection because of the account while the player is still on the way to a camp: before it says that they are
# signed out, a while after that, or never. The server is played by the test itself.

const FOLDER := "user://test-sent-back"
const PATIENCE := 5.0
# Longer than a server waits before it closes, and than the first tries to come back take, in seconds
const LATE := 1.0
const WATCHES := 2.0

# A server's answers about the account. `ends` is what it does before it says that they are signed out.
class MadeUpApi extends Api:
	var is_signed_in := true
	var ends := Callable()
	func ask(method: String, path: String, _body: Variant = null, _more: Dictionary = {}) -> Dictionary:
		await get_tree().process_frame
		if method == "POST" and path == Accounts.SIGN_OUT:
			is_signed_in = false
			if ends.is_valid(): await ends.call()
			return said({})
		if path != Accounts.ADDRESS: return said({}, HTTPClient.RESPONSE_NOT_FOUND)
		if method == "PUT": return said({ revision = 2 })
		return said({ status = "signed-in", id = "one", person = null, connected = {}, revision = 1, save = null } if is_signed_in else { status = "guest" })
	static func said(words: Dictionary, status := HTTPClient.RESPONSE_OK) -> Dictionary: return { status = status, bytes = PackedByteArray(), body = words }

var listener := TCPServer.new()
var peers: Array[WebSocketPeer] = []
# Who of them wanted to a camp, one after the other, and by which name
var joined: Dictionary[WebSocketPeer, String] = {}

func run() -> void:
	listener.listen(0, "127.0.0.1")
	for called: String in ["", "Eve"]: for closes: String in ["before the answer", "a second later", "never"]: await sign_out_on_the_way(called, closes)
	await come_again()
	Line.wait_for_closed()

func sign_out_on_the_way(called: String, closes: String) -> void:
	var what := "%s, the server closes %s" % [called if called else "nobody yet", closes]
	var folder := FOLDER.path_join(what.validate_filename())
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): DirAccess.remove_absolute(folder.path_join(file))
	var session := Session.new(Storage.new(folder), "http://127.0.0.1:%d" % listener.get_local_port())
	var api := MadeUpApi.new(session.storage, session.api.origin)
	session.add_child(api)
	session.api = api
	root.add_child(session)
	session.update({ my_name = called })
	await session.accounts.check()
	session.update({ my_name = "Evelyn" })
	joined.clear()
	session.join({})
	await until(func() -> bool: return joined.size() == 1, "on the way: " + what)
	var first: WebSocketPeer = joined.keys()[0]
	var given_up := session.connection
	var phases := []
	session.changed.connect(func(part: StringName) -> void: if part == &"phase": phases.append(session.phase))
	if closes == "before the answer": api.ends = func() -> void:
		first.close(Protocol.CLOSE_AGAIN, "They signed out")
		await until(func() -> bool: return given_up.line == null, "it's closed: " + what)
	is_equal(await session.accounts.sign_out(), true, "signs out: " + what)
	is_equal([given_up.line, given_up.retry_at, given_up.patience_ends_at, given_up == session.connection], [null, 0.0, 0.0, false], "the first try is given up: " + what)
	if closes == "a second later":
		await wait(LATE)
		first.close(Protocol.CLOSE_AGAIN, "They signed out")
	await wait(WATCHES)
	is_equal([session.account, session.error, session.my_name], ["guest", "", called], "a guest, and nothing went wrong: " + what)
	is_equal([session.phase, phases], ["joining", []] if called else ["menu", ["menu"]], "goes on as one, or to the menu: " + what)
	is_equal(joined.values(), ["Evelyn", "Eve"] if called else ["Evelyn"], "by that name: " + what)
	session.queue_free()

# Those who aren't in yet come again as well, but not forever
func come_again() -> void:
	joined.clear()
	var connection := Connection.new(func(_again: bool) -> Dictionary: return { type = "join", name = "Mochi", look = Looks.random_look(PawRandom.new(7).next) }, "ws://127.0.0.1:%d/ws" % listener.get_local_port())
	var news := []
	connection.lost.connect(func() -> void: news.append("lost"))
	connection.sent_back.connect(func() -> void: news.append("sent back"))
	connection.failed.connect(func(reason: String) -> void: news.append(reason))
	var steps := func(is_so: Callable) -> bool:
		connection.step()
		return is_so.call()
	await until(steps.bind(func() -> bool: return joined.size() == 1), "on the way")
	joined.keys()[-1].close(Protocol.CLOSE_AGAIN, "Their account has changed")
	await until(steps.bind(func() -> bool: return joined.size() == 2), "comes again")
	is_equal(news, ["sent back"], "which isn't the end, and nothing that they had is lost")
	connection.tries = Connection.RETRIES.size()
	joined.keys()[-1].close(Protocol.CLOSE_AGAIN, "Their account has changed")
	await until(steps.bind(func() -> bool: return news.size() == 3), "until it was too often")
	is_equal([news, connection.line, connection.retry_at], [["sent back", "sent back", "unreachable"], null, 0.0], "and says so")

func step() -> void:
	while listener.is_connection_available():
		var peer := WebSocketPeer.new()
		peer.accept_stream(listener.take_connection())
		peers.append(peer)
	for peer in peers:
		peer.poll()
		while peer.get_available_packet_count() > 0:
			var event: Dictionary = JSON.parse_string(peer.get_packet().get_string_from_utf8())
			if event.type == "join": joined[peer] = event.name
	await process_frame

func wait(seconds: float) -> void:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < seconds * 1000: await step()

func until(is_so: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < PATIENCE * 1000: await step()
	is_true(is_so.call(), what)
