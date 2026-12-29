class_name RunGraph
extends Control
# A graph of how well the game ran over the last minutes, for as long as its numbers were shown. What its lines are is told by the
# numbers next to it, which have their colors.

# How far back it goes, in seconds, and from when on there's a hole instead of a line between two of them
const SPAN := 120.0
const HOLE := 3.0
# Every graph has lines of the same unit, and goes up to at least this much
const GRAPHS: Dictionary[StringName, Dictionary] = {
	&"work": { lines = [&"processor", &"card"] as Array[StringName], unit = "ms", least = 2.0 },
	&"ping": { lines = [&"ping"] as Array[StringName], unit = "ms", least = 10.0 },
	&"memory": { lines = [&"vram", &"ram"] as Array[StringName], unit = "MB", least = 100.0 },
}
const COLORS: Array[StringName] = [&"graph-first", &"graph-second"]
# What's more than so many times the usual is a spike. Those only reach the top, or they'd flatten everything else.
const SPIKE := 2.0
# That many of the last ones are what's usual by now, if that's more than it was before
const LATELY := 10
# Where a graph may end, times whatever power of ten it takes
const ENDS: Array[float] = [1.0, 1.5, 2.0, 3.0, 5.0, 7.5, 10.0]
const THICK := 1.5
const HIGH := 32.0
# How large its end is written into the corner
const LETTERS := 10

static var times := PackedFloat64Array()
# As many as there are times, with NAN for what nobody knew then
static var values: Dictionary[StringName, PackedFloat32Array] = {}

var graph := &"ping"
# The newest of the times when it was last drawn, as there's nothing new in between
var _drawn := 0.0

static func clear() -> void:
	times.clear()
	values.clear()

# `at` is in seconds. What isn't in `now` or is below 0 is unknown.
static func note(at: float, now: Dictionary) -> void:
	var old := 0
	while old < times.size() and times[old] < at - SPAN: old += 1
	times = times.slice(old)
	times.append(at)
	for one: Dictionary in GRAPHS.values():
		for line: StringName in one.lines:
			var all := values.get(line, PackedFloat32Array()).slice(old) as PackedFloat32Array
			while all.size() < times.size() - 1: all.append(NAN)
			var value: float = now.get(line, -1.0)
			all.append(value if value >= 0 else NAN)
			values[line] = all

# As if it had never been known, for what is found out in a better way from now on
static func forget(line: StringName) -> void: values.erase(line)

# Those of a graph that anything is known about. Browsers don't tell all of it.
static func known(of: StringName) -> Array[StringName]:
	var some: Array[StringName] = []
	for line: StringName in GRAPHS[of].lines:
		for value in values.get(line, PackedFloat32Array()) as PackedFloat32Array:
			if is_nan(value): continue
			some.append(line)
			break
	return some

# How much the upper end of a graph is
static func end_of(of: StringName) -> float:
	var most: float = GRAPHS[of].least
	for line: StringName in GRAPHS[of].lines:
		var there := PackedFloat32Array(Array(values.get(line, PackedFloat32Array())).filter(func(value: float) -> bool: return not is_nan(value)))
		if not there: continue
		var usual := maxf(_middle(there), _middle(there.slice(-LATELY)))
		for value in there: if value > most and value <= usual * SPIKE: most = value
	return even_end(most)

static func _middle(some: PackedFloat32Array) -> float:
	var sorted := some.duplicate()
	sorted.sort()
	return sorted[sorted.size() >> 1]

# The next even number that a graph can end at
static func even_end(most: float) -> float:
	var power := pow(10, floorf(log(most) / log(10) + 0.0001))
	for end in ENDS: if end * power >= most - 0.0001: return end * power
	return most

# Each line of a graph keeps its color, whichever others there are
static func color_of(of: StringName, line: StringName) -> Color: return Ui.color(COLORS[GRAPHS[of].lines.find(line)])

# Where a line goes within this much room, in pieces where it has holes
static func pieces(line: StringName, end: float, room: Vector2, at: float) -> Array[PackedVector2Array]:
	var all: Array[PackedVector2Array] = []
	var there: PackedFloat32Array = values.get(line, PackedFloat32Array())
	var before := -INF
	for i in there.size():
		if is_nan(there[i]): continue
		if times[i] - before > HOLE: all.append(PackedVector2Array())
		before = times[i]
		all[-1].append(Vector2(room.x * (1 - (at - times[i]) / SPAN), THICK + (room.y - 2 * THICK) * maxf(0, 1 - there[i] / end)))
	return all

func _init() -> void:
	custom_minimum_size = Vector2(0, HIGH)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_seconds: float) -> void: if times and times[-1] != _drawn: queue_redraw()

func _draw() -> void:
	draw_style_box(UiTheme.box(Ui.color(&"muted"), 3), Rect2(Vector2.ZERO, size))
	if not times: return
	_drawn = times[-1]
	var end := end_of(graph)
	var font := get_theme_font(&"font", &"Small")
	draw_string(font, Vector2(4, font.get_ascent(LETTERS) + 1), "%s %s" % [String.num(end, 1).trim_suffix(".0"), GRAPHS[graph].unit], HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Ui.color(&"muted-foreground"))
	for line in known(graph):
		for piece in pieces(line, end, size, _drawn):
			if piece.size() > 1: draw_polyline(piece, color_of(graph, line), THICK, true)
			else: draw_circle(piece[0], THICK, color_of(graph, line))
