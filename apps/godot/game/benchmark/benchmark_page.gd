class_name BenchmarkPage
extends UiView
# What the benchmark shows: what it's about, what it's doing on top of the game, and what came out (benchmark/page.tsx).
# Props: benchmark: Benchmark

const ABOUT: Array[String] = [
	"This plays the game by itself for about five minutes: by day and at night, in all kinds of weather, and with up to 99 other players who write, dance and swim. Then you see how well it ran, and what slowed it down.",
	"There will be lightning, and the picture changes a lot.",
]
const IN_BROWSER := "Keep this tab open meanwhile, and close whatever else is busy. Plug in a laptop or a phone."
const IN_PROGRAM := "Keep the game in front meanwhile, and close whatever else is busy. Plug in a laptop."
# How wide what it's doing gets, and how far that is from the edges, in pixels
const WIDTH := 384.0
const EDGE := 12.0
const FILE := "pawfire-benchmark.txt"
# How long it says so after copying, in seconds
const SAYS := 2.0
# How many slow moments are shown
const MOMENTS := 3

var benchmark: Benchmark:
	get: return props.benchmark
# What was done with the report last: &"copied", or where the file is
var _done := ""
const SHARING: Dictionary[StringName, String] = { &"": "Share with the developers", &"going": "Sharing", &"done": "Shared" }
# How far sharing it is, which is only once for each
var _shared := &""

func mounted() -> void:
	watch_screen()
	_follow(benchmark.changed, func() -> void:
		if benchmark.state == &"running":
			_shared = &""
			_done = ""
		rerender())

# For a controller, whose buttons PadInput has otherwise
func go_back() -> void: benchmark.close()

# While it runs, nothing the player does gets to the game, other than stopping it
func _input(event: InputEvent) -> void:
	if not benchmark.state in [&"running", &"ending"]:
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			benchmark.close()
		return
	# What's let go of is always heard, or it would still be held afterwards
	if event is InputEventKey or event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion:
		# The key for going back has no button of a controller
		if event.is_action_pressed(&"ui_cancel") or event is InputEventJoypadButton and Pad.BUTTONS.get(event.button_index) in [&"east", &"menu"]: benchmark.stop()
		get_viewport().set_input_as_handled()

func render() -> Variant:
	match benchmark.state:
		&"before": return _place(_before())
		&"result": return _place(_result())
	return _running()

# Where the menu is that the game opens with, next to the player's character
func _place(rows: Array) -> Dictionary:
	var narrow := Ui.is_narrow()
	const GAP := Menu.GAP
	return H.keyed(&"place", H.of(UiSheet, {
		&"edges": Ui.safe + Vector4(GAP, GAP, GAP, GAP) if narrow else Vector4(maxf(Ui.size.x * Menu.ASIDE, Ui.safe.x), GAP, GAP, GAP),
		&"most": Vector2(4096, 4096) if narrow else Menu.HOME, &"place": Vector2(0, 1 if narrow else 0.5), &"is_tall": not narrow,
	}, H.panel(&"Menu", H.column(rows, 12 if Ui.is_small() else 20)), { &"placed": _make_room }))

func _make_room(rect: Rect2) -> void:
	if Ui.is_narrow(): Ui.game.set_menu_size(0, Ui.size.y - rect.position.y, 0)
	else: Ui.game.set_menu_size(rect.end.x, 0, 0)

static func _button(words: String, kind: StringName, on_press: Callable, icon: StringName, is_off := false, is_rash := false) -> Dictionary:
	return H.button(words, kind, on_press, { &"least": Vector2(0, 40), &"size_flags_horizontal": H.FILL, &"is_off": is_off, &"icon": icon, &"is_rash": is_rash })

# --- Before it

func _before() -> Array:
	return [
		H.label("Benchmark", &"Title"),
		UiScroll.around([
			H.text(Build.title(), &"Muted"),
			H.text(ABOUT[0]), H.text(IN_BROWSER if OS.has_feature("web") else IN_PROGRAM), H.text(ABOUT[1]),
			H.text("The result stays on your device, unless you share it.", &"Muted"),
		], 12),
		H.column([_button("Start", &"Primary", benchmark.start, &"play"), _button("Back to the game", &"Outline", benchmark.close, &"arrow-left")]),
	]

# --- While it runs

# Nothing moves while it finds out what costs how much, as only one thing may change at a time
static func _how_far(run: BenchmarkRun) -> String:
	return ("%d of %d, frozen on purpose" if run.told_name == BenchmarkScenes.for_costs().name else "%d of %d") % [run.told_step, run.steps]

