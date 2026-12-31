class_name BenchmarkReport
# What a run says in the end (benchmark/report.ts). A report is
#   at: when it was, machine: see Machine, settings: what the player has chosen
#   page: how large the picture is in pixels of the page, pixels: in those of the screen, sharpness: the share of them that is drawn
#   empty: how it went with nothing to do, see FrameSums, refresh: for how long the screen shows each picture then, in ms
#   scenes: { name, loads, loading, arriving: how it went right after getting there, played: and once nothing was new anymore,
#       flat: what drawing costs without waiting for the screen, computer: how busy that was, see Computer, others: how many there were, nodes, arithmetic }
#       bare: the same without anything being drawn, picture: how long a small one of its own takes, in ms, pulse: see Pulse
#       objects, pictures, shapes, heap: how many there are, and how many MB those take
#   qualities: the same scene with each of them, trials: the first one once more in other ways
#   costs: { name, saves: how much faster a frame is drawn without it, apart: how far apart the tries were }
#   trace: how the whole run went, see BenchmarkTrace, live: what showing it meanwhile took, see LiveResults
#   device: what the page's browser says at the end, see pulse.js, events: what else happened meanwhile, see Pulse
#   errors: what went wrong in the game meanwhile, stopped: { at, why }, or empty if it wasn't

# With slower screens, there are never quite as many as they show
const OF_SCREEN := 0.85
# Fewer than this in the slowest hundredth of them can be felt
const UNEVEN := 30.0
# When something changes, the game may take this long for a frame, in ms, until that feels like it stops
const STOPS := 100.0
# In how many scenes there have to be how many pauses that aren't the game's for them to be worth a word
const FOREIGN_SCENES := 3
const FOREIGN_EACH := 3
# Up to how many scenes are named that stutter
const NAMED := 3
# Browsers don't show more than this, in frames a second, on phones that save power
const SAVING := 35.0
# How much slower the same arithmetic is at the end for a device to have slowed down, and how much slower the game
const SLOWER_ARITHMETIC := 1.3
const SLOWER_GAME := 1.25
# With more frames than this in times of what the fastest screens show, they don't wait for one
const MOST_HERTZ := 540.0
const KEPT := 1.2
# Up to how many MB more on the graphics card at the end are fine
const GROWN := 100.0
# Hitches that bring more than this to the graphics card, in MB, say so
const SENT := 0.1
const TOLD_PARTS := 12
# In MB
const GIGABYTE := 1024.0
# Other programs that have this much of the graphics card on average, or of the processor, can be felt. The one that puts all windows
# on the screen always has some.
const OTHERS_CARD := 0.05
const OTHERS_PROCESSOR := 0.2
const DESKTOPS: Array[String] = ["kwin_wayland", "kwin_x11", "gnome-shell", "mutter", "Xorg", "Xwayland", "plasmashell", "Hyprland", "sway", "cosmic-comp"]
# How many of the slowest moments are told about, how many seconds of the run are in one line, and how many parts of a scene
const WORST := 8
const LINE_SECONDS := 5
const OVER_TIME := 20
# How much slower a thread may get, from 0 to 1, until that's no accident
const THREAD_SLOWER := 0.35
const CARD_SLOWER := 0.4
const TITLES := { "low": "Low", "medium": "Medium", "high": "High" }

static var _software := RegEx.create_from_string("(?i)swiftshader|llvmpipe|softpipe|basic render|software")

static func fps_of(time: float) -> float: return 1000.0 / maxf(0.001, time)

# Whether a scene doesn't feel smooth
static func is_slow(scene: Dictionary, refresh: float) -> bool: return scene.played.fps < minf(QualityKeeper.SMOOTH, fps_of(refresh) * OF_SCREEN)
# Whether it stutters, however fast it is otherwise
static func is_uneven(scene: Dictionary) -> bool: return scene.played.low < UNEVEN

static func _list(names: Array) -> String:
	return names[0] if names.size() == 1 else "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]

