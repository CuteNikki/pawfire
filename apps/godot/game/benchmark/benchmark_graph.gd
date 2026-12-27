class_name BenchmarkGraph
extends Control
# A graph in the results of the benchmark: `bars` for how long frames took, or `lines` for anything else, each as [values, color],
# with those after the first one dashed. `end` is how much its upper edge is, in this `unit`, and `seconds` how long all of it was.
# Longer bars than that are cut off, and marked. `spans` says which scene was when: { from, to } from 0 to 1, and its number.
# What it's about is told next to it.

const HIGH := 32.0
const THICK := 1.5
# How large its end is written into the corner, and everything below it
const LETTERS := 10
# How far that is from the edge, and how much room it has with that at least
const ASIDE := 4.0
const WRITTEN := 44.0
# How high a line below it is
const LINE := 14.0
# What's drawn of each bar's room, the rest is between them
const FILLED := 0.75
# Frames that take this many times as long as usual stand out
const SLOW := 2.0
# How high the mark is on those that are cut off, with the gap below it
const CUT := Vector2(3, 2)
# How long dashes are, and the gaps between them
const DASH := 5.0
const GAP := 3.0
# How much of the color of the ground every other scene has
const SHADE := 0.6

var bars := PackedFloat32Array():
	set(value):
		bars = value
		queue_redraw()
var lines := []:
	set(value):
		lines = value
		queue_redraw()
# Where the values of lines are, from 0 to 1, if they aren't all as far apart
var places := PackedFloat32Array()
var end := 1.0
var unit := "ms"
var seconds := 0.0:
	set(value):
		seconds = value
		_make_room()
var spans := []:
	set(value):
		spans = value
		_make_room()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_make_room()

func _make_room() -> void:
	custom_minimum_size = Vector2(0, HIGH + LINE * (int(seconds > 0) + int(not spans.is_empty())))
	queue_redraw()

func _draw() -> void:
	var room := draw_ground(self, Rect2(0, 0, size.x, HIGH), end, unit)
	var below := HIGH
	if spans:
		_draw_spans(room)
		below += LINE
	if seconds > 0:
		_write("0:00", room.position.x, below, HORIZONTAL_ALIGNMENT_LEFT)
		_write("%d:%02d" % [int(seconds) / 60, int(seconds) % 60], room.end.x, below, HORIZONTAL_ALIGNMENT_RIGHT)
	if bars: draw_bars(self, room, bars, bars.size(), end)
	for i in lines.size():
		for piece in _pieces(lines[i][0], room):
			var color := Ui.color(lines[i][1])
			if piece.size() < 2: draw_circle(piece[0], THICK, color)
			elif i: for dash in dashes(piece): draw_polyline(dash, color, THICK, true)
			else: draw_polyline(piece, color, THICK, true)

# Every other scene is a bit darker, with its number below, unless that would touch the one before
func _draw_spans(room: Rect2) -> void:
	var font := get_theme_font(&"font", &"Small")
	var written_to := -INF
	for i in spans.size():
		var from: float = room.position.x + spans[i].from * room.size.x
		var wide: float = (spans[i].to - spans[i].from) * room.size.x
		if i % 2: draw_rect(Rect2(from, 0, wide, HIGH), Color(Ui.color(&"input"), SHADE))
		var number := str(spans[i].number) if spans[i].number else ""
		var half := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x / 2
		var middle := from + wide / 2
		if not number or middle - half < written_to + ASIDE: continue
		_write(number, middle - half, HIGH, HORIZONTAL_ALIGNMENT_LEFT)
		written_to = middle + half

# With one of its sides there
func _write(words: String, x: float, y: float, side: HorizontalAlignment) -> void:
	var font := get_theme_font(&"font", &"Small")
	if side == HORIZONTAL_ALIGNMENT_RIGHT: x -= font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
	draw_string(font, Vector2(x, y + font.get_ascent(LETTERS) + 1), words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Ui.color(&"muted-foreground"))

func _pieces(values: PackedFloat32Array, room: Rect2) -> Array[PackedVector2Array]:
	var all: Array[PackedVector2Array] = []
	var is_open := false
	for i in values.size():
		var is_known := not is_nan(values[i])
		if is_known:
			if not is_open: all.append(PackedVector2Array())
			var place := places[i] if places else i / maxf(1, values.size() - 1)
			all[-1].append(room.position + Vector2(room.size.x * place, THICK + (room.size.y - 2 * THICK) * (1 - minf(1, values[i] / end))))
		is_open = is_known
	return all

# Cuts a line into dashes, around its corners
static func dashes(line: PackedVector2Array) -> Array[PackedVector2Array]:
	var all: Array[PackedVector2Array] = [PackedVector2Array([line[0]])]
	var is_drawn := true
	var left := DASH
	for i in range(1, line.size()):
		var from := line[i - 1]
		while from.distance_to(line[i]) > left:
			from = from.move_toward(line[i], left)
			if is_drawn: all[-1].append(from)
			else: all.append(PackedVector2Array([from]))
			is_drawn = not is_drawn
			left = DASH if is_drawn else GAP
		left -= from.distance_to(line[i])
		if is_drawn: all[-1].append(line[i])
	return all.filter(func(dash: PackedVector2Array) -> bool: return dash.size() > 1)

# An end that bars fit under, but for those that are far longer than usual
static func end_for(values: PackedFloat32Array) -> float:
	const USUAL := 4.0
	return RunGraph.even_end(maxf(0.1, minf(BenchmarkTrace.most(values), FrameSums.middle(Array(values)) * USUAL)))

# Returns the room next to what's written there, as nothing should go through that
static func draw_ground(on: Control, room: Rect2, its_end: float, its_unit: String) -> Rect2:
	on.draw_style_box(UiTheme.box(Ui.color(&"muted"), 3), room)
	var font := on.get_theme_font(&"font", &"Small")
	var words := ("%s %s" % [String.num(its_end, 1).trim_suffix(".0"), its_unit]).strip_edges()
	on.draw_string(font, room.position + Vector2(ASIDE, font.get_ascent(LETTERS) + 1), words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Ui.color(&"muted-foreground"))
	return room.grow_individual(-maxf(WRITTEN, ceilf(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x) + 2 * ASIDE), 0, 0, 0)

# The last ones at the right, with room for `count` of them. They are all drawn at once, but for those that stand out.
static func draw_bars(on: Control, room: Rect2, values: PackedFloat32Array, count: int, its_end: float) -> void:
	var wide := room.size.x / count
	var usual := FrameSums.middle(Array(values))
	var even := PackedVector2Array()
	var slow := PackedVector2Array()
	for i in mini(count, values.size()):
		var value := values[values.size() - 1 - i]
		var x := room.end.x - (i + 0.5) * wide
		var into := slow if value > usual * SLOW else even
		var top := room.end.y - minf(1, value / its_end) * room.size.y
		if value > its_end:
			into.append_array([Vector2(x, top + CUT.x), Vector2(x, top)])
			top += CUT.x + CUT.y
		into.append_array([Vector2(x, room.end.y), Vector2(x, top)])
	if even: on.draw_multiline(even, Ui.color(&"input"), wide * FILLED)
	if slow: on.draw_multiline(slow, Ui.color(&"primary"), wide * FILLED)
