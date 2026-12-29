class_name BenchmarkRun
extends RefCounted
# Plays all scenes one after the other, and keeps how that went in `report` (benchmark/run.ts). What's done by then counts even if
# it's stopped. Whoever starts it puts the game back to how it was afterwards.

signal progressed
# See `is_covered`
signal covered

# How long each quality settles and is looked at, in seconds
const QUALITY := { settles = 1.5, lasts = 3.0 }
# How long the program is looked at with nothing to do, in seconds
const EMPTY := 2.0
# Phones show fewer frames than that while the browser is still busy with something else, so then it looks again, a few times
const USUAL_REFRESH := 1000.0 / 55
const TRIES := 4
# How long it waits for the last shaders at most before it begins, in seconds: as long as they are made, everything is slower
const SHADERS := 60.0
# For how long to wait for everyone to be there and all plants to be up, at most, in seconds
const ARRIVES := 12.0
# How often it looks whether they are, in seconds
const LOOKS := 0.1
# Browsers draw nothing for a page that nobody sees. If the game had nothing to do for longer than this, in ms, the scene is played
# once more.
const AWAY := 3000.0
# How many frames are drawn each time with something left out or not, how many come first for everything to be as it stays, how
# often all of that is done at most, and after how many ms no other round begins. Slow devices draw fewer of them, for one round to
# take about half of that, but never less than so many.
const COSTS := { frames = 6, least = 2, before = 3, rounds = 4, budget = 25000.0 }
# Where what there is of a report stays while it's being made
const TRAIL := "user://benchmark"
const PLAYER := "player"
const OTHER_STEPS := 8
# The first scene once more in other ways, for finding out why some devices get slower: while another thread never rests, and after
# nothing was drawn for so many seconds
const BUSY := "Camp by day, with a second thread kept busy"
# And low quality once more, as it is and with more to do for the graphics card: with too little, some run so slowly that low quality isn't
# faster than high
const LOW := "Low quality, once more"
const LOW_BUSY := "Low quality, with the graphics card kept busy"
const LOW_TAKES := { settles = 3.0, lasts = 5.0 }
const RESTED := "Camp by day, after a rest"
const RESTS := "Resting"
const REST := 8.0
const STANDS_STILL := "The game standing still"
# What a step with one of the qualities is called, before its name
const QUALITY_STEP := "Quality: "
# For trying something out over and over, only the scenes with these words in their names: -- "--scenes=99 others,Blizzard"
const ONLY := "--scenes="
# The same in a page's address: ?scenes=99 others,Blizzard
const ONLY_IN_PAGE := "new URLSearchParams(location.search).get('scenes') ?? ''"
# Where a page keeps what was going on last, as it's there at once and still is after the page was closed for taking too much
const LAST_SEEN := "pawfire:benchmark"

var world: World
var actor: BenchmarkActor
var probe := FrameProbe.new()
var computer := Computer.new()
var pulse := Pulse.new(probe)
# What it's doing, which of the steps that is, and how many there are
var name := "Getting ready"
var step := 0
var steps := 1
# The same as whoever looks on is told: the next one already from when the one before is covered, as nobody sees anything of that anymore
var told_name := name
var told_step := 0
# What comes after this
var _coming: Array[String] = []
# Goes up with whatever gets done, also within a step
var beats := 0
# Whether nobody should see what goes on: from the end of a scene until the next one is as it stays
var is_covered := true:
	set(on):
		if on and not is_covered and _coming:
			told_name = _coming[0]
			told_step = step + 1
		elif not on:
			told_name = name
			told_step = step
		is_covered = on
		covered.emit()
# See BenchmarkReport
var report := {}
var _drawn_each: int = COSTS.frames
# Why it ends before the end, or ""
var why := ""

func _init(its_world: World) -> void:
	world = its_world
	actor = BenchmarkActor.new(world)

func stop(reason := PLAYER) -> void: if not why: why = reason

func run(chosen: Dictionary) -> void:
	var screen := world.get_viewport().get_visible_rect().size * Ui.density
	report = {
		at = Time.get_datetime_string_from_system(true, true).left(16), machine = Machine.read(), settings = chosen, page = [Ui.size.x, Ui.size.y],
		pixels = [roundi(screen.x), roundi(screen.y)], sharpness = 1.0, empty = {}, refresh = 1000.0 / 60, scenes = [], qualities = [], trials = [], costs = [],
		errors = [], stopped = {},
	}
	# Everything is drawn as chosen, but as often as the computer can. Browsers never go beyond what the screen shows.
	actor.change({ &"auto_quality": false, &"frames": &"all", &"frames_away": &"all", &"vsync": &"off", &"performance": &"off" })
	report.sharpness = world.get_viewport().scaling_3d_scale
	report.trace = probe.trace.points
	world.add_child(probe)
	world.add_child(computer)
	probe.trace.pulse = pulse
	world.add_child(pulse)
	await _play_all(chosen)
	_end()

