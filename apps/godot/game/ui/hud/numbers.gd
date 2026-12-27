class_name Numbers
extends UiView
# How well the game runs, for those who want to know. Props: `edges`, how much of the window is kept free around it. Whatever there's
# no room for within that is left out, the least important first.

const TICK := 0.5
const WIDTH := 208.0
const MEGABYTE := 1048576.0
const GAP := 3
# How high a line is with the gap below it, and the drawn frames, in pixels
const LINE := 21.0
const DRAWN := 36.0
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
func _line(fps: String, now: Dictionary) -> Dictionary:
	var parts: Array[Array] = []
	var card: Dictionary = Computer.now.get("card", {})
	if card.has("heat"): parts.append(["GPU", _heat(card.heat)])
	if Computer.now.has("heat"): parts.append(["CPU", _heat(Computer.now.heat)])
	# Browsers know neither
	var low: int = Frames.read().low
	if not parts and low: parts.append(["1% low", str(low)])
	parts.append(["Ping", _ping(now)])
	# As wide as it gets, with 12 between two of them and 4 within, and 16 at both ends
	var room: float = Ui.size.x - props.edges.x - props.edges.z - 32 - _wide(fps, UiTheme.TEXT)
	var shown: Array[Array] = []
	for part in parts:
		room -= 12 + _wide(part[0], UiTheme.TEXT_SMALL) + 4 + _wide(part[1], UiTheme.TEXT_SMALL)
		if room < 0: break
		shown.append(part)
	return H.panel(&"Sign", H.row([H.label(fps, &"Bold"), shown.map(func(part: Array) -> Dictionary: return H.row([H.label(part[0], &"Small"), H.label(part[1], &"SmallInk")], 4))], 12))

static func _wide(text: String, size: int) -> float: return UiFonts.of(&"sans", 700).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

# As many of these lines as there's room for, with so much taken already
func _fitting(rows: Array, taken := 0.0) -> Array:
	const AROUND := 20.0
	return rows.filter(func(row: Variant) -> bool: return row != null).slice(0, maxi(0, floori((Ui.size.y - props.edges.y - props.edges.w - AROUND - taken) / LINE)))

# Or below each other, with a few more
func _small(fps: String, now: Dictionary) -> Dictionary:
	const SMALL := 160.0
	var rows := [_title(fps)]
	rows.append_array(_computer_in_short())
	return H.panel(&"Numbers", H.column(_fitting(rows + [_row("VRAM", _own_memory(now)), _ram(), _row("Ping", _ping(now))]), GAP, { &"custom_minimum_size": Vector2(SMALL, 0) }))

# How busy and how hot the graphics card and the processor are, a line for each
static func _computer_in_short() -> Array:
	var rows := []
	var card: Dictionary = Computer.now.get("card", {})
	for part: Array in [["GPU", card.get("busy"), card.get("heat")], ["CPU", Computer.now.get("all"), Computer.now.get("heat")]]:
		var says := []
		if part[1] != null: says.append(_part(part[1]))
		if part[2] != null: says.append(_heat(part[2]))
		if says: rows.append(_row(part[0], ", ".join(says)))
	return rows

# What the driver says the game has on the graphics card, or else about what Godot has put there
static func _own_memory(now: Dictionary) -> String:
	if Computer.now.has("own"): return "%d MB" % roundi(Computer.now.own.memory)
	return "~%d MB" % roundi(now.get("memory", 0.0) / MEGABYTE)

# How much of the computer's own memory the game has, which browsers don't tell
static func _ram() -> Variant: return _row("RAM", "%d MB" % roundi(Computer.now.memory)) if Computer.now.has("memory") else null

func _details(fps: String, now: Dictionary) -> Dictionary:
	var frames := Frames.read()
	var pixels := get_viewport().get_visible_rect().size * Ui.density * get_viewport().scaling_3d_scale
	var is_wide := Ui.size.x >= BESIDE and not Computer.now.is_empty()
	var rows := [
		_title(fps),
		H.of(Frames),
		_row("Frame", _ms(frames.usual)),
		_row("Slowest", _ms(frames.slowest) if frames.slowest else "-"),
		_row("Game", _ms(Frames.costs.game)),
		_row("Drawing", _ms(Frames.costs.drawing)),
		_row("GPU time", _ms(Frames.costs.card)) if Frames.costs.card else null,
		_row("Ping", _ping(now)),
	]
	if not is_wide: rows.append_array(_computer_in_short())
	rows += [
		_row("VRAM", _own_memory(now)),
		_ram(),
		_row("Triangles", _short(now.get("triangles", 0.0))),
		_row("For shadows", _short(now.get("shadow_triangles", 0.0))),
		_row("Draw calls", "%d" % now.get("calls", 0)),
		_row("Pixels", "%dx%d" % [pixels.x, pixels.y]),
		_name(RenderingServer.get_video_adapter_name()) if not is_wide else null,
	]
	var set_on := { &"custom_minimum_size": Vector2(WIDTH, 0) }
	return H.panel(&"Numbers", H.row([H.column(_fitting(rows, DRAWN - LINE), GAP, set_on), H.column(_fitting(_computer()), GAP, set_on) if is_wide else null], 16))

# What only a program knows
static func _computer() -> Array:
	var now := Computer.now
	var card: Dictionary = now.get("card", {})
	var own: Dictionary = now.get("own", {})
	var rows := [_heading("GPU", RenderingServer.get_video_adapter_name())]
	if card.has("heat"): rows.append(_row("Temperature", _heat(card.heat)))
	if own: rows.append(_row("Busy with the game", _part(own.busy)))
	if card.has("busy"): rows.append(_row("With all programs", _part(card.busy)))
	if card.has("clock"): rows.append(_row("Clock", "%d MHz" % roundi(card.clock)))
	if card.has("power"): rows.append(_row("Power", "%d W" % roundi(card.power)))
	if card.has("memory") and card.has("room"): rows.append(_row("VRAM in use", "%.1f of %d GB" % [card.memory / GIGABYTE, Computer.built_in(card.room)]))
	rows.append(_heading("CPU", Computer.short_name(OS.get_processor_name())))
	if now.has("heat"): rows.append(_row("Temperature", _heat(now.heat)))
	if now.has("main"): rows += [_row("Main thread", _part(now.main)), _row("Threads of the game", "%.1f of %d" % [now.threads, OS.get_processor_count()]), _row("With all programs", _part(now.all))]
	if now.has("room"): rows.append(_row("RAM in use", "%.1f of %d GB" % [now.used / GIGABYTE, Computer.built_in(now.room)]))
	return rows

static func _heading(words: String, name: String) -> Dictionary: return H.row([H.label(words, &"Bold"), H.label(name, &"Small", { &"size_flags_horizontal": H.FILL, &"horizontal_alignment": HORIZONTAL_ALIGNMENT_RIGHT })], 12)
static func _part(share: float) -> String: return "%d%%" % roundi(share * 100)
static func _name(words: String) -> Dictionary: return H.label(words, &"Small", { &"size_flags_horizontal": H.FILL })
