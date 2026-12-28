class_name BenchmarkMark
extends Control
# A short piece of a line in a graph, for telling which one it is

const LONG := 13.0

var color := &"foreground"
var is_dashed := false

func _init() -> void:
	custom_minimum_size = Vector2(LONG, BenchmarkGraph.THICK * 2)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var line := PackedVector2Array([Vector2(0, size.y / 2), Vector2(LONG, size.y / 2)])
	for piece in (BenchmarkGraph.dashes(line) if is_dashed else [line] as Array[PackedVector2Array]): draw_polyline(piece, Ui.color(color), BenchmarkGraph.THICK * 2, true)
