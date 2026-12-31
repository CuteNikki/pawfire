extends "res://tests/checks.gd"
# What the benchmark makes of frames, what it says about them, and the camp it plays at, all without a world

func run() -> void:
	sums()
	over_time()
	trace()
	graphs()
	report()
	stage()
	places()
	doing()

func _frame(gap: float, scripts := 2.0, memory := 0.0) -> Dictionary:
	return {
		at = 0.0, gap = gap, scripts = scripts, drawing = 1.0, card = 0.0, parts = { &"sky": 500, &"others": roundi(scripts * 1000) - 500 }, calls = 200.0, triangles = 90000.0,
		shadow_triangles = 30000.0, interface_calls = 10.0, memory = memory * FrameSums.MEGABYTE, nodes = 900.0,
	}

func _frames(gaps: Array) -> Array[Dictionary]:
	var frames: Array[Dictionary] = []
	for gap: float in gaps: frames.append(_frame(gap))
	return frames

func sums() -> void:
	var gaps := []
	for i in 199: gaps.append(10.0)
	var frames := _frames(gaps + [50.0])
	frames[-1].memory = 3 * FrameSums.MEGABYTE
	var found := FrameSums.of(frames, 10.0)
	is_near(found.fps, 1000 / 10.2, "frames a second", 1e-9)
	is_near(found.low, 1000 / 30.0, "the slowest hundredth", 1e-9)
	is_equal([found.middle, found.slowest, found.hitch_count, found.foreign], [10.0, 50.0, 1, 1], "one that stands out, which the game had nothing to do with")
	is_equal(found.away, 50.0, "how long it was away")
	frames[-1].shaders = true
	var made := FrameSums.of(frames, 10.0)
	is_equal([made.hitch_count, made.foreign, made.making, made.away], [1, 0, 1, 0.0], "one that came while the graphics card made new shaders")
	is_equal([BenchmarkReport.cause_of(found.hitches[0]), BenchmarkReport.cause_of(made.hitches[0])], [&"other", &"shaders"], "what either is from")
	is_equal(found.stays, [[1, 0.995], [5, 0.005]], "how long each stays")
	is_equal(found.parts, [["others", 1.5], ["sky", 0.5]], "what the scripts do")
	is_near(found.hitches[0].sent, 3.0, "what came to the graphics card", 1e-9)
	is_near(FrameSums.refresh_of([16.0, 17.0, 17.0, 16.0, 17.0, 90.0, 2.0]), 16.6, "how long a screen shows a picture", 1e-9)
	is_equal(FrameSums.of([], 10.0).fps, 0.0, "nothing at all")

func over_time() -> void:
	var frames := _frames([10.0, 30.0, 10.0, 10.0])
	for i in 4: frames[i].at = [0.0, 10.0, 40.0, 50.0][i]
	is_equal(Array(FrameSums.over_time(frames, 6)), [10.0, 30.0, 30.0, 30.0, 10.0, 10.0], "a long frame is there for as long as it took")
	is_equal(Array(FrameSums.over_time(frames, 1)), [30.0], "the slowest of several in one part, not the last")
	is_equal(FrameSums.over_time([], 6).size(), 0, "nothing at all")
	is_equal(BenchmarkReport._fewer(PackedFloat32Array([1, 5, 2, 3, 4]), 3), [5.0, 3.0, 4.0], "the most of a few of them")

