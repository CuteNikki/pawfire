class_name Numbers
extends UiView
# How well the game runs, for those who want to know

const TICK := 0.5
const WIDTH := 208.0
const MEGABYTE := 1048576.0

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
	return [H.panel(&"Numbers", H.column([
		H.row([H.label(fps, &"Bold", { &"size_flags_horizontal": H.FILL }), H.label("1% low: " + (str(frames.low) if frames.low else "-"), &"SmallBold")]),
		H.of(Frames),
		_row("Slowest", _ms(frames.slowest) if frames.slowest else "-"),
		_row("Game", _ms(Frames.costs.game)),
		_row("Drawing", _ms(Frames.costs.drawing)),
		_row("GPU", _ms(Frames.costs.card)) if Frames.costs.card else null,
		_row("Ping", _ms(delay) if delay >= 0 else "-"),
		_row("Triangles", _short(now.get("triangles", 0.0))),
		_row("Draw calls", "%d" % now.get("calls", 0)),
		_row("VRAM", "~%d MB" % roundi(now.get("memory", 0.0) / MEGABYTE)),
		_row("Pixels", "%dx%d" % [pixels.x, pixels.y]),
		H.label(RenderingServer.get_video_adapter_name(), &"Small", { &"size_flags_horizontal": H.FILL }),
	], 3, { &"custom_minimum_size": Vector2(WIDTH, 0) })), refresh]