func fail() -> void:
	why = "error"
	_end()

func _end() -> void:
	if not probe: return
	if why: report.stopped = { at = name, why = why }
	report.live = LiveResults.costs
	report.heap = Machine.page_memory()
	if OS.has_feature("web"): report.machine.shaders = Machine.shaders()
	report.device = pulse.about()
	report.events = pulse.events
	probe.queue_free()
	probe = null
	pulse.queue_free()
	computer.queue_free()
	actor.end()
	world.process_mode = Node.PROCESS_MODE_INHERIT
	world.get_viewport().disable_3d = false
	if FileAccess.file_exists(TRAIL): DirAccess.remove_absolute(TRAIL)

func _play_all(chosen: Dictionary) -> void:
	var scenes := BenchmarkScenes.all()
	var only := _wanted_words()
	if only: scenes = scenes.filter(func(scene: BenchmarkScene) -> bool: return Array(only).any(func(words: String) -> bool: return words in scene.name))
	steps = scenes.size() + (2 if only else Settings.qualities.size() + OTHER_STEPS)
	var last := BenchmarkScenes.first(BenchmarkScenes.FIRST + BenchmarkScenes.AGAIN)
	_coming.assign(["Getting ready", STANDS_STILL] + scenes.map(func(scene: BenchmarkScene) -> String: return scene.name))
	if not only: _coming.append_array([BenchmarkScenes.for_quality().name] + Settings.qualities.keys().map(func(quality: StringName) -> String: return QUALITY_STEP + quality) + _low_steps() + [last.name, BUSY, RESTS, RESTED, BenchmarkScenes.for_costs().name])
	if not _begin("Getting ready"): return
	await actor.arrive(0)
	actor.woods = actor.find_woods()
	var from := ServerClock.here()
	while BrowserPage.preparing and ServerClock.here() - from < SHADERS * 1000 and not why: await _go(BenchmarkScene.new("", {}), 0, LOOKS)
	if not _begin(STANDS_STILL): return
	await _look_at_nothing()
	for scene in scenes:
		if not _begin(scene.name): return
		var result := await _play(scene)
		if result: report.scenes.append(result)
	if only: return
	await _try_qualities(chosen)
	if not _begin(last.name): return
	await actor.arrive(0)
	var again := await _play(last)
	if again: report.scenes.append(again)
	await _try_again()
	if _begin(BenchmarkScenes.for_costs().name): await _find_costs()

static func _wanted_words() -> PackedStringArray:
	for argument in OS.get_cmdline_user_args(): if argument.begins_with(ONLY): return argument.trim_prefix(ONLY).split(",", false)
	return str(JavaScriptBridge.eval(ONLY_IN_PAGE, true)).split(",", false) if OS.has_feature("web") else PackedStringArray()

# Goes on with the next step, unless it's over
func _begin(what: String) -> bool:
	if why: return false
	name = what
	step += 1
	told_name = name
	told_step = step
	_coming.pop_front()
	beats += 1
	probe.trace.scene = what
	progressed.emit()
	_leave_trail()
	return true

func _frame() -> void: await world.get_tree().process_frame

# Lets the game go on for a while, and with what happens in the scene. `from` is when that began.
func _go(scene: BenchmarkScene, from: float, seconds: float) -> void:
	var before := ServerClock.here()
	var until := before + seconds * 1000
	while before < until and not why:
		await _frame()
		var now := ServerClock.here()
		if scene.go: scene.go.call(actor, (now - from) / 1000, (now - before) / 1000)
		before = now

# Waits until things are as they stay. A frame that takes long doesn't count for more than LOOKS, as what it brought is only there
# after it. As long as others are still on their way, it's not what a scene is about either.
func _settle(scene: BenchmarkScene, from: float) -> void:
	for i in roundi(scene.settles / LOOKS): if not why: await _go(scene, from, LOOKS)
	while not actor.is_all_there() and ServerClock.here() - from < ARRIVES * 1000 and not why: await _go(scene, from, LOOKS)
	is_covered = false
	await _go(scene, from, LOOKS)