# What everyone should know who ran it, in plain words: what's likely wrong, and what helps. Which other programs run is only for
# the player's own eyes, so without `names_others` it only says how much they had.
static func findings(report: Dictionary, names_others := true) -> Array[String]:
	var found: Array[String] = []
	var refresh: float = report.refresh
	var scenes: Array = report.scenes
	match report.stopped.get("why", ""):
		"program": found.append("The game ended during \"%s\" the last time. Phones do that when a page needs too much memory. This is what there was by then." % report.stopped.at)
		"error": found.append("Something went wrong during \"%s\"." % report.stopped.at)
	if _software.search(report.machine.card): found.append("The game draws without your graphics card, which is many times slower. In a browser, turn on hardware acceleration in its settings.")
	if not report.machine.isSecure: found.append("This page was opened without https, where some browsers run games much slower.")
	if report.empty:
		if fps_of(refresh) < SAVING: found.append("Your device only shows %d frames a second, whatever the game does. Phones do that to save power." % roundi(fps_of(refresh)))
		if report.empty.hitch_count > 2: found.append("It stutters even while the game stands still, so something else keeps your device or browser busy.")
	var slow := scenes.filter(is_slow.bind(refresh))
	if slow:
		var worst: Dictionary = slow.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return b if b.played.fps < a.played.fps else a)
		var where := "everywhere" if slow.size() == scenes.size() else "in %d of %d scenes" % [slow.size(), scenes.size()]
		var helps := "Auto would lower the quality there by itself." if report.settings[&"auto_quality"] else "A lower quality would help."
		found.append("It doesn't run smoothly %s, least of all in \"%s\". %s" % [where, worst.name, helps])
	var uneven := scenes.filter(func(scene: Dictionary) -> bool: return is_uneven(scene) and not is_slow(scene, refresh))
	if uneven:
		var names := uneven.slice(0, NAMED).map(func(scene: Dictionary) -> String: return "\"%s\"" % scene.name)
		if uneven.size() > NAMED: names.append("%d more" % (uneven.size() - NAMED))
		found.append("It's fast enough, but stutters in %s." % _list(names))
	_add_stops(report, found)
	var paused := scenes.filter(func(scene: Dictionary) -> bool: return scene.played.foreign >= FOREIGN_EACH)
	if paused.size() >= FOREIGN_SCENES:
		found.append("There are short pauses in %d of %d scenes that don't come from the game. Something else on your device was busy, so close other programs and tabs and run it again." % [paused.size(), scenes.size()])
	var making: Array = (scenes + report.qualities).filter(func(scene: Dictionary) -> bool: return scene.played.get("making", 0) >= FOREIGN_EACH)
	if making: found.append("Your graphics card needs new shaders when the quality or the season changes, and can't draw while it makes them. The game stutters for some seconds then.")
	_find_others(report, found, names_others)
	_compare_ends(scenes, found)
	_compare_threads(report, found)
	_find_slow_card(report, found)
	return found

# Whether it was only the thread that the game runs in, or all of the device
static func _compare_threads(report: Dictionary, found: Array[String]) -> void:
	var drops := Pulse.drops(report.get("trace", []).filter(func(point: Dictionary) -> bool: return point.scene != BenchmarkRun.BUSY))
	if drops.get("main", 0.0) < THREAD_SLOWER or not drops.has("other"): return
	var also := "Another thread slowed down too, by %d%%, so it's the whole device." if drops.other >= THREAD_SLOWER else "Another thread only slowed down by %d%%, so it isn't the whole device."
	found.append("The game's thread was up to %d%% slower at times. %s" % [roundi(drops.main * 100), also % roundi(drops.other * 100)])

# Phones turn the graphics card down for a while, whatever the game draws
static func _find_slow_card(report: Dictionary, found: Array[String]) -> void:
	var points: Array = report.get("trace", [])
	var less: float = Pulse.drops(points).get("card", 0.0)
	if less < CARD_SLOWER: return
	var line := Array(BenchmarkTrace.line(points, ["pulse", "card"])).filter(func(speed: float) -> bool: return not is_nan(speed))
	var half: float = line.max() * (1.0 - CARD_SLOWER)
	var slow := line.filter(func(speed: float) -> bool: return speed < half).size()
	found.append("Your graphics card ran up to %d%% slower for %d%% of the time, whatever the game drew. %s" % [roundi(less * 100), roundi(100.0 * slow / line.size()),
		"Phones turn it down to save power or to stay cool." if report.machine.touch else "Something else used it too, or it was saving power."])

