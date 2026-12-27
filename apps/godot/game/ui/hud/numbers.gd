class_name Numbers
extends UiView
# How well the game runs, for those who want to know

const TICK := 0.5
const WIDTH := 208.0
const MEGABYTE := 1048576.0
# In MB
const GIGABYTE := 1024.0
# Next to each other, or below where there's no room for that
const BESIDE := 700.0

var _asks: Computer

func mounted() -> void:
	watch_settings(&"performance")
	_follow(Settings.the.changed, func(_name: Variant) -> void: _ask_computer())
	_ask_computer()
	watch_screen()

static func is_shown() -> bool:
	var shown: StringName = Settings.of(&"performance")
	# On phones that's in the corner of the button for the menu
	return shown != &"off" and not (shown == &"fps" and Ui.device == &"touch")

# Only for those who see it, as that's work too
func _ask_computer() -> void:
	var is_wanted: bool = is_shown() and Settings.of(&"performance") != &"fps"
	if is_wanted == (_asks != null): return
	if is_wanted:
		_asks = Computer.new()
		add_child(_asks)
	else:
		_asks.queue_free()
		_asks = null

# Tenths only matter for short ones, and long ones have no room for them
static func _ms(time: float) -> String: return ("%.1f ms" if time < 100 else "%.0f ms") % time

static func _short(count: float) -> String:
	if count >= 1000000: return "%.1fM" % (count / 1000000)
	return "%.1fK" % (count / 1000) if count >= 1000 else "%d" % count

static func _row(label: String, value: String) -> Dictionary: return H.row([H.label(label, &"Small", { &"size_flags_horizontal": H.FILL }), H.label(value, &"SmallInk")], 8)

func render() -> Variant:
	if not is_shown(): return null
	var now := Ui.game.performance()
	var refresh := H.every(TICK, rerender)
	var fps := "%d FPS" % now.get("fps", 0)
	match Settings.of(&"performance"):
		&"fps": return [H.panel(&"Sign", H.label(fps, &"Bold")), refresh]
		&"line": return [_line(fps, now), refresh]
		&"small": return [_small(fps, now), refresh]
	return [_details(fps, now), refresh]

static func _ping(now: Dictionary) -> String: return _ms(now.delay) if now.get("delay", -1.0) >= 0 else "-"
static func _heat(degrees: float) -> String: return "%d °C" % roundi(degrees)
static func _title(fps: String) -> Dictionary:
	var low: int = Frames.read().low
	return H.row([H.label(fps, &"Bold", { &"size_flags_horizontal": H.FILL }), H.label("1% low: " + (str(low) if low else "-"), &"SmallBold")], 12)

# The most important ones next to each other
static func _line(fps: String, now: Dictionary) -> Dictionary:
	var parts: Array[Array] = []
	var card: Dictionary = Computer.now.get("card", {})
	if card.has("heat"): parts.append(["GPU", _heat(card.heat)])
	if Computer.now.has("heat"): parts.append(["CPU", _heat(Computer.now.heat)])
	# Browsers know neither
	var low: int = Frames.read().low
	if not parts and low: parts.append(["1% low", str(low)])
	parts.append(["Ping", _ping(now)])
	# The narrowest windows have no room for all of it
	if Ui.is_tiny() and parts.size() > 2: parts.remove_at(1)
	return H.panel(&"Sign", H.row([H.label(fps, &"Bold"), parts.map(func(part: Array) -> Dictionary: return H.row([H.label(part[0], &"Small"), H.label(part[1], &"SmallInk")], 4))], 12))

# Or below each other, with a few more
static func _small(fps: String, now: Dictionary) -> Dictionary:
	const SMALL := 160.0
	var card: Dictionary = Computer.now.get("card", {})
	var rows := [_title(fps)]
	for part: Array in [["GPU", card.get("busy"), card.get("heat")], ["CPU", Computer.now.get("all"), Computer.now.get("heat")]]:
		var says := []
		if part[1] != null: says.append(_part(part[1]))
		if part[2] != null: says.append(_heat(part[2]))
		if says: rows.append(_row(part[0], ", ".join(says)))
	return H.panel(&"Numbers", H.column(rows + [_row("VRAM", _own_memory(now)), _row("Ping", _ping(now))], 3, { &"custom_minimum_size": Vector2(SMALL, 0) }))

# What the driver says the game has on the graphics card, or else about what Godot has put there
static func _own_memory(now: Dictionary) -> String:
	if Computer.now.has("own"): return "%d MB" % roundi(Computer.now.own.memory)
	return "~%d MB" % roundi(now.get("memory", 0.0) / MEGABYTE)

func _details(fps: String, now: Dictionary) -> Dictionary:
	var frames := Frames.read()
	var pixels := get_viewport().get_visible_rect().size * Ui.density * get_viewport().scaling_3d_scale
	var computer: Variant = _computer()
	return H.panel(&"Numbers", H.grid(2 if computer and Ui.size.x >= BESIDE else 1, [H.column([
		_title(fps),
		H.of(Frames),
		_row("Frame", _ms(frames.usual)),
		_row("Slowest", _ms(frames.slowest) if frames.slowest else "-"),
		_row("Game", _ms(Frames.costs.game)),
		_row("Drawing", _ms(Frames.costs.drawing)),
		_row("GPU", _ms(Frames.costs.card)) if Frames.costs.card else null,
		_row("Ping", _ping(now)),
		_row("Triangles", _short(now.get("triangles", 0.0))),
		_row("For shadows", _short(now.get("shadow_triangles", 0.0))),
		_row("Draw calls", "%d" % now.get("calls", 0)),
		_row("VRAM", _own_memory(now)),
		_row("Pixels", "%dx%d" % [pixels.x, pixels.y]),
	], 3, { &"custom_minimum_size": Vector2(WIDTH, 0) }), computer if computer else _name(RenderingServer.get_video_adapter_name())], 16))

# What only a program knows, or null
static func _computer() -> Variant:
	var now := Computer.now
	if not now: return null
	var card: Dictionary = now.get("card", {})
	var own: Dictionary = now.get("own", {})
	var rows := [H.label("GPU", &"Bold")]
	if card.has("heat"): rows.append(_row("Temperature", _heat(card.heat)))
	if own: rows.append(_row("Busy with the game", _part(own.busy)))
	if card.has("busy"): rows.append(_row("With all programs", _part(card.busy)))
	if card.has("clock"): rows.append(_row("Clock", "%d MHz" % roundi(card.clock)))
	if card.has("power"): rows.append(_row("Power", "%d W" % roundi(card.power)))
	if card.has("memory") and card.has("room"): rows.append(_row("VRAM in use", "%.1f of %.1f GB" % [card.memory / GIGABYTE, card.room / GIGABYTE]))
	rows += [_name(RenderingServer.get_video_adapter_name()), H.room(Vector4(0, 6, 0, 0), H.label("CPU", &"Bold"))]
	if now.has("heat"): rows.append(_row("Temperature", _heat(now.heat)))
	if now.has("main"): rows += [_row("Main thread", _part(now.main)), _row("Threads of the game", "%.1f of %d" % [now.threads, OS.get_processor_count()]), _row("With all programs", _part(now.all))]
	if now.has("memory"): rows.append(_row("Memory", "%d MB" % roundi(now.memory)))
	rows.append(_name(OS.get_processor_name()))
	return H.column(rows, 3, { &"custom_minimum_size": Vector2(WIDTH, 0) })

static func _part(share: float) -> String: return "%d%%" % roundi(share * 100)
static func _name(words: String) -> Dictionary: return H.label(words, &"Small", { &"size_flags_horizontal": H.FILL })
