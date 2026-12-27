class_name BenchmarkGraph
extends Control
# A graph in the results of the benchmark: `bars` for how long frames took, or `lines` for anything else, each as [values, color].
# `end` is how much its upper edge is, in this `unit`. What it's about is told next to it.

const HIGH := 32.0
const THICK := 1.5
# How large its end is written into the corner
const LETTERS := 10
# How far that is from the edge, and how much room it has with that
const ASIDE := 4.0
const WRITTEN := 44.0
# What's drawn of each bar's room, the rest is between them
const FILLED := 0.75
# Frames that take this many times as long as usual stand out
const SLOW := 2.0

var bars := PackedFloat32Array():
	set(value):
		bars = value
		queue_redraw()
var lines := []:
	set(value):
		lines = value
		queue_redraw()
var end := 1.0
var unit := "ms"

func _init() -> void:
	custom_minimum_size = Vector2(0, HIGH)
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var room := draw_ground(self, Rect2(Vector2.ZERO, size), end, unit)
	if bars: draw_bars(self, room, bars, bars.size(), end)
	for one: Array in lines:
		for piece in _pieces(one[0], room):
			if piece.size() > 1: draw_polyline(piece, Ui.color(one[1]), THICK, true)
			else: draw_circle(piece[0], THICK, Ui.color(one[1]))

func _pieces(values: PackedFloat32Array, room: Rect2) -> Array[PackedVector2Array]:
	var all: Array[PackedVector2Array] = []
	var is_open := false
	for i in values.size():
		var is_known := not is_nan(values[i])
		if is_known:
			if not is_open: all.append(PackedVector2Array())
			all[-1].append(room.position + Vector2(room.size.x * i / maxf(1, values.size() - 1), THICK + (room.size.y - 2 * THICK) * (1 - minf(1, values[i] / end))))
		is_open = is_known
	return all

# Returns the room next to what's written there, as nothing should go through that
static func draw_ground(on: Control, room: Rect2, its_end: float, its_unit: String) -> Rect2:
	on.draw_style_box(UiTheme.box(Ui.color(&"muted"), 3), room)
	var font := on.get_theme_font(&"font", &"Small")
	on.draw_string(font, room.position + Vector2(ASIDE, font.get_ascent(LETTERS) + 1), ("%s %s" % [String.num(its_end, 1).trim_suffix(".0"), its_unit]).strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Ui.color(&"muted-foreground"))
	return room.grow_individual(-WRITTEN, 0, 0, 0)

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
		into.append(Vector2(x, room.end.y))
		into.append(Vector2(x, room.end.y - minf(1, value / its_end) * room.size.y))
	if even: on.draw_multiline(even, Ui.color(&"input"), wide * FILLED)
	if slow: on.draw_multiline(slow, Ui.color(&"primary"), wide * FILLED)