# Which programs besides the game used the graphics card, and how much of it on average
static func others_of(report: Dictionary) -> Dictionary:
	return Computer.average(report.get("trace", []).map(func(point: Dictionary) -> Dictionary: return point.computer)).get("others", {})

static func _find_others(report: Dictionary, found: Array[String], names_others: bool) -> void:
	var others := others_of(report)
	var names := others.keys().filter(func(one: String) -> bool: return others[one] >= OTHERS_CARD and not _is_desktop(one))
	names.sort_custom(func(a: String, b: String) -> bool: return others[a] > others[b])
	var says := names.map(func(one: String) -> String: return "%s (%d%%)" % [ProgramNames.name_of(one) if names_others else "another program", roundi(others[one] * 100)])
	if names: found.append("%s used your graphics card too, so the game got less of it. Close %s for a better result." % [_sentence(_list(says)), "them" if names.size() > 1 else "it"])
	var known: Array = report.scenes.map(func(scene: Dictionary) -> Dictionary: return scene.get("computer", {})).filter(func(now: Dictionary) -> bool: return now.has("all") and now.has("threads"))
	var rest := FrameSums.mean(known.map(func(now: Dictionary) -> float: return now.all - now.threads / report.machine.threads))
	if rest >= OTHERS_PROCESSOR: found.append("Other programs had %d%% of your processor meanwhile. Close them for a better result." % roundi(rest * 100))

static func _is_desktop(file: String) -> bool: return file.get_file() in DESKTOPS
static func _sentence(words: String) -> String: return words.left(1).to_upper() + words.substr(1) if words.begins_with("another") else words

# The longest frames of the whole run, but for those while an island was made: { what, hitch }
static func worst(report: Dictionary, count := WORST) -> Array:
	var all := []
	for scene: Dictionary in report.scenes + report.qualities.map(func(one: Dictionary) -> Dictionary: return one.merged({ name = "%s quality" % TITLES[one.name] }, true)):
		if not scene.loads: for hitch: Dictionary in scene.arriving.hitches: all.append({ what = "at the beginning of \"%s\"" % scene.name, hitch = hitch })
		for hitch: Dictionary in scene.played.hitches: all.append({ what = "in \"%s\"" % scene.name, hitch = hitch })
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.hitch.gap > b.hitch.gap)
	return all.slice(0, count)

# What most of a long frame was for
static func cause_of(hitch: Dictionary) -> StringName:
	if hitch.scripts + hitch.drawing < hitch.gap * FrameSums.OWN: return &"shaders" if hitch.get("shaders", false) else &"other"
	return &"drawing" if hitch.drawing > hitch.scripts else &"game"

static func _add_stops(report: Dictionary, found: Array[String]) -> void:
	var changes := []
	for scene: Dictionary in report.scenes: if not scene.loads: changes.append(["\"%s\"" % scene.name, scene.arriving.slowest])
	for scene: Dictionary in report.qualities: changes.append(["the change to %s quality" % scene.name, scene.arriving.slowest])
	changes = changes.filter(func(change: Array) -> bool: return change[1] >= STOPS)
	if not changes: return
	var longest: Array = changes.reduce(func(a: Array, b: Array) -> Array: return b if b[1] > a[1] else a)
	found.append("The game stops for a moment when a lot changes at once: %s %d ms at the beginning of %s." % ["%d times, for up to" % changes.size() if changes.size() > 1 else "once, for", roundi(longest[1]), longest[0]])

static func _compare_ends(scenes: Array, found: Array[String]) -> void:
	if scenes.size() < 2 or scenes[-1].name != scenes[0].name + BenchmarkScenes.AGAIN: return
	var first: Dictionary = scenes[0]
	var last: Dictionary = scenes[-1]
	if last.arithmetic > first.arithmetic * SLOWER_ARITHMETIC and last.flat.all > first.flat.all * SLOWER_GAME: found.append("Your device got slower along the way: the same arithmetic took %.1f times as long at the end." % (last.arithmetic / first.arithmetic))
	var more: float = last.played.memory - first.played.memory
	if more > GROWN: found.append("The game needed %d MB more on the graphics card at the end." % roundi(more))