func trace() -> void:
	var all := BenchmarkTrace.new()
	for i in 60: all.add(10.0)
	is_equal([all.points.size(), all.bars.size(), roundi(all.fps())], [0, 5, 100], "before the first scene there's only something to show")
	all.is_aside = true
	for i in 5: all.add(500.0)
	is_equal([all.points.size(), all.bars.size()], [0, 5], "and nothing while it does something else")
	all.forget()
	all.is_aside = false
	all.is_told = true
	all.scene = "Rain"
	all.add(900.0)
	for i in 100: all.add(20.0)
	is_equal(all.points.size(), 2, "one for every second, without the frame that began before")
	is_near(all.points[1].fps, 50.0, "frames a second", 1e-9)
	is_equal([all.points[1].worst, all.bars.size(), all.bars[0]], [20.0, 20, 20.0], "the slowest")
	all.add(300.0)
	all.scene = "Sun"
	for i in 51: all.add(20.0)
	all.is_told = true
	is_equal(all.points.slice(2).map(func(point: Dictionary) -> Array: return [point.scene, point.worst, point.at]), [["Rain", 300.0, 2.3], ["Sun", 20.0, 3.32]], "a long frame stays with its scene, however little there is of that second")
	is_equal(BenchmarkTrace.spans([{ scene = "Rain", at = 1.0 }, { scene = "Rain", at = 2.0 }, { scene = "Sun", at = 4.0 }]), [{ scene = "Rain", from = 0.0, to = 0.5 }, { scene = "Sun", from = 0.5, to = 1.0 }], "which scene was when")
	for i in 10000: all.add(20.0)
	is_true(all.bars.size() <= BenchmarkTrace.BARS * 2, "only the last ones are kept")
	var known := [{ computer = { heat = 60.0 } }, { computer = {} }]
	is_equal(Array(BenchmarkTrace.line(known, ["computer", "heat"])).map(func(value: float) -> bool: return is_nan(value)), [false, true], "where nobody knew")
	is_true(not BenchmarkTrace.is_known(BenchmarkTrace.line(known, ["computer", "card", "heat"])), "or never")

func graphs() -> void:
	var line := PackedVector2Array([Vector2(0, 0), Vector2(12, 0), Vector2(12, 12)])
	var cut := BenchmarkGraph.dashes(line)
	is_equal(cut.map(func(dash: PackedVector2Array) -> Array: return Array(dash)), [
		[Vector2(0, 0), Vector2(5, 0)], [Vector2(8, 0), Vector2(12, 0), Vector2(12, 1)], [Vector2(12, 4), Vector2(12, 9)],
	], "dashes go around corners")
	is_equal(BenchmarkGraph.end_for(PackedFloat32Array([2, 2, 2.4])), 3.0, "a graph ends right above what's in it")
	is_equal(BenchmarkGraph.end_for(PackedFloat32Array([2, 2, 200])), 10.0, "but for what's much longer")
	is_equal(BenchmarkPage._told(PackedFloat32Array([300, 60, 90]), ""), "150 on average, 60 at the slowest", "not only the best")
	is_equal(BenchmarkPage._told(PackedFloat32Array([60, 71, 70]), "%d °C"), "71 °C", "and the most of anything else")

func _scene(name: String, gaps: Array, more := {}) -> Dictionary:
	return {
		name = name, loads = false, loading = 0.0, arriving = { slowest = 20.0, hitches = [], hitch_count = 0 }, played = FrameSums.of(_frames(gaps), 16.7),
		flat = { all = 3.0, busy = 1.0 }, others = 0, nodes = 900, arithmetic = 1.0,
	}.merged(more, true)

func _report(scenes: Array) -> Dictionary:
	return {
		at = "2026-12-27 12:00", settings = Settings.usual, page = [1280, 720], pixels = [1280, 720], sharpness = 1.0, empty = FrameSums.of(_frames([16.7, 16.7]), 16.7), refresh = 16.7,
		machine = {
			program = "Chrome", is_page = true, card = "A card", api = "WebGL 2.0", threads = 8, memory = 8, processor = "", screen = [1280, 720], ratio = 1.0, touch = false, isSecure = true, build = "today",
			loading = { engine = 900.0, island = 2500.0, files = 6, loaded = 30.0 },
		},
		scenes = scenes, qualities = [], costs = [{ name = "sea", saves = 0.4, apart = 0.1 }], errors = [], stopped = {},
	}

func _says(report_: Dictionary, what: String) -> bool: return BenchmarkReport.findings(report_).any(func(one: String) -> bool: return what in one)

