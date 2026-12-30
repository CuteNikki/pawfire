extends "res://tests/checks.gd"
# A connection that goes silent without closing, games that stand still, which isn't the same, and what gets lost with it. The
# server is played by the test itself, and time only goes by when the test says so.

const FRAME := 16.0
# What a step takes of the real time, in microseconds
const REST := 300
const PATIENCE := 10.0
# How long the server can be quiet at most, in ms, and how long it can be busy at least, whatever was last heard from it
const SILENT_FOR := 19_000.0
const BUSY_FOR := 14_000.0
# How long it has to let someone in, in ms
const LETS_IN := 15_000.0
# What's on its way for a moment of the real time takes seconds on the clock of the game, in ms
const LATE := 4000.0

var listener := TCPServer.new()
var peer: WebSocketPeer
var told: Array[Dictionary] = []
# Whether the server answers when it's asked, and what it hasn't answered yet
var answers := true
var owed := 0
# Whether nothing gets to it
var swallows := false
var connection: Connection
var lost := 0
var failures: Array[String] = []
var unheard: Array[String] = []
var heard: Array[String] = []
var time := 0.0

func run() -> void:
	listener.listen(0, "127.0.0.1")
	time = ServerClock.here()

	await come("join")
	await go_on(60_000)
	is_equal([lost, failures], [0, []], "nobody says anything for a minute, but the server answers")
	is_true(asked() > 10 and asked() < 20, "asked now and then, not all the time: %d" % asked())

	told = []
	var since := time
	while time - since < 30_000:
		say({ type = "moves", time = 0, moves = [] })
		await go_on(1000)
	is_equal(asked(), 0, "nothing to ask while something arrives")

	await go_silent()
	await go_on(Connection.ASKS_AFTER - 100)
	await go_on(BUSY_FOR)
	is_equal(lost, 0, "a server that's busy for a while is still there, also if it was quiet before")
	answers = true
	await go_on(5000)
	await go_silent()
	told = []
	await until(func() -> bool: return lost == 1, "but silence is")
	is_true(time - connection.quiet_since < SILENT_FOR + LATE, "right after that")
	answers = true
	await until(func() -> bool: return told.any(func(event: Dictionary) -> bool: return event.type == "join"), "comes back by itself")
	welcome()
	await go_on(20_000)
	is_equal([lost, failures], [1, []], "and stays")

	# A tab that slept, or a computer that did: whatever the server said is only seen a moment later
	await go_silent()
	await go_on(Connection.ASKS_AFTER + 500)
	time += 3_600_000
	await go_on(3000)
	is_equal(lost, 1, "nobody could answer a game that slept")
	answers = true
	await go_on(30_000)
	is_equal(lost, 1, "so it goes on once it hears something")
	# In the background, a browser looks once a second or less
	await go_silent()
	for i in 20: await go_on(1000, 1000)
	is_equal(lost, 1, "nor is anyone cut off who is only seldom looked after")
	answers = true
	await go_on(30_000)

	# Waking up without a connection
	await go_silent()
	time += 3_600_000
	await until(func() -> bool: return lost == 2, "but if it's really gone, that's noticed after waking up")

	# Not even a handshake
	answers = true
	await until(func() -> bool: return connection.is_open(), "back once more")
	welcome()
	await go_on(1000)
	listener.stop()
	var deaf := TCPServer.new()
	deaf.listen(0, "127.0.0.1")
	connection.address = "ws://127.0.0.1:%d/ws" % deaf.get_local_port()
	connection.line.close()
	await until(func() -> bool: return connection.line != null and connection.line.state() == WebSocketPeer.STATE_CONNECTING, "tries where nobody answers the door")
	var tries := connection.tries
	await go_on(LETS_IN + LATE)
	is_equal(connection.tries, tries + 1, "doesn't wait there forever")
	deaf.stop()
	listener.listen(0, "127.0.0.1")

	await come("join", false)
	await go_on(LETS_IN - 2000)
	time += 60_000
	await go_on(1000)
	is_equal(failures, [], "loading for long takes nothing from the time to be let in")
	welcome()
	await go_on(1000)
	is_equal(failures, [], "so they get in")

	# From before there were answers
	answers = false
	await come("menu", false)
	await go_on(60_000)
	is_equal([lost, failures], [0, []], "an older server has nothing to say in the menu, and never answers")
	answers = true
	await come("menu", false)
	await go_on(5000)
	answers = false
	await go_on(SILENT_FOR + LATE)
	is_equal(failures, ["unreachable"], "silence is noticed in the menu as well")

	answers = true
	await come("join")
	await write_while_silent()
	await come("join")
	await hear_the_last_word()
	connection.close()
	ServerClock.film = NAN
	spread_out()
	Line.wait_for_closed()

func texts() -> Array: return told.filter(func(event: Dictionary) -> bool: return event.type == "chat").map(func(event: Dictionary) -> String: return event.text)
func write(text: String) -> void: connection.send({ type = "chat", text = text })

