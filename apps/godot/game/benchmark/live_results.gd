class_name LiveResults
extends Control
# How the benchmark is going right now: the frames a second, how hot the computer is, and the slowest frames of the last seconds. While
# it finds out what costs how much, it's how long frames take without which part.
# It's part of what's measured, so it draws everything by itself, and rarely.

const HIGH := 52.0
# How often it's drawn, in microseconds
const EVERY := 250000
# How large the graph is at least, in ms
const LEAST_END := 1.0
# From this width on, in pixels, there's room for the temperatures too
const WIDE := 300.0

# How far apart the two texts above the graph are at least
const APART := 12.0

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
	var end := maxf(LEAST_END, BenchmarkGraph.end_for(bars))
	var room := BenchmarkGraph.draw_ground(self, graph, end, "ms")
	if bars: BenchmarkGraph.draw_bars(self, room, bars, BenchmarkTrace.BARS, end)
	var fps := trace.fps() if trace else 0.0
	var is_trying := trace != null and trace.is_aside and trace.tries != ""
	var small := UiFonts.of(&"sans", 400, true)
	var time := "" if not bars else Numbers._ms(trace.tried) if is_trying else "Slowest %s" % Numbers._ms(BenchmarkTrace.most(bars))
	if time: _say(time, HORIZONTAL_ALIGNMENT_RIGHT, small, UiTheme.TEXT_SMALL, &"muted-foreground")
	var room_left := size.x - (small.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.TEXT_SMALL).x + APART if time else 0.0)
	_say(("With %s" if trace.tries in LeaveOut.MORE else "Without %s") % trace.tries if is_trying else "%s FPS" % (str(roundi(fps)) if fps else "-"), HORIZONTAL_ALIGNMENT_LEFT, UiFonts.of(&"sans", 700, true), UiTheme.TEXT, &"foreground", room_left)
	if size.x >= WIDE and not is_trying: _say("   ".join(_heats()), HORIZONTAL_ALIGNMENT_CENTER, small, UiTheme.TEXT_SMALL, &"muted-foreground")
	costs.times += 1
	costs.spent += Time.get_ticks_usec() - from

# What doesn't fit into `room` ends in dots
func _say(words: String, place: HorizontalAlignment, font: Font, large: int, color: StringName, room := size.x) -> void:
	var line := TextLine.new()
	line.add_string(words, font, large)
	line.alignment = place
	line.width = room
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.draw(get_canvas_item(), Vector2(0, font.get_ascent(UiTheme.TEXT) - line.get_line_ascent()), Ui.color(color))

static func _heats() -> PackedStringArray:
	var parts := PackedStringArray()
	var card: Dictionary = Computer.now.get("card", {})
	if card.has("heat"): parts.append("GPU " + Numbers._heat(card.heat))
	if Computer.now.has("heat"): parts.append("CPU " + Numbers._heat(Computer.now.heat))
	return parts
