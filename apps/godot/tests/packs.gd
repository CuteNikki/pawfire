extends "res://tests/checks.gd"
# What browsers get first, and what later: that nothing is in both or in neither, that a pack comes in the end however the line is, and
# that the whole game goes on without them, without asking for anything in them, until they are there.

const PRESETS := "res://export_presets.cfg"
const PUBLISHED := "Web"
# What tools play with: the same, but with the tests
const TRIED := "Web with tests, later packs"
# Time goes by so many times faster, for nobody to wait for patience
const HURRIES := 20.0
# After how many pictures something should have happened, and how many it's looked at that it doesn't
const PATIENCE := 4000
const LOOKS := 40
const PLAYERS := 12
# Nobody listens there
const NOWHERE := "http://127.0.0.1:9"

# Hands out a pack, but each time in another way: "missing", "stalls", "slow" or "whole"
class Server:
	extends RefCounted
	# How much of it comes before nothing does, and how much each time from a slow one, a little within the game's patience
	const PIECE := 200
	const EVERY := Later.STALLS * 0.6
	var pack: PackedByteArray
	var ways: Array[StringName] = []
	var asked := 0
	var _tcp := TCPServer.new()
	# { peer, way, sent, next } for everyone who asked
	var _lines: Array[Dictionary] = []
	var _time := 0.0

	func open() -> String:
		_tcp.listen(0, "127.0.0.1")
		return "http://127.0.0.1:%d/" % _tcp.get_local_port()

	func close() -> void:
		_lines.clear()
		_tcp.stop()

	func step(seconds: float) -> void:
		_time += seconds
		while _tcp.is_connection_available(): _lines.append({ peer = _tcp.take_connection(), way = &"", sent = 0, next = 0.0 })
		for line in _lines: _answer(line)

	func _answer(line: Dictionary) -> void:
		var peer: StreamPeerTCP = line.peer
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED: return
		if not line.way:
			if not peer.get_available_bytes(): return
			peer.get_data(peer.get_available_bytes())
			asked += 1
			line.way = ways.pop_front() if ways else &"whole"
			var says := "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n" if line.way == &"missing" else "HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n" % pack.size()
			peer.put_data(says.to_utf8_buffer())
		if line.way == &"missing" or line.sent >= pack.size() or _time < line.next or (line.way == &"stalls" and line.sent): return
		var part := pack.slice(line.sent) if line.way == &"whole" else pack.slice(line.sent, line.sent + PIECE)
		peer.put_data(part)
		line.sent += part.size()
		line.next = _time + EVERY

# What tools/shaders/baked.gd makes for exporting programs
const FOR_PROGRAMS := "made/baked/*"

func run() -> void:
	_look_at_presets()
	Engine.time_scale = HURRIES
	await _bring_them()
	await _play_without()
	Engine.time_scale = 1.0

func _look_at_presets() -> void:
	var presets := ConfigFile.new()
	is_equal(presets.load(PRESETS), OK, "the presets can be read")
	var filters := {}
	for section in presets.get_sections(): if presets.has_section_key(section, "name"): filters[presets.get_value(section, "name")] = str(presets.get_value(section, "exclude_filter")).split(",")
	var left_out: PackedStringArray = filters[PUBLISHED]
	is_true("tests/*" in left_out, "nobody has to load the tests")
	is_equal(Array(filters.get(TRIED, [])), Array(left_out).filter(func(one: String) -> bool: return one != "tests/*"), "what tools try is what browsers get")
	for pack in Later.PACKS:
		is_true(Later.files(pack).size() > 0, "%s has something in it" % pack)
		for path in Later.files(pack):
			is_true(ResourceLoader.exists(path), "%s is there" % path)
			is_true(left_out.has(_filter_of(path)) or left_out.has(_filter_of(path.get_base_dir()) + "/*"), "%s isn't in the first pack too" % path)
	is_true(FOR_PROGRAMS in left_out, "browsers have no use for what Vulkan's shaders are baked from")
	for filter in left_out: if filter.begins_with("made/") and filter != FOR_PROGRAMS: is_true(_is_later(filter), "%s comes later" % filter)

# As in a browser that has nothing yet
static func _forget() -> void:
	Later.has = func(_pack: String) -> bool: return false
	for all: Dictionary in [Later._there, Later._coming, Later._late]: all.clear()

func _until(what: Callable) -> bool:
	for i in PATIENCE:
		if what.call(): return true
		await process_frame
	return false

# Time goes by as it does in the game meanwhile, or what it looks at is over after a few slow frames
func _look(frames: int) -> void:
	Engine.time_scale = 1.0
	for i in frames: await process_frame
	Engine.time_scale = HURRIES