func _running() -> Array:
	var run := benchmark.run
	var is_ending := benchmark.state == &"ending"
	var name := "Putting everything back" if is_ending else run.told_name
	return [
		H.keyed(&"shield", H.of(ColorRect, { &"mouse_filter": MOUSE_FILTER_STOP, &"color": Ui.color(&"background") if is_ending or run.is_covered else Color.TRANSPARENT })),
		H.keyed(&"next", H.room(Ui.safe + Vector4(EDGE, EDGE, EDGE, EDGE), H.text(name, &"Title", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_CENTER, &"size_flags_vertical": H.MIDDLE }), { &"visible": is_ending or run.is_covered, &"mouse_filter": MOUSE_FILTER_IGNORE })),
		H.keyed(&"running", H.of(UiSheet, { &"edges": Ui.safe + Vector4(EDGE, EDGE, EDGE, EDGE), &"most": Vector2(WIDTH, 4096), &"place": Vector2(0.5, 1) }, H.panel(&"Popover", H.room(Vector4(8, 8, 8, 8), H.column([
			H.row([
				H.column([
					H.label(name, &"Bold", { &"size_flags_horizontal": H.FILL }),
					H.label(_how_far(run) if run else "Done", &"MutedNumber"),
				], 0, { &"size_flags_horizontal": H.FILL }),
				H.button("Stop", &"Outline", _stop, { &"icon": &"square", &"least": Vector2(72, 32), &"is_off": is_ending or run.why != "", &"size_flags_vertical": H.MIDDLE }),
			], 12),
			H.of(LiveResults, { &"trace": run.probe.trace if run and run.probe else null }),
			H.of(ProgressBar, { &"max_value": run.steps if run else 1, &"value": run.told_step if run else 1, &"show_percentage": false, &"custom_minimum_size": Vector2(0, 6), &"accessibility_name": "Benchmark" }),
		])), { &"mouse_filter": MOUSE_FILTER_STOP }))),
	]

func _stop() -> void:
	benchmark.stop()
	rerender()

# --- After it

func _result() -> Array:
	var report := benchmark.report
	var found := BenchmarkReport.findings(report)
	var refresh: float = report.refresh
	var numbers := _numbers(report)
	var rows := func(scenes: Array, before := "", names := {}) -> Array: return scenes.map(func(scene: Dictionary) -> Dictionary: return Rows.inset(H.column([
		H.row([H.text(_numbered(numbers, before + scene.name, names.get(scene.name, scene.name)), &"Bold"), _frames(scene.played, BenchmarkReport.is_slow(scene, refresh) or BenchmarkReport.is_uneven(scene))], 16),
		H.of(BenchmarkGraph, { &"end": BenchmarkGraph.end_for(scene.played.line), &"bars": scene.played.line, &"seconds": scene.played.get("seconds", 0.0), &"accessibility_name": "Slowest frames over time" }),
	], 6)))
	return [
		H.label("Benchmark, not finished" if report.stopped else "Benchmark", &"Title"),
		UiScroll.around([
			H.text("The game runs smoothly on your device, everywhere and all the time.") if not found and not report.stopped else null,
			found.map(func(one: String) -> Dictionary: return H.row([H.label("•", &"", { &"size_flags_vertical": 0 }), H.text(one)])),
			_whole_run(report),
			_worst(report),
			Rows.group("Scenes", rows.call(report.scenes), { &"about": H.text("With how long the slowest frames took over time. Those that stand out are cut off if they are too long.", &"Muted") }) if report.scenes else null,
			Rows.group("Each quality, at Christmas", rows.call(report.qualities, BenchmarkRun.QUALITY_STEP, BenchmarkReport.TITLES)) if report.qualities else null,
			H.text(report.machine.build, &"Muted"),
			H.text("The report has a lot more in it, for finding out what to make faster: every slow moment, what caused it, your device, your graphics card and your graphics settings%s." % (", and how much of your graphics card other programs used, without their names" if BenchmarkReport.others_of(report) else ""), &"Muted"),
		], 16),
		H.text(_done, &"Muted") if _done and _done != "copied" else null,
		_button(SHARING[_shared], &"Primary", _share, &"check" if _shared == &"done" else &"send-horizontal", _shared in [&"going", &"done"], true),
		H.grid(2, [
			_button("Copied" if _done == "copied" else "Copy report", &"Outline", _copy, &"check" if _done == "copied" else &"copy"),
			_button("Save report", &"Outline", _save, &"download"),
			_button("Run again", &"Outline", benchmark.start, &"rotate-ccw"),
			_button("Back", &"Outline", benchmark.close, &"arrow-left"),
		]),
	]

# The scenes in the order they came in, for finding them in the graphs of the whole run
static func _numbers(report: Dictionary) -> Dictionary:
	var known: Array = report.scenes.map(func(scene: Dictionary) -> String: return scene.name) + report.qualities.map(func(scene: Dictionary) -> String: return BenchmarkRun.QUALITY_STEP + scene.name)
	var numbers := {}
	for span in BenchmarkTrace.spans(report.get("trace", [])): if span.scene in known and not numbers.has(span.scene): numbers[span.scene] = numbers.size() + 1
	return numbers

static func _numbered(numbers: Dictionary, scene: String, name: String) -> String: return "%d. %s" % [numbers[scene], name] if numbers.has(scene) else name

