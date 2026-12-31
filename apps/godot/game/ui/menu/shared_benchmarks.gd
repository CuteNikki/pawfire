class_name SharedBenchmarks
extends ActingView
# What the benchmark found for those who have shared that, for developers

const FILE := "pawfire-benchmark-%s.txt"

# null until they are there
var _found: Variant = null
# Which one is open, and all of it
var _open := ""
var _text := ""
# What was done with that last
var _done := ""
var _is_deleting := false

func mounted() -> void:
	_read()
	watch(&"phase")
	watch_screen()

func _read() -> void:
	var answer: Variant = await Ui.game.read_benchmarks()
	has_failed = answer == null
	if answer != null: _found = answer
	rerender()

func _look_into(id: String) -> void:
	_open = "" if _open == id else id
	_text = ""
	_done = ""
	_is_deleting = false
	rerender()
	if not _open: return
	var text: String = await Ui.game.read_benchmark(id)
	if _open != id: return
	_text = text
	has_failed = text == ""
	rerender()

func _drop(id: String) -> void:
	var worked: bool = await Ui.game.drop_benchmark(id)
	# Unless they look at another one by then
	if _open == id: _open = ""
	await _read()
	has_failed = has_failed or not worked
	rerender()

func _set_deleting(on: bool) -> void:
	_is_deleting = on
	rerender()

func _copy() -> void:
	DisplayServer.clipboard_set(_text)
	_done = "Copied"
	rerender()

func _save(at: float) -> void:
	_done = await BenchmarkFile.save(_text, FILE % Time.get_datetime_string_from_unix_time(int(at / 1000)).replace(":", "-"))
	rerender()

# What a report says in the line that begins like that
static func said(start: String, begins: String) -> String:
	for line in start.split("\n"): if line.begins_with(begins): return line.trim_prefix(begins).strip_edges()
	return ""

# What it runs on, in a few words: "iPhone, Safari 27.2", or the graphics card for programs
static func device_of(start: String) -> String:
	var agent := said(start, "runs in:")
	for name: String in ["iPhone", "iPad", "Android", "Macintosh", "Windows NT", "Linux"]:
		if not agent.begins_with("Mozilla") or not name in agent: continue
		return "%s, %s" % [{ "Macintosh": "Mac", "Windows NT": "Windows" }.get(name, name), _browser_of(agent)]
	return said(start, "graphics:").get_slice(",", 0)

static func _browser_of(agent: String) -> String:
	for one: Array in [["Edg/", "Edge"], ["Firefox/", "Firefox"], ["Chrome/", "Chrome"], ["Version/", "Safari"]]:
		if one[0] in agent: return "%s %s" % [one[1], agent.get_slice(one[0], 1).get_slice(" ", 0).get_slice(".0.0", 0)]
	return "a browser"

# The sentences at its top
static func findings(start: String) -> Array: return Array(start.get_slice("\n\n", 0).split("\n")).filter(func(line: String) -> bool: return line.begins_with("- "))

func _row(one: Dictionary) -> Dictionary:
	var is_open: bool = one.id == _open
	return H.keyed(one.id, Rows.inset(H.column([
		H.row([
			H.column([
				H.text(device_of(one.start), &"Bold"),
				H.text("Build %s. %s" % [said(one.start, "Build ").get_slice(" ", 0).trim_suffix(","), ModerationCalls.moment_of(one.at)], &"Muted"),
			], 2, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE }),
			People.short(&"chevrons-up" if is_open else &"chevrons-down", "Close" if is_open else "Open", _look_into.bind(one.id)),
		], 12),
		H.column([
			findings(one.start).map(func(line: String) -> Dictionary: return H.text(line.trim_prefix("- "))),
			People.sure("Delete it for all developers?", &"trash-2", "Delete", _drop.bind(one.id), _set_deleting.bind(false)) if _is_deleting else People.buttons([
				People.small(&"copy", "Copy", _copy, { &"is_off": _text == "" }), People.small(&"download", "Save", _save.bind(one.at), { &"is_off": _text == "" }),
				People.small(&"trash-2", "Delete", _set_deleting.bind(true)),
			]),
			H.text(_done, &"Muted") if _done else null,
		], 8) if is_open else null,
	], 8)))

func render() -> Variant:
	if _found == null: return problem()
	return H.column([
		Rows.group("Benchmarks", _found.map(_row) if _found else [People.nobody("Nobody has shared one yet.")], { &"about": H.text(
			"From everyone who ran the benchmark and shared it. Nothing says who that was. They stay for 90 days.", &"Muted",
		) }),
		problem(),
	], 12)
