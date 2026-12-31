extends "res://tests/checks.gd"
# Answers that come late, or only after nobody answered at first: such as after a computer woke up before its Wi-Fi did

const PERSON := { name = "Ember" }
const PIXELS := 8
# How long each wait may take, in ms
const PATIENCE := 10_000

class FakeApi extends Api:
	var is_up := false
	func ask(_method: String, path: String, _body: Variant = null, _more: Dictionary = {}) -> Dictionary:
		await get_tree().process_frame
		if not is_up or path != Accounts.ADDRESS: return { status = UNREACHED, bytes = PackedByteArray(), body = null }
		var body := { status = "signed-in", id = "x", revision = 1.0, save = null, person = PERSON, connected = { discord = true, steam = false }, role = "developer", privacy = Privacy.DEFAULT_PRIVACY }
		return { status = HTTPClient.RESPONSE_OK, bytes = PackedByteArray(), body = body }

class FakeLine extends Connection:
	func open() -> void: retry_at = 0
	func step() -> void: pass
	func send(_event: Dictionary) -> void: pass
	func is_open() -> bool: return true

class CountingSession extends Session:
	var trips := 0
	func new_line(hello: Callable) -> Connection:
		trips += 1
		return FakeLine.new(hello)

class SlowGame extends UiGame:
	signal answered
	func take_measure(_target: Dictionary, _called: String, _asked: Dictionary, _look: Variant = null) -> bool:
		await answered
		return true

func run() -> void:
	await _knows_the_account()
	await _comes_as_the_account()
	await _leaves_the_next_question()
	await _gets_the_picture()

func _new_session(called: String) -> CountingSession:
	var folder := "user://test-late-answers/" + called
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): DirAccess.remove_absolute(folder.path_join(file))
	var session := CountingSession.new(Storage.new(folder), "http://127.0.0.1:1")
	var api := FakeApi.new(session.storage, session.api.origin)
	session.add_child(api)
	session.api = api
	root.add_child(session)
	session.update({ my_name = "Hazel" })
	return session

# Once the time to try again has come
func _try_again(session: Session) -> void:
	(session.api as FakeApi).is_up = true
	is_true(session.accounts.ask_at > 0, "asks again")
	session.accounts.ask_at = minf(session.accounts.ask_at, 1.0)
	for i in 5: await process_frame

func _knows_the_account() -> void:
	var session := _new_session("signed-in")
	var guest := session.storage.read_guest()
	session.accounts.change({ id = "x", revision = 1.0, base = guest, mine = guest })
	await session.accounts.check()
	is_equal([session.account, session.person], ["signed-in", {}], "signed in, but nobody says as whom")
	await _try_again(session)
	is_equal([session.person, session.account_role, session.connected.get("discord")], [PERSON, "developer", true], "knows it once the server answers")
	session.free()

func _comes_as_the_account() -> void:
	var session := _new_session("guest")
	session.update({ account = "guest" })
	session.join({})
	session.phase = "playing"
	var before := session.trips
	await session.accounts.program.finish()
	is_equal([session.account, session.accounts.program.state()], ["guest", "failed"], "signing in worked, but nobody says so")
	await _try_again(session)
	is_equal([session.account, session.accounts.program.state()], ["signed-in", ""], "and then somebody does")
	is_equal(session.trips - before, 1, "comes to the camp once more, as the account")
	session.free()

# A moderator closes a question whose answer takes long, and asks another one meanwhile
func _leaves_the_next_question() -> void:
	var game := SlowGame.new()
	Ui.game = game
	var ui := GameUi.new()
	root.add_child(ui)
	await process_frame
	var state := UiState.the
	var ask := func(id: String, called: String) -> void: state.change({ &"asking": { about = "measure", id = id, name = called, target = { player = id } } })
	state.change({ &"phase": &"playing" })
	for closes: bool in [false, true]:
		ask.call("a", "Ann")
		for i in 3: await process_frame
		var dialog: AskingDialog = ui.find_children("*", "AskingDialog", true, false)[0]
		dialog._take_measure()
		await process_frame
		if closes:
			dialog.close()
			await process_frame
			ask.call("b", "Bob")
			for i in 3: await process_frame
		game.answered.emit()
		for i in 3: await process_frame
		is_equal(state.asking.get("name", ""), "Bob" if closes else "", "the one about Bob stays, and Ann's closes")
	state.change({ &"asking": {}, &"phase": &"menu" })
	ui.free()
	Ui.game = UiGame.new()

# Nobody is there to answer the first time. Whoever shows it hears once it's there.
func _gets_the_picture() -> void:
	var session := _new_session("picture")
	var game := PawfireGame.new(session)
	var door := TCPServer.new()
	door.listen(0, "127.0.0.1")
	var address := "http://127.0.0.1:%d/picture.png" % door.get_local_port()
	var port := door.get_local_port()
	door.stop()
	var told := [0, 0]
	var first := func() -> void:
		told[0] += 1
		game.picture_at(address, Callable())
	var second := func() -> void: told[1] += 1
	is_equal([game.picture_at(address, first), game.picture_at(address, second)], [null, null], "not there yet")
	Engine.time_scale = 100.0
	await _until(func() -> bool: return told == [1, 1], "both hear that it can be asked for again")
	Engine.time_scale = 1.0
	is_equal(door.listen(port, "127.0.0.1"), OK, "somebody is there now")
	var image := Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_RGBA8)
	var bytes := image.save_png_to_buffer()
	_answer(door, "HTTP/1.1 200 OK\r\nContent-Type: image/png\r\nContent-Length: %d\r\n\r\n" % bytes.size(), bytes)
	Engine.time_scale = 100.0
	await _until(func() -> bool: return game.picture_at(address, Callable()) != null, "and it comes")
	Engine.time_scale = 1.0
	# One that isn't there anymore is asked for once, and nobody waits for it for good
	var gone := address + "?gone"
	game.picture_at(gone, first)
	_answer(door, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n", [])
	await _until(func() -> bool: return not game._waits_for.has(gone), "it's not there")
	is_equal([game.picture_at(gone, second), game._waits_for.has(gone)], [null, false], "nor asked for again")
	door.stop()
	session.free()

func _answer(door: TCPServer, head: String, body: PackedByteArray) -> void:
	while door.is_listening():
		if door.is_connection_available():
			var line := door.take_connection()
			line.put_data(head.to_utf8_buffer() + body)
			_lines.append(line)
		await process_frame

var _lines: Array[StreamPeerTCP] = []

func _until(is_so: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < PATIENCE: await process_frame
	is_true(is_so.call(), what)
