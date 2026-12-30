extends "res://tests/checks.gd"
# Trips from camp to camp, with all that can come in between while an island is made: other trips, leaving, being sent out, a camp that's
# full, a lost connection and a camp that moves to another island. Always the same two thousand evenings. Once it's quiet, the session, the
# ground and the server have to agree on where the player is, and on the fires and tables there.

const EVENINGS := 2000
const STEPS := 14
# After so many frames without anything new, every island is made and everyone has answered
const QUIET := 40
# How long a real island may take, in ms
const PATIENCE := 60_000
const KICKED := { type = "measure", measure = "kick", lifted = false, until = null, note = "Spamming", reason = "spam", by = "Maple" }
const WARNING := { type = "measure", measure = "warn", lifted = false, until = null, note = "Be nice", reason = "spam", by = "Maple" }
const REFUSALS: Array[int] = [Protocol.CLOSE_FULL, Protocol.CLOSE_GONE, Protocol.CLOSE_BLOCKED, Protocol.CLOSE_GUEST]

# What the server knows of a connection: to which camp, and as whom they are there
class FakeLine extends Connection:
	var server: Server
	# "asks" until the server has decided, then "in", "lost" until it's tried again, or "over"
	var state := "asks"
	var join := {}
	var you := ""
	func open() -> void:
		retry_at = 0
		state = "asks"
		join = hello.call(was_welcomed)
	func step() -> void: if retry_at > 0: open()
	func send(_event: Dictionary) -> void: pass
	func ping() -> void: pass
	func is_open() -> bool: return state != "over"
	func closed(code: int, why := "") -> void:
		state = "lost"
		super(code, why)
	func kick() -> void:
		hear(KICKED, 0.0)
		closed(Protocol.CLOSE_KICKED, Connection.BY_MODERATOR)
	func close() -> void:
		super()
		state = "over"

# One that lets the player play at one camp at a time, as it does with accounts, or as many as they like
class Server:
	var lines: Array[FakeLine] = []
	var has_accounts := true
	var sky := CampSky.open_sky(0.0, 0.0, PawRandom.new(1).next)
	var islands := {}
	var lit := {}
	var free := TableRules.empty_table("ticTacToe")
	var count := 0
	# At which camp each was, and who said that they were at one before where they never got to
	var camp_of := {}
	var liars: Array[String] = []
	func that_are(state: String) -> Array[FakeLine]: return lines.filter(func(line: FakeLine) -> bool: return line.state == state)
	func about(code: Variant) -> Dictionary:
		var island: Array = islands.get_or_add(code, ["large", hash(code) % 1000])
		return Camps.EVERYONES_CAMP.merged({ code = code, name = str(code), island = island[0], seed = island[1] }, true)
	# How many tables are on its island
	func tables_at(code: Variant) -> int: return int(about(code).seed) % 4
	# The smaller fires that burn there, until it's another island
	func lit_at(code: Variant) -> Array: return lit.get_or_add(code, [int(about(code).seed) % 3 + 1])
	func let_in(line: FakeLine) -> void:
		if has_accounts: for other in that_are("in"): other.closed(Protocol.CLOSE_ELSEWHERE)
		count += 1
		line.you = "p%d" % count
		camp_of[line.you] = line.join.camp
		if line.join.has("was") and camp_of[line.join.was] != line.join.camp: liars.append("%s at %s" % [line.join.was, line.join.camp])
		line.state = "in"
		var me := {
			id = line.you, number = 1.0, name = "Hazel", look = line.join.look, role = null, emote = null, fishing = null, snack = null,
			pose = { x = 0.0, y = 0.0, z = 0.0, yaw = 0.0, speed = 0.0, grounded = true },
		}
		line.hear({
			type = "welcome", you = line.you, players = [me], tables = range(tables_at(line.join.camp)).map(func(_at: int) -> Dictionary: return free), lit = lit_at(line.join.camp), about = about(line.join.camp), mayChange = false, time = 0.0,
			campTime = sky.time, campWeather = sky.weather, campSeason = sky.season,
		}, 0.0)

class FakeSession extends Session:
	var server := Server.new()
	func new_line(hello: Callable) -> Connection:
		var line := FakeLine.new(hello)
		line.server = server
		server.lines.append(line)
		return line

var random := RandomNumberGenerator.new()
var session: FakeSession
# A frame of the game, which here takes no time at all
signal passed_by
# The island that's really there
var ground := {}
# What was done, for whoever has to find out why it went wrong
var story: PackedStringArray = []

func _make_island(size: String, seed_number: int, is_wanted := Callable()) -> void:
	for i in random.randi_range(1, 6): await passed_by
	if is_wanted.is_valid() and not is_wanted.call(): return
	ground = { size = size, seed = seed_number }