# Whether an island is there but neither moves nor is drawn
func _put_aside(on: bool) -> void:
	world.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	world.get_viewport().disable_3d = on

# How long frames take that have nothing in them, which is up to the screen
func _look_at_nothing() -> void:
	_put_aside(true)
	for time in TRIES:
		await _go(BenchmarkScene.new("", {}), 0, LOOKS)
		probe.trace.forget()
		probe.record()
		await _go(BenchmarkScene.new("", {}), 0, EMPTY)
		var frames := probe.read()
		if not frames: break
		var refresh := FrameSums.refresh_of(frames.map(func(frame: Dictionary) -> float: return frame.gap))
		if not time or refresh < report.refresh:
			report.refresh = refresh
			report.empty = FrameSums.of(frames, refresh)
		if refresh < USUAL_REFRESH or why: break
	_put_aside(false)

func _play(scene: BenchmarkScene) -> Dictionary:
	var found := await _play_once(scene)
	return await _play_once(scene) if found and maxf(found.played.away, found.arriving.away) > AWAY and not scene.loads and not why else found

func _play_once(scene: BenchmarkScene) -> Dictionary:
	var trace := probe.trace
	trace.is_told = true
	probe.record()
	actor.start_over()
	actor.set_sky(scene.sky)
	@warning_ignore("redundant_await")
	await scene.begin.call(actor)
	var from := ServerClock.here()
	await _settle(scene, from)
	var arriving := FrameSums.of(probe.read(), report.refresh)
	probe.record()
	var before := Computer.work()
	var points := trace.points.size()
	await _go(scene, from, scene.lasts)
	var played := FrameSums.of(probe.read(), report.refresh)
	var seen := trace.points.slice(points).map(func(point: Dictionary) -> Dictionary: return point.computer)
	var busy := Computer.average(seen).merged(Computer.between(before, Computer.work()), true)
	is_covered = true
	trace.is_aside = true
	var flat := await probe.flat() if not why else {}
	var bare := await _flat_without_draws() if not why else 0.0
	var picture := pulse.picture() if not why else 0.0
	var arithmetic := Machine.time_arithmetic()
	trace.is_aside = false
	if scene.end: scene.end.call(actor)
	if why or not played.frames: return {}
	return {
		name = scene.name, loads = scene.loads, loading = actor.loading if scene.loads else 0.0,
		arriving = { slowest = arriving.slowest, hitches = arriving.hitches, hitch_count = arriving.hitch_count, away = arriving.away }, played = played, flat = flat,
		others = world.others.size(), nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT), arithmetic = arithmetic, computer = busy,
		bare = bare, picture = picture, pulse = Pulse.average(trace.points.slice(points)),
		objects = Performance.get_monitor(Performance.OBJECT_COUNT), pictures = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / FrameSums.MEGABYTE,
		shapes = Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / FrameSums.MEGABYTE, heap = Machine.page_memory(),
	}

# What a frame takes the processor and Godot without anything being drawn, or 0 if that can't be left out
func _flat_without_draws() -> float:
	if not pulse.can_leave_out_draws(): return 0.0
	pulse.leave_out_draws(true)
	var found: float = (await probe.flat()).all
	pulse.leave_out_draws(false)
	return found

func _try_again() -> void:
	if not _begin(BUSY): return
	pulse.keep_busy(true)
	await _try(BUSY)
	pulse.keep_busy(false)
	if not _begin(RESTS): return
	is_covered = true
	_put_aside(true)
	await _go(BenchmarkScene.new("", {}), 0, REST)
	_put_aside(false)
	if _begin(RESTED): await _try(RESTED)

func _try(its_name: String) -> void:
	var result := await _play(BenchmarkScenes.first(its_name))
	if result: report.trials.append(result)

