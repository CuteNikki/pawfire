class_name Benchmark
extends Node
# Settings > Graphics > Benchmark: plays the game by itself, without a server, and says how well that went. What was there before
# comes back afterwards, however it ends. None of this folder is loaded until someone opens it.

signal changed

# If nothing goes on for so long, in ms, while there were so many frames, something went wrong
const STUCK := 60000.0
const STUCK_FRAMES := 60
# Whatever is up to chance is the same in every run
const SEED := 12
# No more errors than this are told about
const MOST_ERRORS := 10

# Keeps what goes wrong in the game meanwhile
class Errors extends Logger:
	var found: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		var what := "%s (%s:%d)" % [rationale if rationale else code, file, line]
		if type != ERROR_TYPE_WARNING and found.size() < MOST_ERRORS and not what in found: found.append(what)

var world: World
# &"before", &"running", &"ending" or &"result"
var state := &"before"
var run: BenchmarkRun
var report := {}
var page := BenchmarkPage.new()
var _errors: Errors
var _before := {}
var _step := -1
var _step_at := 0.0
var _step_frames := 0

static func open(its_world: World) -> void:
	if its_world.has_node(^"Benchmark"): return
	var made := Benchmark.new()
	made.name = "Benchmark"
	made.world = its_world
	its_world.add_child(made)

func _enter_tree() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	BrowserPage.is_benchmark = true
	var ui: GameUi = Ui.root
	if not world.session.is_in_menu(): world.session.leave()
	ui.menu.close()
	HeldMouse.lend(self)
	report = BenchmarkRun.take_trail()
	if report: state = &"result"
	page.props = { &"benchmark": self }
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(page)
	ui.instead = page

func close() -> void:
	if state == &"running" or state == &"ending": return
	BrowserPage.is_benchmark = false
	(Ui.root as GameUi).instead = null
	HeldMouse.give_back(self)
	page.queue_free()
	queue_free()

func _show(next: StringName) -> void:
	state = next
	changed.emit()

func start() -> void:
	var session := world.session
	_before = {
		settings = Settings.the.values.duplicate(true), target = session.target, island = session.island, lines = session.chat.lines.duplicate(),
	}
	_errors = Errors.new()
	OS.add_logger(_errors)
	Machine.stay_awake(true)
	seed(SEED)
	(Ui.root as GameUi).instead = null
	HudButton.are_covered = true
	run = BenchmarkRun.new(world)
	run.progressed.connect(_hear)
	run.covered.connect(changed.emit)
	_step = -1
	_show(&"running")
	await run.run(_before.settings)
	if state == &"running": await _finish()

# Also for tools/play.ts
func _hear() -> void:
	print("BENCHMARK %d of %d: %s" % [run.step, run.steps, run.name])
	changed.emit()

func stop() -> void: if state == &"running": run.stop()

# Puts everything back
func _finish() -> void:
	var session := world.session
	report = run.report
	report.errors = _errors.found
	_show(&"ending")
	run = null
	OS.remove_logger(_errors)
	Machine.stay_awake(false)
	randomize()
	HudButton.are_covered = false
	(Ui.root as GameUi).menu.close()
	session.stand_in = null
	session.leave()
	Settings.change(_before.settings)
	var island: Dictionary = _before.island
	if not session.is_here({ island = island.size, seed = island.seed }): await world.travel(island.size, int(island.seed))
	session.settle({ island = island.size, seed = island.seed })
	session.camp_calls.set_target(_before.target)
	session.chat.lines = _before.lines
	session.changed.emit(&"chat")
	(Ui.root as GameUi).instead = page
	_show(&"result")
	print("BENCHMARK done")

func _process(_seconds: float) -> void:
	# Whoever leads their party may take them somewhere
	if state in [&"before", &"result"] and not world.session.is_in_menu(): close()
	if state != &"running": return
	# A mistake in a script ends the run without a word
	if run.beats != _step:
		_step = run.beats
		_step_at = ServerClock.here()
		_step_frames = 0
	_step_frames += 1
	if _step_frames < STUCK_FRAMES or ServerClock.here() - _step_at < STUCK: return
	run.fail()
	_finish()
