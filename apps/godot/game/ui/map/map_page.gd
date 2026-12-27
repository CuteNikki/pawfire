class_name MapPage
extends Control
# The island around the player, with everyone on it, to look at more closely: with the wheel and the mouse, two fingers and one,
# buttons, the arrow keys or a controller's stick.

# All of it at once, and as close as there's something to see
const LEAST := 1.0
const MOST := 6.0
# How much closer a button brings it, and a step of the wheel
const STEP := 2.0
const WHEEL := 1.35
# How far an arrow key moves it, in parts of the window, and how far a stick does in a second
const ARROW := 0.25
const STICK := 0.9
# How fast it gets to where it's going: the larger, the faster
const PACE := 14.0
# How far from the fire its name stands, in metres: behind it, as players start in front
const BEHIND := 9.0
# How large names are, in parts of the map's width
const NAME := 0.019
const NAME_LEAST := 8.0
const NAME_MOST := 12.0
const EDGE := 8.0
const GAP := 6.0
# From here on a more detailed picture is worth it
const DETAILED := 1.3

# What the window shows: how much larger the map is, and where its top left corner is, in parts of the window
var _zoom := LEAST
var _at := Vector2.ZERO
var _wanted_zoom := LEAST
var _wanted_at := Vector2.ZERO
var _fingers: Dictionary[int, Vector2] = {}
var _is_dragging := false
var _frame := Control.new()
var _map := IslandPicture.new()
var _over := Control.new()
var _closer := UiButton.new()
var _further := UiButton.new()
# { name, at: in parts of the map }
var _places: Array[Dictionary] = []
# Where their names are, for the last width of the map
var _named: Array[Rect2] = []
var _named_width := 0.0

func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	# Whatever is in it ends at its round corners
	_frame.clip_children = CLIP_CHILDREN_ONLY
	_frame.draw.connect(func() -> void: _frame.draw_style_box(UiTheme.box(Color.WHITE, UiTheme.RADIUS_LARGE), Rect2(Vector2.ZERO, _frame.size)))
	_frame.gui_input.connect(_look)
	add_child(_frame)
	_map.is_square = false
	_frame.add_child(_map)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)
	_frame.add_child(_over)
	for button: Array in [[_closer, &"plus", "Closer", STEP], [_further, &"minus", "Further away", 1 / STEP]]:
		var one: UiButton = button[0]
		one.theme_type_variation = &"RoundPlain"
		one.icon = UiIcon.of(button[1])
		one.tooltip_text = button[2]
		one.accessibility_name = button[2]
		one.pressed.connect(_step.bind(button[3]))
		add_child(one)
	resized.connect(_fit)

func _ready() -> void:
	var land := Here.land
	if land:
		_map.island = { size = land.size, seed = land.seed }
		var fire := land.fires[0] if land.fires else Point.new()
		_add_place("Camp", fire.beside(land.heading, -BEHIND))
		for way in land.ways: if way.spots: _add_place(Way.GOAL_NAMES[way.to], way.spots[-1])
		# No way leads there
		for spot in land.spots: if spot.is_apart: _add_place(Way.GOAL_NAMES[spot.kind], spot)
	_fit()

func _exit_tree() -> void: if Here.land: Ui.game.sharpen_island(Here.land.size, Here.land.seed, false)

func _add_place(name: String, at: Point) -> void: _places.append({ name = name, at = part_of(at.x, at.z) })

# Where something is on the map, in parts of its width. The middle is the fire, and north is up.
static func part_of(x: float, z: float) -> Vector2:
	return (Vector2(x, z) / (Here.land.half * 2) + Vector2(0.5, 0.5)).clampf(0.01, 0.99)

func _fit() -> void:
	# All of it is in sight
	const AROUND := 144.0
	var side := minf(size.x, maxf(Ui.size.y - AROUND, 160))
	custom_minimum_size.y = side
	_frame.size = Vector2(side, side)
	_frame.position = Vector2(roundf((size.x - side) / 2), 0)
	var button := _closer.get_combined_minimum_size()
	_further.position = _frame.position + Vector2(side, side) - button - Vector2(EDGE, EDGE)
	_closer.position = _further.position - Vector2(0, button.y + GAP)
	_show()