# What changed over all of it, as far as anyone tells
func _whole_run(report: Dictionary) -> Variant:
	var points: Array = report.get("trace", [])
	if points.size() < 2: return null
	var vram := ["computer", "own", "memory"]
	if not BenchmarkTrace.is_known(BenchmarkTrace.line(points, vram)): vram = ["memory"]
	var numbers := _numbers(report)
	var spans := BenchmarkTrace.spans(points).map(func(span: Dictionary) -> Dictionary: return span.merged({ number = numbers.get(span.scene, 0) }))
	return Rows.group("The whole run", [
		_drawn(points, spans, [["Frames a second", ["fps"], ""]], ""),
		_drawn(points, spans, [["GPU", ["computer", "card", "heat"], "%d °C"], ["CPU", ["computer", "heat"], "%d °C"]], "°C"),
		_drawn(points, spans, [["Power of the GPU", ["computer", "card", "power"], "%d W"]], "W"),
		_drawn(points, spans, [["VRAM", vram, "%d MB"], ["RAM", ["computer", "memory"], "%d MB"]], "MB"),
	], { &"about": H.text("With the most there was of each. The numbers below are those of the scenes.", &"Muted") })

# The most there was, or how many frames there were on average and at the slowest
static func _told(line: PackedFloat32Array, way: String) -> String:
	if way: return way % roundi(BenchmarkTrace.most(line))
	return "%d on average, %d at the slowest" % [roundi(FrameSums.mean(Array(line))), roundi(Array(line).min())]

# Lines of the same unit in one graph: [name, where it is in a point, how it's written], without those that nobody knows
static func _drawn(points: Array, spans: Array, about: Array, unit: String) -> Variant:
	var lines := about.map(func(one: Array) -> PackedFloat32Array: return BenchmarkTrace.line(points, one[1]))
	var known := range(about.size()).filter(func(i: int) -> bool: return BenchmarkTrace.is_known(lines[i]))
	if not known: return null
	return Rows.inset(H.column([
		known.map(func(i: int) -> Dictionary: return H.row([
			H.row([
				H.label(about[i][0], &"Bold"),
				H.of(BenchmarkMark, { &"color": RunGraph.COLORS[i], &"is_dashed": i != known[0] }) if known.size() > 1 else null,
			], 6, { &"size_flags_vertical": 0 }),
			H.text(_told(lines[i], about[i][2]), &"", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_RIGHT, &"size_flags_horizontal": H.FILL }),
		], 16)),
		H.of(BenchmarkGraph, {
			&"end": RunGraph.even_end(known.map(func(i: int) -> float: return BenchmarkTrace.most(lines[i])).max()), &"unit": unit,
			&"seconds": points[-1].at, &"spans": spans, &"places": PackedFloat32Array(points.map(func(point: Dictionary) -> float: return point.at / points[-1].at)),
			&"lines": known.map(func(i: int) -> Array: return [lines[i], RunGraph.COLORS[i]]),
		}),
	], 6))

const CAUSES: Dictionary[StringName, String] = { &"other": "Something else on your device", &"shaders": "New shaders for the graphics card", &"drawing": "Something new to draw", &"game": "A lot to do for the game" }

func _worst(report: Dictionary) -> Variant:
	# One for each scene
	var worst := []
	for one: Dictionary in BenchmarkReport.worst(report, 1000):
		if worst.size() < MOMENTS and not worst.any(func(other: Dictionary) -> bool: return other.what == one.what): worst.append(one)
	if not worst: return null
	return Rows.group("Slowest moments", worst.map(func(one: Dictionary) -> Dictionary: return Rows.inset(H.row([
		H.column([H.text(one.what.substr(0, 1).to_upper() + one.what.substr(1), &"Bold"), H.text(CAUSES[BenchmarkReport.cause_of(one.hitch)], &"Muted")], 2, { &"size_flags_horizontal": H.FILL }),
		H.label(Numbers._ms(one.hitch.gap)),
	], 16))))

static func _frames(played: Dictionary, is_slow: bool) -> Array:
	return [
		H.icon(&"triangle-alert", 16, &"destructive") if is_slow else null,
		H.column([
			H.label("%d FPS" % roundi(played.fps), &"", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_RIGHT }),
			H.label("1%% low %d" % roundi(played.low), &"Small", { &"horizontal_alignment": HORIZONTAL_ALIGNMENT_RIGHT }),
		], 0),
	]

# Browsers only allow it right after a press
func _copy() -> void:
	DisplayServer.clipboard_set(BenchmarkReport.text(benchmark.report))
	_say("copied")
	await get_tree().create_timer(SAYS).timeout
	if _done == "copied": _say("")

func _say(what: String) -> void:
	_done = what
	rerender()

func _save() -> void: _say(await BenchmarkFile.save(BenchmarkReport.text(benchmark.report), FILE))

# With those who make the game: SharedBenchmarks
func _share() -> void:
	var report := benchmark.report
	_shared = &"going"
	_say("")
	var worked: bool = await benchmark.world.session.benchmarks.share(BenchmarkReport.text(report))
	# Another run may have begun meanwhile
	if benchmark.report != report: return
	_shared = &"done" if worked else &""
	_say("Thank you! This helps to make the game faster." if worked else "It couldn't be shared. Try again later, or save it.")
