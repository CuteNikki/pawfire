extends "res://tests/checks.gd"
# Someone who looks after the game goes to a camp where nobody sees them. It never becomes the camp that they go to next, where everyone
# would see them come: not from the menu, not after a restart or a lost connection, and not when they are signed out.

const OWN := { code = "HWNT22", name = "Own" }
const PRIVATE := { code = "PRVT22", name = "Private" }

class FakeLine extends Connection:
	var join := {}
	func open() -> void:
		retry_at = 0
		join = hello.call(was_welcomed)
	func step() -> void: if retry_at > 0: open()
	func send(_event: Dictionary) -> void: pass
	func ping() -> void: pass
	func is_open() -> bool: return true

class FakeSession extends Session:
	func new_line(hello: Callable) -> Connection: return FakeLine.new(hello)

const FOLDER := "user://test-unseen"
var session: FakeSession
var sky := CampSky.open_sky(0.0, 0.0, PawRandom.new(1).next)

func run() -> void:
	for ending: String in ["leaves", "restarts", "loses the connection", "follows the party", "is signed out", "is no moderator anymore", "finds it gone"]: _visit(ending)
	_begin()
	_look_into(PRIVATE)
	session.connection.hear({ type = "ghost", hidden = false, flying = false }, 0.0)
	is_equal([session.target, session.camp_calls.read_target()], [PRIVATE, PRIVATE], "unless they show themselves there")
	session.free()
	_asks_nobody()

# Whoever would hear of it would know that someone is there
func _asks_nobody() -> void:
	_begin()
	_look_into(PRIVATE)
	session.update({ account = "signed-in" })
	Ui.game = UiGame.new()
	UiState.the.change({ &"players": { "me": { role = "developer" }, "p2": { role = null } }, &"you": "me", &"account": "signed-in" })
	for hidden: bool in [true, false]:
		UiState.the.change({ &"ghost": { hidden = hidden, flying = false } })
		var player: Array = Wheels.interactions("p2", false, false).filter(func(one: Dictionary) -> bool: return one.label == "Player")[0].slices
		is_equal(["friend", "party"].map(func(id: String) -> bool: return player.filter(func(one: Dictionary) -> bool: return one.id == id)[0].is_off), [hidden, hidden], "can't be picked while nobody sees them: %s" % hidden)
	for way: Callable in [session.friend_calls.ask.bind("p2", "Hazel"), session.party_calls.invite.bind("p2", "Hazel"), session.party_calls.join_party_of.bind("p2", "Hazel"), session.bring.bind("p2")]:
		way.call()
		var line: Dictionary = session.chat.lines[-1]
		var words := "".join(line.parts.map(func(part: Dictionary) -> String: return part.text))
		is_true(words.ends_with(" while nobody can see you"), "says why not: " + words)
		session.chat.clear()
		session.chat.add_line("", "")
	session.free()

func _visit(ending: String) -> void:
	_begin()
	_look_into(PRIVATE)
	session.connection.hear({ type = "about", about = _about(PRIVATE).merged({ name = "Renamed" }, true) }, 0.0)
	_is_unchanged("while they are there")
	match ending:
		"leaves":
			session.leave()
			is_equal(session.ghost.hidden, false, "back in the menu")
		"restarts":
			session.free()
			_start()
			session.camp_calls.set_target(session.camp_calls.read_target())
		"loses the connection":
			session.connection.closed(-1)
			_let_in(session.connection, "developer")
			is_equal([session.camp.about.code, session.connection.join.get("hidden")], [PRIVATE.code, true], "and is back there, unseen")
		"follows the party":
			session.follow({ name = "Fern", look = session.look, camp = { code = "PRTY22", name = "Party" } })
			_let_in(session.next, "developer")
			is_equal([session.camp.about.code, session.ghost.hidden], ["PRTY22", true], "at the other camp, unseen")
		"is signed out":
			session.accounts._be_guest()
			is_equal([session.next.join.camp, session.next.join.has("hidden")], [OWN.code, false], "goes back to where everyone knew them")
		"is no moderator anymore":
			session.connection.closed(-1)
			_let_in(session.connection, null)
			is_equal(session.ghost.hidden, false, "and knows that everyone sees them")
			session.free()
			return
		"finds it gone":
			session.connection.closed(Protocol.CLOSE_GONE)
			is_equal(session.phase, "menu", "nowhere to be")
	_is_unchanged(ending)
	session.free()

func _start() -> void:
	session = FakeSession.new(Storage.new(FOLDER), "http://127.0.0.1:1")
	session.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(session)
	session.update({ my_name = "Ember" })

func _begin() -> void:
	_start()
	session.join(OWN)
	_let_in(session.connection, "developer")
	_is_unchanged("at first")

# What the server does for "Join unseen"
func _look_into(camp: Dictionary) -> void:
	session.connection.hear({ type = "ghost", hidden = true, flying = false }, 0.0)
	session.connection.hear({ type = "follow", name = "Hazel", look = session.look, camp = camp }, 0.0)
	_let_in(session.next, "developer")
	is_equal([session.camp.about.code, session.ghost.hidden], [camp.code, true], "is there, unseen")

func _is_unchanged(what: String) -> void: is_equal([session.target, session.camp_calls.read_target()], [OWN, OWN], "the next camp is the own one: " + what)

func _about(camp: Dictionary) -> Dictionary: return Camps.EVERYONES_CAMP.merged(camp, true)

func _let_in(line: FakeLine, role: Variant) -> void:
	if line.retry_at > 0: line.step()
	var me := {
		id = "me", number = 1.0, name = "Ember", look = session.look, role = role, emote = null, fishing = null, snack = null,
		pose = { x = 0.0, y = 0.0, z = 0.0, yaw = 0.0, speed = 0.0, grounded = true },
	}
	var to: String = line.join.camp
	line.hear({
		type = "welcome", you = "me", players = [me], tables = [], lit = [], about = _about([OWN, PRIVATE, { code = to, name = to }].filter(func(camp: Dictionary) -> bool: return camp.code == to)[0]), mayChange = false, time = 0.0,
		campTime = sky.time, campWeather = sky.weather, campSeason = sky.season,
	}, 0.0)