# --- All of it as text, for whoever looks into it

static func _ms(time: float) -> String: return ("%.1f ms" if time < 100 else "%.0f ms") % time
static func _thousands(count: float) -> String: return "%dk" % roundi(count / 1000)

# Columns of numbers, each as wide as it has to be, with the names at the end
static func _table(rows: Array) -> Array[String]:
	var lines: Array[String] = []
	for row: Array in rows:
		var cells := PackedStringArray()
		for column: int in row.size():
			var wide: int = rows.map(func(one: Array) -> int: return one[column].length()).max()
			cells.append(row[column] if column == row.size() - 1 else String(row[column]).lpad(wide))
		lines.append("  ".join(cells))
	return lines

static func _parts(parts: Array, most: int) -> String: return ", ".join(parts.slice(0, most).map(func(part: Array) -> String: return "%s %.2f" % part))

static func _row(scene: Dictionary) -> Array:
	var played: Dictionary = scene.played
	return [
		"%.0f" % played.fps, "%.0f" % played.low, "%.1f" % played.middle, "%.1f" % played.slowest, "loading" if scene.loads else "%.1f" % scene.arriving.slowest if scene.arriving.slowest else "-",
		str(played.hitch_count), "%.1f" % played.scripts, "%.1f" % played.drawing, "%.1f" % scene.flat.all, "%.0f" % played.calls,
		_thousands(played.triangles), "%.0f" % played.memory, scene.name,
	]
const HEAD: Array[String] = ["FPS", "1% low", "middle", "worst", "at first", "hitches", "scripts", "drawing", "flat", "calls", "triangles", "MB"]

static func _hitch(what: String, count: int, hitch: Dictionary) -> String:
	return "%s (%d): %s at %.1f s, scripts %s, drawing %s: %s%s" % [what, count, _ms(hitch.gap), hitch.at / 1000, _ms(hitch.scripts), _ms(hitch.drawing), _parts(hitch.most, 3), _brings(hitch)]
static func _brings(hitch: Dictionary) -> String:
	return (", %.1f MB sent to the graphics card" % hitch.sent if hitch.sent >= SENT else "") + (", %d nodes made" % hitch.made if hitch.made else "")

# { computer } as text, or null if nobody knows
static func _describe_computer(now: Dictionary) -> Variant:
	var parts := []
	if now.has("main"): parts.append("main thread %d%% busy, %.1f threads' work in all, %d%% of the computer with all other programs" % [roundi(now.main * 100), now.threads, roundi(now.all * 100)])
	if now.has("heat"): parts.append("processor %d °C" % roundi(now.heat))
	if now.has("memory"): parts.append("%d MB of RAM" % roundi(now.memory) + (", %.1f of %d GB with all other programs" % [now.used / GIGABYTE, Computer.built_in(now.room)] if now.has("room") else ""))
	var card: Dictionary = now.get("card", {})
	var says := { "busy": 100.0, "heat": 1.0, "clock": 1.0, "power": 1.0, "memory": 1.0 }
	var units := { "busy": "%d%% busy", "heat": "%d °C", "clock": "%d MHz", "power": "%d W", "memory": "%d MB in use" }
	var told: Array = units.keys().filter(func(part: String) -> bool: return card.has(part)).map(func(part: String) -> String: return units[part] % roundi(card[part] * says[part]))
	if told: parts.append("graphics card with all other programs " + ", ".join(told))
	if now.has("own"): parts.append("the game's part of it %d%%, and %d MB" % [roundi(now.own.busy * 100), roundi(now.own.memory)])
	if now.get("others"): parts.append("others using the graphics card: " + _shares(now.others))
	return "computer: " + "; ".join(parts) if parts else null

# Without their names, as this is for others
static func _shares(others: Dictionary) -> String:
	var names := others.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return others[a] > others[b])
	return ", ".join(names.map(func(one: String) -> String: return "%s: %.1f%%" % ["the desktop" if _is_desktop(one) else "another program", others[one] * 100]))

static func _numbers(values: Array) -> String: return " ".join(values.map(func(value: float) -> String: return "%.1f" % value))
# The same in fewer parts, each with the most there was
static func _fewer(line: PackedFloat32Array, count: int) -> Array:
	var each := maxi(1, ceili(float(line.size()) / count))
	return range(0, line.size(), each).map(func(at: int) -> float: return BenchmarkTrace.most(line.slice(at, at + each)))

