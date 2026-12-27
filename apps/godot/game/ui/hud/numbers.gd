class_name Numbers
extends UiView
# How well the game runs, for those who want to know

const TICK := 0.5
const WIDTH := 208.0
const MEGABYTE := 1048576.0
# Next to each other, or below where there's no room for that
const BESIDE := 700.0

func mounted() -> void:
	watch_settings(&"performance")
	watch_screen()

static func is_shown() -> bool:
	var shown: StringName = Settings.of(&"performance")
	# On phones that's in the corner of the button for the menu
	return shown != &"off" and not (shown == &"fps" and Ui.device == &"touch")

# Tenths only matter for short ones, and long ones have no room for them
static func _ms(time: float) -> String: return ("%.1f ms" if time < 100 else "%.0f ms") % time

static func _short(count: float) -> String:
	if count >= 1000000: return "%.1fM" % (count / 1000000)
	return "%.1fK" % (count / 1000) if count >= 1000 else "%d" % count

static func _row(label: String, value: String) -> Dictionary: return H.row([H.label(label, &"Small", { &"size_flags_horizontal": H.FILL }), H.label(value, &"SmallInk")], 8)

func render() -> Variant:
	if not is_shown(): return null
	var now := Ui.game.performance()
	var fps := "%d FPS" % now.get("fps", 0)
	var refresh := H.every(TICK, rerender)
	if Settings.of(&"performance") == &"fps": return [H.panel(&"Sign", H.label(fps, &"Bold")), refresh]
	var frames := Frames.read()
	var delay: float = now.get("delay", -1.0)
	var pixels := get_viewport().get_visible_rect().size * Ui.density * get_viewport().scaling_3d_scale
	var computer: Variant = _computer()
	return [H.panel(&"Numbers", H.grid(2 if computer and Ui.size.x >= BESIDE else 1, [H.column([
		H.row([H.label(fps, &"Bold", { &"size_flags_horizontal": H.FILL }), H.label("1% low: " + (str(frames.low) if frames.low else "-"), &"SmallBold")]),
		H.of(Frames),
		_row("Frame", _ms(frames.usual)),
		_row("Slowest", _ms(frames.slowest) if frames.slowest else "-"),
		_row("Game", _ms(Frames.costs.game)),
		_row("Drawing", _ms(Frames.costs.drawing)),
		_row("GPU", _ms(Frames.costs.card)) if Frames.costs.card else null,
		_row("Ping", _ms(delay) if delay >= 0 else "-"),
		_row("Triangles", _short(now.get("triangles", 0.0))),
		_row("For shadows", _short(now.get("shadow_triangles", 0.0))),
		_row("Draw calls", "%d" % now.get("calls", 0)),
		_row("VRAM", "~%d MB" % roundi(now.get("memory", 0.0) / MEGABYTE)),
		_row("Pixels", "%dx%d" % [pixels.x, pixels.y]),
		_name(RenderingServer.get_video_adapter_name()),
	], 3, { &"custom_minimum_size": Vector2(WIDTH, 0) }), computer], 16)), refresh]

# What only a program knows, or null
static func _computer() -> Variant:
	var now := Computer.now
	if not now: return null
	var rows := []
	if now.has("main"): rows += [_row("Main thread", _part(now.main)), _row("All threads", "%.1f of %d" % [now.threads, OS.get_processor_count()]), _row("CPU, all programs", _part(now.all))]
	if now.has("heat"): rows.append(_row("CPU", "%d °C" % roundi(now.heat)))
	if now.has("memory"): rows.append(_row("Memory", "%d MB" % roundi(now.memory)))
	if rows: rows = [H.label("Computer", &"Bold")] + rows + [_name(OS.get_processor_name())]
	var card: Dictionary = now.get("card", {})
	if not card: return H.column(rows, 3, { &"custom_minimum_size": Vector2(WIDTH, 0) }) if rows else null
	rows.append(H.label("GPU, all programs", &"Bold"))
	if card.has("busy"): rows.append(_row("Busy", _part(card.busy)))
	if card.has("heat"): rows.append(_row("Heat", "%d °C" % roundi(card.heat)))
	if card.has("clock"): rows.append(_row("Clock", "%d MHz" % roundi(card.clock)))
	if card.has("power"): rows.append(_row("Power", "%d W" % roundi(card.power)))
	if card.has("memory"): rows.append(_row("VRAM", "%d MB" % roundi(card.memory)))
	return H.column(rows, 3, { &"custom_minimum_size": Vector2(WIDTH, 0) })

static func _part(share: float) -> String: return "%d%%" % roundi(share * 100)
static func _name(words: String) -> Dictionary: return H.label(words, &"Small", { &"size_flags_horizontal": H.FILL })