func report() -> void:
	var smooth := [16.7, 16.7, 16.7]
	var fine := _report([_scene("Camp by day", smooth), _scene("Camp by day, once more", smooth)])
	is_equal(BenchmarkReport.findings(fine), [], "nothing to say when all is well")
	is_true("Camp by day, once more" in BenchmarkReport.text(fine) and "0.40   0.10  sea" in BenchmarkReport.text(fine), "all of it is in the text")
	var busy := { main = 0.5, threads = 1.25, all = 0.2, memory = 900.0, card = { busy = 0.4, heat = 61.0 } }
	var told := BenchmarkReport.text(_report([_scene("Rain", smooth, { computer = busy })]))
	is_true("computer: main thread 50% busy, 1.2 threads' work in all, 20% of the computer with all other programs; 900 MB of RAM; graphics card with all other programs 40% busy, 61 °C" in told, "how busy the computer is")
	is_true(_says(_report([_scene("Rain", [40.0, 40.0]), _scene("Sun", smooth)]), "in 1 of 2 scenes, least of all in \"Rain\""), "a slow scene")
	is_true(_says(_report([_scene("Rain", smooth + smooth + smooth + smooth + smooth + [60.0])]), "stutters in \"Rain\""), "one that stutters")
	is_true(_says(_report([_scene("Rain", smooth, { arriving = { slowest = 240.0, hitches = [], hitch_count = 1 } })]), "once, for 240 ms at the beginning of \"Rain\""), "a change that takes long")
	is_true(not "How the whole run went" in told, "nothing about the whole run")
	is_true("computer: 8 threads, 8 GB or more, mouse, https\n" in told and "engine began after 900 ms" in told, "a browser")
	var unknown := _report([_scene("Rain", smooth)])
	unknown.machine.shaders = { unknown = 1, apart = ["sea: \"one\" instead of \"two\", line 3"] }
	is_true("1 of those not known before\nnot known: sea: \"one\" instead of \"two\", line 3\n" in BenchmarkReport.text(unknown), "what's different about a shader that wasn't known")
	var program := _report([_scene("Rain", smooth, { computer = { memory = 900.0, used = 11264.0, room = 31719.0 } })])
	program.machine.merge({ is_page = false, processor = "A processor", memory = 32 }, true)
	var says := BenchmarkReport.text(program)
	is_true("computer: A processor, 8 threads, 32 GB, mouse\n" in says and "900 MB of RAM, 11.0 of 32 GB with all other programs" in says and "loading: island there after 2500 ms\n" in says, "a program")
	is_equal([Machine.card_name("NVIDIA", "NVIDIA GeForce RTX 5070 Ti/PCIe/SSE2"), Machine.card_name("Intel", "Mesa Graphics")], ["NVIDIA GeForce RTX 5070 Ti/PCIe/SSE2", "Intel Mesa Graphics"], "a card")
	var other := _report([_scene("Rain", smooth + smooth + [60.0], { computer = { all = 0.5, threads = 1.0 } })])
	for i in 10: other.get_or_add("trace", []).append({ at = i + 1.0, scene = "Rain" if i < 6 else "Sun", fps = 60.0, worst = 17.0 + i, memory = 150.0, computer = { heat = 70.0, others = { "/opt/a/racer.exe": 0.3, "/usr/bin/kwin_wayland": 0.4 } if i % 2 else {} } })
	is_true(_says(other, "racer.exe (15%) used your graphics card too") and not _says(other, "kwin"), "who else uses the graphics card")
	var copied := BenchmarkReport.text(other)
	is_true("Another program (15%) used" in copied and "on average: the desktop: 20.0%, another program: 15.0%" in copied, "how much others had is in the text")
	is_true(not "racer" in copied and not "kwin" in copied, "but not who")
	is_true(_says(other, "Other programs had 38% of your processor"), "and the processor")
	var lines := BenchmarkReport.text(other).split("\n")
	var at := lines.find("How the whole run went, in up to 5 seconds of a scene at a time, and until when:")
	is_equal(Array(lines.slice(at + 1, at + 5)), [" s  FPS  worst  CPU °C  VRAM  scene", " 5   60   21.0      70   150  Rain", " 6   60   22.0      70   150  Rain", "10   60   26.0      70   150  Sun"], "the whole run")
	is_true("60.0 ms  in \"Rain\", not the game's" in BenchmarkReport.text(other), "the longest frames")
	var warm := _report([_scene("Camp by day", smooth), _scene("Camp by day, once more", smooth, { arithmetic = 2.0, flat = { all = 6.0, busy = 1.0 } })])
	is_true(_says(warm, "got slower along the way"), "a device that got warm")
	fine.stopped = { at = "Blizzard", why = "program" }
	is_true(_says(fine, "ended during \"Blizzard\""), "a page that was gone in the middle of it")