# How many digits after the point, for columns that need any
const DIGITS := { "worst": 1, "copy": 1, "asks": 2, "behind": 1, "waits": 1, "late": 1 }

# How fast the device was by itself during a scene, or null if nobody knows
static func _describe_pulse(scene: Dictionary) -> Variant:
	var now: Dictionary = scene.get("pulse", {})
	var says := {
		"main": "game's thread %.0f", "other": "another thread %.0f", "card": "graphics card %.0f", "copy": "copying memory %.1f GB/s", "asks": "an answer from the graphics process %.2f ms", "behind": "it's behind by %.1f ms",
		"waits": "pictures begin %.1f ms late", "late": "the other thread's clock %.1f ms late", "battery": "battery %.2f",
	}
	var parts := says.keys().filter(func(part: String) -> bool: return now.has(part)).map(func(part: String) -> String: return says[part] % now[part])
	if scene.get("picture"): parts.append("the same small picture %.2f ms" % scene.picture)
	return "device: " + "; ".join(parts) if parts else null

# The whole run in lines of a few seconds, without what nobody knew
static func _describe_trace(points: Array) -> Array[String]:
	var ways := {
		"FPS": ["fps"], "worst": ["worst"], "GPU %": ["computer", "card", "busy"], "GPU °C": ["computer", "card", "heat"], "MHz": ["computer", "card", "clock"], "W": ["computer", "card", "power"],
		"main": ["pulse", "main"], "other": ["pulse", "other"], "card": ["pulse", "card"], "copy": ["pulse", "copy"], "asks": ["pulse", "asks"], "behind": ["pulse", "behind"], "waits": ["pulse", "waits"], "late": ["pulse", "late"],
		"CPU %": ["computer", "all"], "CPU °C": ["computer", "heat"], "RAM": ["computer", "memory"], "VRAM": ["memory"],
	}
	if BenchmarkTrace.is_known(BenchmarkTrace.line(points, ["computer", "own", "memory"])): ways["VRAM"] = ["computer", "own", "memory"]
	var rows: Array = [["s"], []]
	var columns := []
	for title: String in ways:
		var line := BenchmarkTrace.line(points, ways[title])
		if BenchmarkTrace.is_known(line): columns.append([title, line])
	rows = [["s"] + columns.map(func(column: Array) -> String: return column[0]) + ["scene"]]
	var from := 0
	while from < points.size():
		# Each line is about one scene, however short that was
		var until := from + 1
		while until < mini(points.size(), from + LINE_SECONDS) and points[until].scene == points[from].scene: until += 1
		var cells := ["%.0f" % points[until - 1].at]
		for column: Array in columns:
			var known := Array(column[1].slice(from, until)).filter(func(value: float) -> bool: return not is_nan(value))
			var value: float = (known.max() if column[0] == "worst" else FrameSums.mean(known)) * (100.0 if column[0].ends_with("%") else 1.0) if known else 0.0
			cells.append(("%.*f" % [DIGITS.get(column[0], 0), value]) if known else "-")
		rows.append(cells + [points[from].scene])
		from = until
	return _table(rows)