func _bring_them() -> void:
	_forget()
	# Its own, as tests in other copies of the game may be at it too
	var own := DirAccess.create_temp("pawfire-packs")
	Later.folder = own.get_current_dir()
	var to := Later.folder.path_join("test.pck")
	var packer := PCKPacker.new()
	packer.pck_start(to)
	packer.add_file_from_buffer("res://later-test.txt", "there".repeat(400).to_utf8_buffer())
	packer.flush()
	var server := Server.new()
	server.pack = FileAccess.get_file_as_bytes(to)
	DirAccess.remove_absolute(to)
	var address := server.open()
	Later.address_of = func(pack: String) -> String: return address + pack
	var step := func() -> void: server.step(root.get_process_delta_time())
	process_frame.connect(step)

	server.ways = [&"missing", &"stalls", &"whole"]
	var told := []
	Later.when_there(Later.THINGS, func() -> void: told.append("all"))
	var gone := Node.new()
	Later.when_there(Later.THINGS, gone.set_name.bind("told"))
	gone.free()
	is_true(not await Later.arrives(Later.THINGS, 0.5), "nobody waits longer than they want to")
	var pictures := Engine.get_process_frames()
	is_true(not await Later.arrives(Later.THINGS, 5.0) and Engine.get_process_frames() == pictures, "and only once")
	is_true(await _until(func() -> bool: return Later.is_there(Later.THINGS)), "a pack comes after one that was missing and one that stalled")
	await process_frame
	is_equal([server.asked, told], [3, ["all"]], "after three tries, and those who waited hear of it")

	server.ways = [&"slow"]
	Later.arrives(Later.SOUNDS)
	is_true(await _until(func() -> bool: return Later.is_there(Later.SOUNDS)), "a slow line gets there")
	is_equal(server.asked, 4, "at the first try")
	process_frame.disconnect(step)
	server.close()
	Later.address_of = BrowserPage.address_of

# The whole game, in which someone comes to a camp before anything of what comes later is there
func _play_without() -> void:
	_forget()
	# Nobody brings them, until they are there all at once
	for pack in Later.PACKS: Later._coming[pack] = true
	ServerAddress.origin = NOWHERE
	Settings.change({ &"season": &"christmas", &"time": &"noon" }, false)
	var main := Main.new()
	root.add_child(main)
	is_true(await _until(func() -> bool: return main.world.scene != null), "the menu gets its island")
	var session := main.session
	var about := Camps.EVERYONES_CAMP.merged({ island = session.island.size, seed = session.island.seed }, true)
	session.stand_in = Stage.new(PLAYERS, about, Looks.random_look(func() -> float: return 0.3))
	var stage: Stage = session.stand_in
	session.join({})
	await _look(LOOKS / 4)
	is_equal(session.phase, "joining", "whoever comes to a camp waits for what's on its way")
	is_true(await _until(func() -> bool: return session.phase == "playing"), "but not forever")
	is_true(session.waiting.is_empty() and not session.is_busy, "and hears everything that was said meanwhile")
	is_true(not Later.is_there(Later.THINGS), "it's still on its way then")

	# A camp in Halloween's night, seen by someone who has Christmas, with others who have something in their paws
	session.camp = session.camp.merged({ time = session.camp.time.merged({ hour = 0.0, moves = false }, true), season = session.camp.season.merged({ season = "halloween", moves = false }, true) }, true)
	stage.tell({ type = "catch", id = "other-1", catch = { kind = "minnow", size = 20, style = 0 } })
	stage.tell({ type = "catch", id = "other-2", catch = { kind = "boot", size = 30, style = 1 } })
	await _look(LOOKS)
	var decorations := main.world.scene.things.decorations
	var wildlife := main.world.causes.wildlife
	var morsels := func() -> Array: return main.world.find_children("*", "Morsel", true, false) + main.world.find_children("*", "Prize", true, false)
	await _until(func() -> bool: return wildlife._makes_ghosts)
	is_equal([decorations.party, wildlife.ghosts, wildlife._makes_ghosts], [null, null, true], "what needs it isn't there yet, and waits")
	is_true(morsels.call().size() >= 3 and morsels.call().all(func(one: MeshInstance3D) -> bool: return one.mesh == null), "nor what they hold")
	for path in Later.files(Later.THINGS): is_true(not ResourceLoader.has_cached(path), "nobody has asked for %s" % path)

	Later._there[Later.THINGS] = true
	is_true(await _until(func() -> bool: return decorations.is_made() and wildlife.ghosts != null), "decorations and ghosts come once it's there")
	is_true(morsels.call().all(func(one: MeshInstance3D) -> bool: return one.mesh != null and one.material_override != null), "and so does what they hold")
	is_equal(decorations.get_children().filter(func(one: Node) -> bool: return one is Decorations.Party).size(), 1, "each only once")
	session.leave()
	main.queue_free()
	for i in 3: await process_frame

static func _filter_of(path: String) -> String: return path.trim_prefix("res://")

static func _is_later(filter: String) -> bool:
	for pack in Later.PACKS:
		for path in Later.files(pack): if _filter_of(path).match(filter): return true
	return false
