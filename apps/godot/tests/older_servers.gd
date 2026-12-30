extends "res://tests/checks.gd"
# Servers and games of other versions meet: looks with something missing or unknown, and those that never answer. The server is
# played by the test itself.

const PATIENCE := 5.0
const PORT := 0

var listener := TCPServer.new()
var peer: WebSocketPeer
var told: Array[Dictionary] = []
var connection: Connection
var heard: Array[Dictionary] = []
var failures: Array[String] = []
var look: Dictionary

func run() -> void:
	listener.listen(PORT, "127.0.0.1")
	# With colors that they know, as the others are in tests/looks.gd
	look = Looks.older_look(Looks.random_look(PawRandom.new(7).next)).merged({ hat = "tiara", mouth = "fangs", glasses = "stars", clothes = "shirt" }, true)
	var bare := Looks.older_look(look)
	is_equal(bare, look.merged({ hat = "none", mouth = "fang" }, true), "only the hat and the mouth are what older servers don't let in")
	is_equal(Looks.older_look(bare), bare, "and they know the rest")
	for mouth in Looks.MOUTHS: is_true(Looks.older_look(look.merged({ mouth = mouth }, true)).mouth in ["cat", "smile", "fang", "smirk", "tiny", "tongue"], "they know a mouth like " + mouth)
	for brows in Looks.BROWS: is_true(Looks.older_look(look.merged({ brows = brows }, true)).brows in ["none", "dots", "lines"], "and brows like " + brows)
	for lashes in Looks.LASHES: is_true(Looks.older_look(look.merged({ lashes = lashes }, true)).lashes in ["none", "short", "long"], "and lashes like " + lashes)
	for whiskers in Looks.WHISKERS: is_true(Looks.older_look(look.merged({ whiskers = whiskers }, true)).whiskers in ["none", "short", "long", "curly", "droopy", "dots"], "and whiskers like " + whiskers)
	for shape in Looks.EYE_SHAPES: is_true(Looks.older_look(look.merged({ eyeShape = shape }, true)).eyeShape in ["round", "almond", "dreamy", "button", "slit", "sparkly"], "and eyes like " + shape)
	for hat in Looks.HATS: is_true(Looks.older_look(look.merged({ hat = hat }, true)).hat in ["none", "beanie", "straw", "frog", "mushroom", "flowers", "santa"], "and a hat for " + hat)
	for clothes in Looks.CLOTHES: is_true(Looks.older_look(look.merged({ clothes = clothes }, true)).clothes in ["none", "shirt", "sweater", "raincoat", "overalls"], "and clothes for " + clothes)

	await come("join", look)
	is_equal(told.map(func(event: Dictionary) -> Dictionary: return event.look), [look, bare], "the first one who joins counts")
	var before := bare.duplicate()
	for part: String in Looks.LATER: before.erase(part)
	var animal := Animal.new(before)
	is_equal(animal.figure._wanted_key, CharacterShapes.key_of(before.merged(Looks.LATER), 0), "an animal can be drawn without what came later")
	animal.free()
	say({ type = "welcome", players = [{ id = "a", look = before }, { id = "b", look = before.merged({ species = "yak", neck = "tie" }, true) }] })
	await until(func() -> bool: return heard.size() == 1, "it lets them in")
	is_equal(heard[0].players[0].look, before.merged(Looks.LATER), "whoever is there has a whole look")
	is_equal(heard[0].players[1].look, before.merged(Looks.LATER).merged({ species = "cat", neck = "none" }, true), "and one that can be drawn")
	connection.send({ type = "look", look = look })
	await until(func() -> bool: return told.size() == 3, "a new look")
	is_equal(told[-1].look, bare, "without what it doesn't know")
	say({ type = "look", id = "a", look = before })
	say({ type = "party", party = { members = [{ look = before }] }, invites = [], news = { look = null } })
	await until(func() -> bool: return heard.size() == 3, "more news")
	is_equal([heard[1].look, heard[2].party.members[0].look, heard[2].news.look], [before.merged(Looks.LATER), before.merged(Looks.LATER), null], "are whole as well")

	await come("join", bare)
	is_equal(told.size(), 1, "nothing to say twice")
	say({ type = "welcome", players = [{ id = "a", look = bare }] })
	await until(func() -> bool: return heard.size() == 1, "a newer server")
	is_equal(connection.patience_ends_at, 0.0, "nothing left to wait for")
	connection.send({ type = "look", look = look })
	await until(func() -> bool: return told.size() == 2, "a new look")
	is_equal(told[-1].look, look, "with every hat")

	await come("menu", look)
	is_equal(told.map(func(event: Dictionary) -> Dictionary: return event.look), [bare, look], "the last one in the menu counts")
	is_equal(connection.patience_ends_at, 0.0, "which needs no answer")

	await come("join", look)
	is_near(connection.patience_ends_at, ServerClock.here() + Connection.ANSWERS_WITHIN, "how long it waits", 1000)
	is_equal(failures, [], "no answer yet")
	connection.patience_ends_at = 1
	await until(func() -> bool: return failures.size() == 1, "gives up")
	is_equal([failures, connection.line], [["unreachable"], null], "and says so")
	Line.wait_for_closed()

# Connects anew, as what `hello` says
func come(type: String, as_look: Dictionary) -> void:
	if connection: connection.close()
	peer = null
	told = []
	heard = []
	failures = []
	connection = Connection.new(func(_again: bool) -> Dictionary: return { type = type, name = "Mochi", look = as_look }, "ws://127.0.0.1:%d/ws" % listener.get_local_port())
	connection.heard.connect(func(event: Dictionary, _arrived: float) -> void: heard.append(event))
	connection.failed.connect(func(reason: String) -> void: failures.append(reason))
	await until(func() -> bool: return connection.has_greeted and told.size() > 0, "greeted as " + type)
	for i in 10: await step()

func say(event: Dictionary) -> void: peer.send_text(JSON.stringify(event))

func step() -> void:
	connection.step()
	if listener.is_connection_available():
		peer = WebSocketPeer.new()
		peer.accept_stream(listener.take_connection())
	if peer:
		peer.poll()
		while peer.get_available_packet_count() > 0:
			var event: Dictionary = JSON.parse_string(peer.get_packet().get_string_from_utf8())
			# They don't know that either
			if event.type != "ping": told.append(event)
	await process_frame

func until(is_so: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < PATIENCE * 1000: await step()
	is_true(is_so.call(), what)