# `is_kept` if frames wait for the screen
static func _describe(scene: Dictionary, is_kept: bool) -> Array:
	var played: Dictionary = scene.played
	var stays: Array = played.stays.filter(func(one: Array) -> bool: return one[1] >= 0.005).map(func(one: Array) -> String: return "%d: %d%%" % [one[0], roundi(one[1] * 100)])
	return [
		"", "## " + scene.name,
		"%d frames, refreshes per frame %s" % [played.frames, ", ".join(stays)] if is_kept else "%d frames" % played.frames,
		"without waiting for the screen %s to draw a frame, of which the processor %s%s; arithmetic %.2f ms" % [_ms(scene.flat.all), _ms(scene.flat.busy), "; graphics card %s" % _ms(played.card) if played.card else "", scene.arithmetic],
		"%d calls (%d for the interface), %s triangles (%s for shadows), %d nodes, %d others" % [roundi(played.calls), roundi(played.interface_calls), _thousands(played.triangles), _thousands(played.shadow_triangles), scene.nodes, scene.others],
		_describe_computer(scene.get("computer", {})),
		_describe_pulse(scene),
		"without drawing anything %s; %d objects, %.0f MB of pictures, %.0f MB of shapes, %.0f MB for the game" % [_ms(scene.bare), scene.objects, scene.pictures, scene.shapes, scene.heap] if scene.get("bare") else null,
		"scripts: " + _parts(played.parts, TOLD_PARTS),
		"slowest frames over time: " + _numbers(_fewer(played.line, OVER_TIME)),
		"making the island took %s" % _ms(scene.loading) if scene.loading else null,
		scene.arriving.hitches.map(func(hitch: Dictionary) -> String: return _hitch("arriving", scene.arriving.hitch_count, hitch)),
		"%d of %d hitches aren't the game's" % [played.foreign, played.hitch_count] if played.foreign else null,
		"%d of %d hitches came while new shaders were made" % [played.making, played.hitch_count] if played.get("making", 0) else null,
		played.hitches.map(func(hitch: Dictionary) -> String: return _hitch("hitch", played.hitch_count, hitch)),
	]

# Only what has something to do with how it runs
static func _describe_settings(settings: Dictionary) -> String:
	var names: Array = Settings.GRAPHICS + ([&"frames", &"field_of_view", &"names", &"less_motion", &"text_size"] as Array[StringName])
	return ("Auto, now with " if settings[&"auto_quality"] else "") + ", ".join(names.map(func(name: StringName) -> String: return "%s %s" % [name, settings[name]]))

static func _describe_device(machine: Dictionary) -> PackedStringArray:
	var parts := PackedStringArray([machine.processor] if machine.processor else [])
	parts.append("%d threads" % machine.threads)
	# Browsers never tell about more than a few of them, and some not at all
	if machine.memory: parts.append("%d GB%s" % [machine.memory, " or more" if machine.is_page else ""])
	parts.append("touch" if machine.touch else "mouse")
	if machine.is_page: parts.append("https" if machine.isSecure else "NOT https")
	return parts

