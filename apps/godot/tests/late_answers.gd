extends "res://tests/checks.gd"
# Answers that come late, or only after nobody answered at first: such as after a computer woke up before its Wi-Fi did

const PERSON := { name = "Ember" }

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