func _show() -> void:
	_map.position = _at * _frame.size
	_map.size = _frame.size * _zoom
	# They stay as they are, only what's on them fades
	_closer.disabled = _wanted_zoom >= MOST
	_further.disabled = _wanted_zoom <= LEAST
	_frame.mouse_default_cursor_shape = CURSOR_ARROW if _wanted_zoom <= LEAST else CURSOR_DRAG if _is_dragging else CURSOR_POINTING_HAND
	_over.queue_redraw()

# --- Looking closer

func _go(zoom: float, at: Vector2, now := false) -> void:
	_wanted_zoom = clampf(zoom, LEAST, MOST)
	# There's nothing next to it to see
	_wanted_at = at.clamp(Vector2(1 - _wanted_zoom, 1 - _wanted_zoom), Vector2.ZERO)
	if Here.land: Ui.game.sharpen_island(Here.land.size, Here.land.seed, _wanted_zoom > DETAILED)
	if now or Ui.is_calm:
		_zoom = _wanted_zoom
		_at = _wanted_at
	_show()

# Closer or further away, while what's at a spot in the window stays there
func _zoom_by(times: float, spot: Vector2, now := false) -> void:
	var zoom := clampf(_wanted_zoom * times, LEAST, MOST)
	_go(zoom, spot - (spot - _wanted_at) * zoom / _wanted_zoom, now)

func _step(times: float) -> void:
	var here: Dictionary = Ui.game.whereabouts().get("you", {})
	if _wanted_zoom == LEAST and times > 1 and here: _go(times, Vector2(0.5, 0.5) - part_of(here.x, here.z) * times)
	else: _zoom_by(times, Vector2(0.5, 0.5))

func _process(seconds: float) -> void:
	if Pad.look or Pad.walk:
		_go(_wanted_zoom * exp(-Pad.look.y * STICK * 2 * seconds), _wanted_at - Pad.walk * STICK * seconds)
	if _zoom != _wanted_zoom or _at != _wanted_at:
		const CLOSE := 0.0005
		var part := 1 - exp(-PACE * seconds)
		_zoom = lerpf(_zoom, _wanted_zoom, part)
		_at = _at.lerp(_wanted_at, part)
		if absf(_zoom - _wanted_zoom) < CLOSE and _at.distance_to(_wanted_at) < CLOSE:
			_zoom = _wanted_zoom
			_at = _wanted_at
		_show()
	# They move all the time
	else: _over.queue_redraw()

