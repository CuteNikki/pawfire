class_name LiveResults
extends Control
# How the benchmark is going right now: the frames a second, how hot the computer is, and the slowest frames of the last seconds. While
# it finds out what costs how much, it's how long frames take without which part.
# It's part of what's measured, so it draws everything by itself, and rarely.

const HIGH := 52.0
# How often it's drawn, in microseconds
const EVERY := 250000
# How large the graph is, in times of a usual frame
const ROOM := 4.0
# From this width on, in pixels, there's room for the temperatures too
const WIDE := 300.0

# What all of it took the last time, for the report: { times, spent } in microseconds
static var costs := { times = 0, spent = 0 }

var trace: BenchmarkTrace
var _drawn_at := 0

func _init() -> void:
	custom_minimum_size = Vector2(0, HIGH)
	mouse_filter = MOUSE_FILTER_IGNORE
	costs = { times = 0, spent = 0 }

func _process(_seconds: float) -> void:
	var now := Time.get_ticks_usec()
	if now - _drawn_at < EVERY: return
	_drawn_at = now
	queue_redraw()

func _draw() -> void:
	var from := Time.get_ticks_usec()
	var graph := Rect2(0, HIGH - BenchmarkGraph.HIGH, size.x, BenchmarkGraph.HIGH)
	var bars := trace.bars.slice(-BenchmarkTrace.BARS) if trace else PackedFloat32Array()
	var usual := FrameSums.middle(Array(bars))
	var end := RunGraph.even_end(maxf(1.0, usual * ROOM))
	var room := BenchmarkGraph.draw_ground(self, graph, end, "ms")
	if bars: BenchmarkGraph.draw_bars(self, room, bars, BenchmarkTrace.BARS, end)
	var fps := trace.fps() if trace else 0.0
	var is_trying := trace != null and trace.is_aside and trace.tries != ""
	_say("Without %s" % trace.tries if is_trying else "%s FPS" % (str(roundi(fps)) if fps else "-"), HORIZONTAL_ALIGNMENT_LEFT, UiFonts.of(&"sans", 700, true), UiTheme.TEXT, &"foreground")
	var small := UiFonts.of(&"sans", 400, true)
	if bars: _say("%s a frame" % Numbers._ms(trace.tried) if is_trying else "Slowest %s" % Numbers._ms(BenchmarkTrace.most(bars)), HORIZONTAL_ALIGNMENT_RIGHT, small, UiTheme.TEXT_SMALL, &"muted-foreground")
	if size.x >= WIDE and not is_trying: _say("   ".join(_heats()), HORIZONTAL_ALIGNMENT_CENTER, small, UiTheme.TEXT_SMALL, &"muted-foreground")
	costs.times += 1
	costs.spent += Time.get_ticks_usec() - from

func _say(words: String, place: HorizontalAlignment, font: Font, large: int, color: StringName) -> void:
	draw_string(font, Vector2(0, font.get_ascent(UiTheme.TEXT)), words, place, size.x, large, Ui.color(color))

static func _heats() -> PackedStringArray:
	var parts := PackedStringArray()
	var card: Dictionary = Computer.now.get("card", {})
	if card.has("heat"): parts.append("GPU " + Numbers._heat(card.heat))
	if Computer.now.has("heat"): parts.append("CPU " + Numbers._heat(Computer.now.heat))
	return parts