func run() -> void:
	for evening in EVENINGS:
		random.seed = evening
		_spend(evening)
	_is_warned_on_the_way()
	await _on_real_ground()

# A warning that comes while the island of the next camp is made is there to be read once they are there, whichever line it came on, and
# also if they leave instead or lose the line it came on
func _is_warned_on_the_way() -> void:
	for from: String in ["this camp", "the next camp"]: for ending: String in ["arrives", "leaves", "loses the line"]:
		random.seed = 1
		_begin()
		session.join({ code = "CAMP1", name = "" })
		session.server.let_in(session.server.that_are("asks")[0])
		_wait(QUIET)
		session.camp_calls.go({ camp = { code = "CAMP2", name = "" } })
		var lines: Array[FakeLine] = [session.connection, session.next]
		# Whatever comes on the old line is on its way before the server closes that
		session.server.has_accounts = false
		session.server.let_in(session.next)
		is_true(session.is_busy, "still makes the island")
		lines[int(from == "the next camp")].hear(WARNING, 0.0)
		match ending:
			"leaves": session.leave()
			"loses the line": lines[int(from == "the next camp")].closed(-1)
		_wait(QUIET)
		for line in session.server.that_are("asks"): session.server.let_in(line)
		_wait(QUIET)
		var words := session.chat.lines.map(func(line: Dictionary) -> String: return "".join(line.parts.map(func(part: Dictionary) -> String: return part.text)))
		is_equal(words.count(ModerationCalls.describe_event(WARNING)), 1, "a warning from %s is read by someone who %s: %s" % [from, ending, words])
		session.free()

func _wait(frames: int) -> void:
	for i in frames:
		session.step()
		passed_by.emit()

func _begin() -> void:
	story = []
	session = FakeSession.new(Storage.new("user://test-trips"), "http://127.0.0.1:1")
	session.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(session)
	session.update({ my_name = "Hazel" })
	session.server.has_accounts = random.randf() < 0.7
	session.make_island = _make_island
	ground = session.island

func _spend(evening: int) -> void:
	_begin()
	for step in STEPS:
		_do_something()
		_is_possible(evening)
		_wait(random.randi_range(0, 3))
	for i in QUIET:
		for line in session.server.that_are("asks"): session.server.let_in(line)
		_wait(1)
	_agree(evening)
	session.free()

func _do_something() -> void:
	var server := session.server
	var to := {} if random.randf() < 0.3 else { code = "CAMP%d" % random.randi_range(1, 3), name = "" }
	var asking := server.that_are("asks")
	var within := server.that_are("in")
	match random.randi_range(0, 10):
		0, 1:
			story.append("go to %s" % to.get("code"))
			session.camp_calls.go({ camp = { code = to.get("code"), name = "" } })
		2:
			story.append("follow to %s" % to.get("code"))
			session.follow({ name = "Fern", look = session.look, camp = { code = to.get("code"), name = "" } }, session.is_in_menu())
		3, 4, 5: if asking:
			story.append("let in to %s" % asking[0].join.camp)
			server.let_in(asking[0])
		6: if asking:
			story.append("refuse %s" % asking[-1].join.camp)
			asking[-1].closed(REFUSALS[random.randi() % REFUSALS.size()])
		7: if within:
			story.append("send out of %s" % within[-1].join.camp)
			var is_heard := Session.is_line(session.connection, within[-1].get_instance_id())
			within[-1].kick()
			if is_heard and session.phase == "menu": is_equal(session.error, ModerationCalls.describe_event(KICKED), "says why: " + ", ".join(story))
		8: if within:
			var is_for_good := random.randf() < 0.3
			story.append("lose %s%s" % [within[-1].join.camp, " for good" if is_for_good else ""])
			if is_for_good: within[-1].tries = Connection.RETRIES.size()
			within[-1].closed(-1)
		9: if within:
			var code: Variant = within[-1].join.camp
			story.append("move %s to another island" % code)
			server.islands[code] = ["small", random.randi_range(1, 1000)]
			server.lit[code] = []
			within[-1].hear({ type = "about", about = server.about(code) }, 0.0)
			for table in server.tables_at(code): within[-1].hear({ type = "table", table = float(table), state = server.free }, 0.0)
		10:
			if random.randf() < 0.5 and not session.is_in_menu():
				story.append("come again")
				session.come_again()
			else:
				story.append("leave")
				session.leave()