func stage() -> void:
	Here.move_to(&"small", 3)
	var session := Session.new(Storage.new("user://test-benchmark"), "http://127.0.0.1:1")
	root.add_child(session)
	var heard := {}
	session.heard.connect(func(event: Dictionary, _arrived: float) -> void: heard[event.type] = heard.get(event.type, 0) + 1)
	var looks := []
	for i in 2:
		var there := Stage.new(12, Camps.EVERYONES_CAMP.merged({ island = "small", seed = 3 }, true), session.look)
		session.island = { size = "small", seed = 3 }
		there.is_busy = true
		session.stand_in = there
		if session.phase == "playing": session.move_to_camp({})
		else: session.join({})
		session.stand_in = null
		for frame in 60: await process_frame
		is_equal([session.phase, session.is_moving, session.players.size(), session.motions.size()], ["playing", false, 13, 12], "at the camp")
		looks.append(session.players["other-7"].look)
	is_equal(looks[0], looks[1], "the same others every time")
	is_true(heard.get("moves", 0) > 5, "some of them walk")
	is_true(heard.has("light") or heard.has("chat") or heard.has("emote") or heard.has("snowball"), "and do something")
	var before: Dictionary = Settings.the.values.duplicate()
	Settings.change({ &"plants": &"few" }, false)
	is_equal(Settings.of(&"plants"), &"few", "a setting for now")
	Settings.change({ &"plants": before[&"plants"] }, false)
	session.leave()
	is_equal(session.phase, "menu", "and back")

# Everyone stands where nothing else is, also not in the ropes of a tent
func places() -> void:
	for size: StringName in [&"small", &"medium"]:
		Here.move_to(size, 3)
		var there := _stage(60, size)
		there._find_places()
		var tents := Here.land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"tent")
		is_true(tents.size() > 0, "there are tents")
		for tent: Prop in tents: is_true(not Stage.has_room(tent.beside(0.0, Stage.ROPES)), "ropes are in the way")
		for i in range(1, 61):
			var pose := there.place_of(i, 0.3)
			is_true(Stage.has_room(Point.new(pose.x, pose.z)), "number %d has room on %s" % [i, size])

func _stage(count: int, size := &"small") -> Stage: return Stage.new(count, Camps.EVERYONES_CAMP.merged({ island = String(size), seed = 3 }, true), {})

# Plays a stage without a session, and tells what the game would hear of it
func _hear(there: Stage, seconds: float) -> Array[Dictionary]:
	var told: Array[Dictionary] = []
	there.heard.connect(func(event: Dictionary, _arrived: float) -> void: told.append(event))
	for i in roundi(seconds * Protocol.SEND_RATE): there._tick()
	return told

func doing() -> void:
	Here.move_to(&"small", 3)
	var dances := func(what: StringName) -> Array:
		var there := _stage(12)
		there.doing = what
		return there._welcome().players.slice(1).map(func(one: Dictionary) -> Dictionary: return one.dance)
	var same: Array = dances.call(&"dance along")
	is_true(same.all(func(dance: Dictionary) -> bool: return dance == same[0]), "all dance the same at the same time")
	var own: Array = dances.call(&"dance")
	is_equal(range(own.size()).filter(func(i: int) -> bool: return own.find(own[i]) == i).size(), 12, "or each their own dance")
	var swimmers := _stage(12)
	swimmers.doing = &"swim"
	is_true(swimmers._welcome().players.slice(1).all(func(one: Dictionary) -> bool: return one.floatie), "all who swim have a ring")
	var writers := _stage(12)
	writers._welcome()
	writers.is_writing = true
	var writing := {}
	var said := 0
	for event in _hear(writers, 12.0):
		if event.type == "typing" and event.on: writing[event.id] = true
		elif event.type == "typing": is_true(writing.erase(event.id), "nobody is done who hasn't begun")
		elif event.type == "chat":
			said += 1
			is_true(not writing.has(event.id), "who said it isn't writing any more")
	is_true(said >= 24, "everyone writes over and over: %d" % said)
	is_true(writing.size() > 0, "and some still write")
	var changing := _stage(12)
	var there := {}
	for one: Dictionary in changing._welcome().players: there[one.id] = one.look
	changing.is_turning_over = true
	var kinds := {}
	for event in _hear(changing, 6.0):
		kinds[event.type] = true
		match event.type:
			"left": is_true(there.erase(event.id), "only those leave who are there")
			"joined":
				is_true(not there.has(event.player.id), "someone new comes")
				there[event.player.id] = event.player.look
			"look": is_true(there.has(event.id), "only those change who are there")
	is_equal([there.size(), kinds.has("left"), kinds.has("look")], [13, true, true], "as many as before")