static func text(report: Dictionary) -> String:
	var machine: Dictionary = report.machine
	var loading: Dictionary = machine.loading
	var lines: Array = [
		"# Pawfire benchmark (Godot), %s UTC" % report.at, machine.build,
		"ended early at \"%s\": %s%s" % [report.stopped.at, report.stopped.why, ", last seen at " + report.stopped.last if report.stopped.get("last") else ""] if report.stopped else null,
		findings(report, false).map(func(one: String) -> String: return "- " + one),
		report.errors.map(func(one: String) -> String: return "error: " + one),
		"", "runs in: " + machine.program, "graphics: %s, %s%s" % [machine.card, machine.api, ", driver " + machine.driver if machine.get("driver") else ""],
		"computer: " + ", ".join(_describe_device(machine)),
		"screen: %dx%d at %.2f, %.0f Hz, game %dx%d, drawn with %dx%d" % [machine.screen[0], machine.screen[1], machine.ratio, machine.get("hertz", 0.0) if machine.get("hertz") else fps_of(report.refresh), report.page[0], report.page[1], roundi(report.pixels[0] * report.sharpness), roundi(report.pixels[1] * report.sharpness)],
		"settings: " + _describe_settings(report.settings),
		"for the benchmark: VSync off and no limit, so there are as many frames as the %s; the quality stays as chosen" % ("browser lets the game draw" if OS.has_feature("web") else "computer can draw"),
		"used the graphics card too, on average: " + _shares(others_of(report)) if others_of(report) else null,
		"loading: " + ("engine began after %s, island there after %s, %d files, %.1f MB loaded" % [_ms(loading.engine), _ms(loading.island), loading.files, loading.loaded] if machine.is_page else "island there after %s" % _ms(loading.island)),
		"shaders: %d made beforehand in %s, the longest wait for one %s, %d only once they were needed, %d of those not known before" % [machine.shaders.get("count", 0), _ms(machine.shaders.get("took", 0)), _ms(machine.shaders.get("longest", 0)), machine.shaders.get("made", 0), machine.shaders.get("unknown", 0)] if machine.get("shaders") else null,
		machine.shaders.get("apart", []).map(func(one: String) -> String: return "not known: " + one) if machine.get("shaders") else null,
		"browser: " + ", ".join(report.device.keys().map(func(part: String) -> String: return "%s %s" % [part, report.device[part]])) if report.get("device") else null,
		"memory for the game: %d MB in the end" % report.heap if report.get("heap") else null,
		"game standing still: %.0f FPS, 1%% low %.0f, worst %s, %d hitches" % [report.empty.fps, report.empty.low, _ms(report.empty.slowest), report.empty.hitch_count] if report.empty else null,
		"", "Times in ms. At first: the worst frame right after getting there. Drawing: until the graphics card was told. Flat: a frame drawn without waiting for the screen, until the graphics card is done. Steps: what goes on over several frames, and what the benchmark itself changes.",
		_table([HEAD + (["scene"] as Array[String])] + report.scenes.map(_row)),
		["", _table([HEAD + (["quality"] as Array[String])] + report.qualities.map(_row))] if report.qualities else null,
		["", _table([HEAD + (["once more in other ways"] as Array[String])] + report.trials.map(_row))] if report.get("trials") else null,
	]
	var slowest := worst(report)
	if slowest: lines.append_array(["", "The longest frames of the whole run:", _table(slowest.map(func(one: Dictionary) -> Array:
		var hitch: Dictionary = one.hitch
		var why: String = { &"other": "not the game's", &"shaders": "while new shaders were made", &"drawing": "drawing %s" % _ms(hitch.drawing), &"game": "scripts %s: %s" % [_ms(hitch.scripts), _parts(hitch.most, 1)] }[cause_of(hitch)]
		return [_ms(hitch.gap), "%s, %s%s" % [one.what, why, _brings(hitch)]]))])
	if report.get("trace"): lines.append_array(["", "How the whole run went, in up to %d seconds of a scene at a time, and until when:" % LINE_SECONDS, _describe_trace(report.trace),
		"main and other: how many million steps a second the game's thread and another one do, card: how many thousand million the graphics card does, copy: how many GB a second the other one copies, asks: how long an answer from the graphics process takes, behind: until it has drawn everything, waits: how late pictures begin, late: the other thread's clock"
			if BenchmarkTrace.is_known(BenchmarkTrace.line(report.trace, ["pulse", "main"])) else null])
	if report.get("events"): lines.append_array(["", "What else happened meanwhile:", report.events.map(func(one: Dictionary) -> String: return "%.0f s, %s: %s" % [one.at, one.scene, one.what])])
	var live: Dictionary = report.get("live", {})
	if live.get("times"): lines.append("showing this meanwhile took %.2f ms, %d times" % [live.spent / 1000.0 / live.times, live.times])
	if report.costs:
		var is_more := func(cost: Dictionary) -> bool: return cost.name in LeaveOut.MORE
		var costs: Array = report.costs.filter(func(cost: Dictionary) -> bool: return not is_more.call(cost))
		costs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saves > b.saves)
		lines.append_array(["", "What drawing a frame saves without, in ms, and how far apart the tries were:"])
		lines.append(_table([["saves", "apart", "part"]] + costs.map(func(cost: Dictionary) -> Array: return ["%.2f" % cost.saves, "%.2f" % cost.apart, cost.name])))
		lines.append_array(report.costs.filter(is_more).map(func(cost: Dictionary) -> String: return "%s take %.2f ms longer, and the tries were %.2f apart" % [cost.name, -cost.saves, cost.apart]))
	var is_kept := fps_of(report.refresh) < KEPT * maxf(MOST_HERTZ, machine.get("hertz", 0.0))
	lines.append(report.scenes.map(_describe.bind(is_kept)))
	for scene: Dictionary in report.qualities: lines.append(_describe(scene.merged({ name = "Quality: " + scene.name }, true), is_kept))
	lines.append(report.get("trials", []).map(_describe.bind(is_kept)))
	return "\n".join(_flat(lines))

static func _flat(lines: Array) -> PackedStringArray:
	var all := PackedStringArray()
	for line: Variant in lines:
		if line is Array or line is PackedStringArray: all.append_array(_flat(line))
		elif line != null: all.append(line)
	return all