# What has to be true at any time
func _is_possible(evening: int) -> void:
	var about := "evening %d, %s" % [evening, ", ".join(story)]
	is_true(session.phase == "menu" or session.connection != null, "has a line to the camp: " + about)
	is_true(not session.is_moving or session.next != null, "is on the way over a line: " + about)
	is_equal(session.phase in ["playing", "reconnecting"], not session.camp.is_empty(), "at a camp and knows it: " + about)

# What has to be true once it's quiet
func _agree(evening: int) -> void:
	var about := "evening %d, %s" % [evening, ", ".join(story)]
	var within := session.server.that_are("in").filter(func(line: FakeLine) -> bool: return Session.is_line(session.connection, line.get_instance_id()))
	is_equal(session.island, ground, "stands on the island it believes: " + about)
	is_equal([session.next, session.is_moving, session.is_busy, session.waiting.size()], [null, false, false, 0], "all trips are over: " + about)
	is_true(session.phase in ["menu", "playing"], "is somewhere: " + about)
	is_equal(session.server.liars, [], "says they are back only where they were: " + about)
	is_equal(session.server.that_are("in").size(), int(session.phase == "playing"), "the server has them at as many camps: " + about)
	if session.phase != "playing": return
	is_equal(within.size(), 1, "plays at the camp that the server has them at: " + about)
	if not within: return
	is_equal([session.camp.about.code, session.you], [within[0].join.camp, within[0].you], "the same camp, as the same one: " + about)
	is_equal({ size = session.camp.about.island, seed = session.camp.about.seed }, ground, "on its island: " + about)
	is_equal([session.tables.size(), session.lit.keys()], [session.server.tables_at(within[0].join.camp), session.server.lit_at(within[0].join.camp)], "with its tables and fires: " + about)
	is_equal(session.camp.about.seed, session.server.about(within[0].join.camp).seed, "as the server has it: " + about)

# The same with the real world: an invitation that comes while the game still loads, and a trip that nobody wants anymore once its
# island is made
func _on_real_ground() -> void:
	Settings.change({ &"distance": Settings.usual[&"distance"] })
	Ui.game = UiGame.new()
	session = FakeSession.new(Storage.new("user://test-trips-real"), "http://127.0.0.1:1")
	root.add_child(session)
	session.update({ my_name = "Hazel", island = { size = "small", seed = 7 } })
	session.server.islands = { FIRST = ["small", 11], NEXT = ["small", 12] }
	var world := World.new(session)
	root.add_child(world)
	session.make_first_island()
	await process_frame
	is_true(world.scene == null, "the first island takes a while")
	session.camp_calls.go({ camp = { code = "FIRST", name = "" } })
	session.server.let_in(session.server.lines[0])
	await _until(func() -> bool: return session.phase == "playing", "gets there")
	is_equal([world.player.is_playing, Here.land.seed, session.island.seed], [true, 11, 11], "and can play there, on its island")
	_is_so_far_away(world, MenuView.play_distance(), "as far away as usual")
	world.orbit.zoom(1.5)
	var chosen := world.orbit.distance
	for way: String in ["leaves", "is sent out"]:
		session.camp_calls.go({ camp = { code = "NEXT", name = "" } })
		if session.server.that_are("asks"): session.server.let_in(session.server.that_are("asks")[0])
		for i in 3: await process_frame
		if way == "leaves": session.leave()
		else: session.server.that_are("in")[-1].kick()
		await _until(func() -> bool: return not session.is_busy, "it's over: " + way)
		await process_frame
		is_equal([session.phase, world.player.is_playing], ["menu", false], "is in the menu: " + way)
		is_equal([Here.land.seed, session.island.seed, world.scene.land.seed], [11, 11, 11], "still on the island of before: " + way)
		is_equal(world.find_children("*", "IslandScene", false, false).size(), 1, "and nothing is left of the other one: " + way)
	# Next to a menu it's about how large the character is there
	world.orbit.zoom(0.8)
	session.camp_calls.go({ camp = { code = "FIRST", name = "" } })
	session.server.let_in(session.server.that_are("asks")[0])
	await _until(func() -> bool: return session.phase == "playing", "gets there again")
	_is_so_far_away(world, chosen, "as far away as they zoomed before")
	is_near(Settings.read(JSON.parse_string(JSON.stringify(Settings.the.values)))[&"distance"] / 10.0, chosen, "also after a restart", 0.051)
	await _until(func() -> bool: return world.scene.is_grown, "its plants are up")
	Settings.change({ &"distance": Settings.usual[&"distance"] })
	Settings.keep_now()
	world.free()
	session.free()

func _is_so_far_away(world: World, wanted: float, what: String) -> void: is_near(world.orbit.distance, wanted, "the camera is " + what, 0.051)

func _until(is_so: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < PATIENCE: await process_frame
	is_true(is_so.call(), what)