func write_while_silent() -> void:
	is_true(connection.is_heard(), "the server listens")
	write("Hello")
	await until(func() -> bool: return texts() == ["Hello"], "and hears it")
	await go_on(2000)
	await go_silent()
	told = []
	swallows = true
	write("Anyone?")
	connection.send({ type = "emote", emote = "wave" })
	# What was on its way already doesn't say that they got it
	say({ type = "moves", time = 0, moves = [] })
	await go_on(1000)
	is_equal(unheard, [], "nobody knows yet")
	await until(func() -> bool: return lost == 1, "it's silent")
	is_equal(unheard, ["Anyone?"], "it says what may be lost, and nothing else")
	is_equal(connection.is_heard(), false, "nobody listens after losing the connection")
	write("Hey")
	is_equal(unheard, ["Anyone?", "Hey"], "nor does this get anywhere")
	swallows = false
	answers = true
	await until(func() -> bool: return connection.is_open() and told.any(func(event: Dictionary) -> bool: return event.type == "join"), "comes back")
	is_equal(connection.is_heard(), false, "nor before they are let in again")
	welcome()
	await until(func() -> bool: return connection.is_heard(), "let in")
	await go_on(2000)
	is_equal(told.filter(func(event: Dictionary) -> bool: return event.type != "join" and event.type != "ping"), [], "nothing is said once more, as the server may have got it")
	write("Back")
	await go_on(2000)
	connection.line.close()
	await until(func() -> bool: return lost == 2, "lost again")
	is_equal(unheard, ["Anyone?", "Hey"], "what was answered did arrive")

	# Whoever leaves in between, or is sent out
	for code: int in [0, Protocol.CLOSE_AGAIN, Protocol.CLOSE_FULL]:
		await come("join")
		await go_silent()
		write("Bye")
		if code: connection.closed(code)
		else: connection.close()
		is_equal(unheard, ["Bye"], "nor does it vanish with %d" % code)
		answers = true
	# A server from before there were answers can't say what it got
	await come("join", false)
	answers = false
	welcome()
	await go_on(1000)
	write("Hello")
	await go_on(1000)
	connection.close()
	is_equal(unheard, [], "so nothing is said about that")
	answers = true

func hear_the_last_word() -> void:
	for measure: String in ["warn", "chat", "voice", "game", "kick"]:
		if measure in ["game", "kick"]: await come("join")
		say({ type = "measure", measure = measure, reason = "spam", note = "", until = null, lifted = false })
		await go_on(2000)
		var ends: String = { game = "banned", kick = Connection.SENT_OUT }.get(measure, "")
		is_equal([failures, connection.line == null, heard[-1]], [[ends] if ends else [], ends != "", "measure"], "%s, with the server still holding on" % measure)
	await come("join")
	say({ type = "measure", measure = "game", reason = "spam", note = "", until = null, lifted = true })
	await go_on(1000)
	is_equal(failures, [], "a ban that's over ends nothing")

# Everyone loses the connection at once when the server starts anew
func spread_out() -> void:
	var waits: Array[float] = []
	for i in 40:
		var one := Connection.new(func(_again: bool) -> Dictionary: return {}, "ws://127.0.0.1:%d/ws" % listener.get_local_port())
		one.was_welcomed = true
		one.line.close()
		one.closed(-1)
		waits.append(one.retry_at - ServerClock.here())
	is_true(waits.max() - waits.min() > 250, "but they don't all come back in the same moment: %s to %s ms" % [waits.min(), waits.max()])
	is_true(waits.min() >= 240 and waits.max() <= 760, "nor much sooner or later")

func asked() -> int: return told.filter(func(event: Dictionary) -> bool: return event.type == "ping").size()

func come(type: String, is_let_in := true) -> void:
	if connection: connection.close()
	peer = null
	told = []
	failures = []
	unheard = []
	lost = 0
	connection = Connection.new(func(_again: bool) -> Dictionary: return { type = type, name = "Mochi", look = Looks.older_look(Looks.random_look(PawRandom.new(7).next)) }, "ws://127.0.0.1:%d/ws" % listener.get_local_port())
	connection.lost.connect(func() -> void: lost += 1)
	connection.heard.connect(func(event: Dictionary, _arrived: float) -> void: heard.append(event.type))
	connection.unheard.connect(func(event: Dictionary) -> void: unheard.append(event.text))
	connection.failed.connect(func(reason: String) -> void: failures.append(reason))
	await until(func() -> bool: return connection.has_greeted and not told.is_empty(), "greeted as " + type)
	if is_let_in:
		welcome()
		await go_on(500)

func say(event: Dictionary) -> void: peer.send_text(JSON.stringify(event))
func welcome() -> void: say({ type = "welcome", players = [] })

# Right after an answer
func go_silent() -> void:
	await until(func() -> bool: return time - connection.quiet_since > Connection.ASKS_AFTER, "it's quiet")
	await until(func() -> bool: return time - connection.quiet_since < FRAME, "until it answers")
	answers = false

# What the server does, which takes no time on the clock of the game
func serve() -> void:
	if listener.is_connection_available():
		peer = WebSocketPeer.new()
		peer.accept_stream(listener.take_connection())
		owed = 0
	if not peer: return
	peer.poll()
	while peer.get_available_packet_count() > 0:
		var event: Dictionary = JSON.parse_string(peer.get_packet().get_string_from_utf8())
		if swallows: continue
		told.append(event)
		if event.type == "ping": owed += 1
		# Whoever writes something gets it as well
		if event.type == "chat": say(event)
	if not answers or peer.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	for i in owed: say({ type = "pong" })
	owed = 0

func step(long := FRAME) -> void:
	time += long
	ServerClock.film = time
	connection.step()
	serve()

# Lets that much time go by for the game, in ms
func go_on(lasts: float, long := FRAME) -> void:
	var ends := time + lasts
	var began := Time.get_ticks_msec()
	while time < ends:
		if Time.get_ticks_msec() - began > PATIENCE * 1000:
			is_true(false, "%s ms take forever" % lasts)
			break
		step(long)
		# The thread of the line needs a moment of the real time for what goes back and forth
		OS.delay_usec(REST if long == FRAME else 5000)
	await process_frame

func until(is_so: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < PATIENCE * 1000:
		step()
		OS.delay_usec(REST)
	await process_frame
	is_true(is_so.call(), what)