func _try_qualities(chosen: Dictionary) -> void:
	var scene := BenchmarkScenes.for_quality()
	if not _begin(scene.name): return
	actor.start_over()
	actor.set_sky(scene.sky)
	await scene.begin.call(actor)
	await _settle(scene, ServerClock.here())
	is_covered = true
	for quality: StringName in Settings.qualities:
		if not _begin(QUALITY_STEP + quality): return
		# Everyone is there already, so it's only about the change
		var change := func(its_actor: BenchmarkActor) -> void: its_actor.change(Settings.qualities[quality])
		var result := await _play(BenchmarkScene.new(String(quality), { sky = scene.sky, begin = change, go = scene.go, settles = QUALITY.settles, lasts = QUALITY.lasts }))
		if result: report.qualities.append(result)
	for step in _low_steps():
		if not _begin(step): return
		pulse.keep_card_busy(step == LOW_BUSY)
		var turn_low := func(its_actor: BenchmarkActor) -> void: its_actor.change(Settings.qualities[&"low"])
		var result := await _play(BenchmarkScene.new(step, { sky = scene.sky, begin = turn_low, go = scene.go, settles = LOW_TAKES.settles, lasts = LOW_TAKES.lasts }))
		if result: report.trials.append(result)
	pulse.keep_card_busy(false)
	var own := {}
	for part in Settings.GRAPHICS: own[part] = chosen[part]
	actor.change(own)

func _low_steps() -> Array[String]: return [LOW, LOW_BUSY] if Ui.is_coarse and pulse.can_keep_card_busy() else [] as Array[String]

# Leaves out one thing after the other, a few times, as devices get slower while they get hot
func _find_costs() -> void:
	var scene := BenchmarkScenes.for_costs()
	actor.start_over()
	actor.set_sky(scene.sky)
	await scene.begin.call(actor)
	var from := ServerClock.here()
	await _settle(scene, from)
	var saves := {}
	from = ServerClock.here()
	probe.trace.is_told = false
	probe.trace.is_aside = true
	probe.trace.forget()
	for turn: int in COSTS.rounds:
		# There's something new to see each time
		if turn: actor.turn(TAU / COSTS.rounds)
		await _go(BenchmarkScene.new("", {}), 0, 0.5)
		# From here on everything stands still
		world.process_mode = Node.PROCESS_MODE_DISABLED
		actor.stage.is_paused = true
		var parts := LeaveOut.parts(world)
		if not turn: _drawn_each = _count_for(parts.size())
		for part in parts:
			beats += 1
			# With it, twice without, and with it again: whatever gets slower or faster meanwhile does so for both
			var first := _measure()
			var put_back: Callable = part[1].call()
			var without := _measure() + _measure()
			probe.trace.try_without(part[0], without / 2)
			put_back.call()
			saves.get_or_add(part[0], []).append((first + _measure() - without) / 2)
			await _frame()
			if why: break
		world.process_mode = Node.PROCESS_MODE_INHERIT
		actor.stage.is_paused = false
		if why or ServerClock.here() - from > COSTS.budget: break
	for part: String in saves:
		var tries: Array = saves[part]
		report.costs.append({ name = part, saves = FrameSums.middle(tries), apart = tries.max() - tries.min() })

# How many frames are drawn for each, for one round with all of them not to take too long. Every one is measured four times.
func _count_for(parts: int) -> int:
	var takes: float = probe.burst(COSTS.before).all
	return clampi(floori(COSTS.budget / 2 / (parts * 4 * takes)) - COSTS.before, COSTS.least, COSTS.frames)

func _measure() -> float:
	probe.burst(COSTS.before)
	return probe.burst(_drawn_each).all

# Notes what's going on within a scene, for whoever wants to know what a page didn't survive
static func note(what: String) -> void:
	if not OS.has_feature("web"): return
	JavaScriptBridge.get_interface("localStorage").setItem(LAST_SEEN, "%s, with %d MB for the game" % [what, Machine.page_memory()])

static func _take_note() -> String:
	if not OS.has_feature("web"): return ""
	var kept: JavaScriptObject = JavaScriptBridge.get_interface("localStorage")
	var found: Variant = kept.getItem(LAST_SEEN)
	kept.removeItem(LAST_SEEN)
	return str(found) if found else ""

func _leave_trail() -> void:
	note(name)
	if OS.has_feature("web"): report.machine.shaders = Machine.shaders()
	var file := FileAccess.open(TRAIL, FileAccess.WRITE)
	if not file: return
	file.store_var(report.merged({ stopped = { at = name, why = "program" } }, true))
	file.close()

# What there was before the program ended in the middle of it, or an empty one. Phones do that to pages that need too much memory.
static func take_trail() -> Dictionary:
	var last := _take_note()
	if not FileAccess.file_exists(TRAIL): return {}
	var file := FileAccess.open(TRAIL, FileAccess.READ)
	var found: Variant = file.get_var() if file else null
	if file: file.close()
	DirAccess.remove_absolute(TRAIL)
	if not found is Dictionary or not found.has("scenes"): return {}
	found.stopped.last = last
	return found