func _look(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventScreenTouch:
		if event.pressed: _fingers[event.index] = event.position
		else: _fingers.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var before := _grip()
		_fingers[event.index] = event.position
		var after := _grip()
		_drag(before[0], after[0], after[1] / before[1] if before[1] and after[1] else 1.0)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT: _is_dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			# Browsers count one notch as several
			var turned := clampf(event.factor, 0.05, 1.0) if event.factor > 0 else 1.0
			_zoom_by(pow(WHEEL, turned if event.button_index == MOUSE_BUTTON_WHEEL_UP else -turned), event.position / _frame.size)
	elif event is InputEventMouseMotion and _is_dragging: _drag(event.position - event.relative, event.position, 1)
	else: return
	_frame.accept_event()

# Where the fingers are together, and how far apart
func _grip() -> Array:
	var spots := _fingers.values().slice(0, 2)
	if spots.size() < 2: return [spots[0], 0.0]
	return [(spots[0] + spots[1]) / 2, spots[0].distance_to(spots[1])]

func _drag(from: Vector2, to: Vector2, grown: float) -> void:
	_wanted_zoom = _zoom
	_wanted_at = _at
	_zoom_by(grown, from / _frame.size, true)
	_go(_wanted_zoom, _wanted_at + (to - from) / _frame.size, true)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed: return
	const WAYS := { KEY_LEFT: Vector2.RIGHT, KEY_RIGHT: Vector2.LEFT, KEY_UP: Vector2.DOWN, KEY_DOWN: Vector2.UP }
	if WAYS.has(event.keycode): _go(_wanted_zoom, _wanted_at + WAYS[event.keycode] * ARROW)
	elif event.unicode in [43, 61]: _step(STEP)
	elif event.unicode == 45: _step(1 / STEP)
	else: return
	get_viewport().set_input_as_handled()

# --- On top of it

func _on_map(part: Vector2) -> Vector2: return (_at + part * _zoom) * _frame.size

# Moves names out of each other's way, as little as it takes. Returned as places on the map in pixels.
func _spread(font: Font, letters: int, wide: float) -> void:
	if _named_width == wide: return
	_named_width = wide
	_named.clear()
	var high := letters * 1.5
	for place in _places:
		var room := Vector2(font.get_string_size(place.name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + letters, high)
		var middle: Vector2 = place.at * wide
		var best := Rect2()
		var least := INF
		for aside in range(-5, 6):
			for up in range(-6, 7):
				var away := Vector2(aside, up / 2.0) * high
				if away.length() >= least: continue
				var spot := Rect2((middle + away - room / 2).clamp(Vector2.ZERO, Vector2(wide, wide) - room), room)
				if _named.any(func(one: Rect2) -> bool: return one.intersects(spot)): continue
				least = away.length()
				best = spot
		_named.append(best if least < INF else Rect2(middle - room / 2, room))

func _draw_name(words: String, middle: Vector2, font: Font, letters: int, back: Color) -> void:
	var room := Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + letters, letters * 1.5)
	var from := middle - room / 2
	_over.draw_style_box(UiTheme.box(back, UiTheme.ROUND), Rect2(from, room))
	_over.draw_string(font, from + Vector2(letters / 2.0, (room.y + font.get_ascent(letters) - font.get_descent(letters)) / 2), words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Ui.color(&"tag-foreground"))

func _draw_over() -> void:
	if not Here.land: return
	var font := UiFonts.of(&"sans", 700)
	var wide := _frame.size.x * _zoom
	var letters := roundi(clampf(wide * NAME, NAME_LEAST, NAME_MOST))
	_spread(font, letters, wide)
	for i in _places.size(): _draw_name(_places[i].name, _named[i].get_center() + _at * _frame.size, font, letters, Ui.color(&"tag", 0.7))
	var there := Ui.game.whereabouts()
	var others: Dictionary = there.get("others", {})
	# Those they know are in front of all the others
	for is_known: bool in [false, true]:
		for id: String in others:
			if _is_known(id) != is_known: continue
			var at := _on_map(part_of(others[id].x, others[id].z))
			_over.draw_circle(at, 8.0 if is_known else 6.0, Ui.color(&"tag"), true, -1, true)
			_over.draw_circle(at, 6.0 if is_known else 4.0, Ui.color(&"primary" if is_known else &"tag-foreground"), true, -1, true)
			if is_known: _draw_name(_short(UiState.the.players.get(id, {}).get("name", ""), font), at + Vector2(0, 19), font, 12, Ui.color(&"tag", 0.85))
	var you: Dictionary = there.get("you", {})
	if not you: return
	# An arrow that points up, which is away from the camera's zero
	_over.draw_set_transform(_on_map(part_of(you.x, you.z)), PI - you.facing)
	var arrow := PackedVector2Array([Vector2(0, -13), Vector2(9, 11), Vector2(0, 6), Vector2(-9, 11)])
	_over.draw_colored_polygon(arrow, Ui.color(&"primary"))
	arrow.append(arrow[0])
	_over.draw_polyline(arrow, Ui.color(&"tag"), 2, true)
	_over.draw_set_transform(Vector2.ZERO)

static func _is_known(id: String) -> bool:
	return Ui.game.relation_to(id) == "friend" or UiState.the.party.get("members", []).any(func(one: Dictionary) -> bool: return one.player == id)

static func _short(name: String, font: Font) -> String:
	const WIDEST := 96.0
	if font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= WIDEST: return name
	while name and font.get_string_size(name + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > WIDEST: name = name.left(-1)
	return name + "…"
