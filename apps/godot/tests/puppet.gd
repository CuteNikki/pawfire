extends Node
# What tools, such as tools/shaders/record.ts, do to the game from outside. In the page, `puppet(json)` takes any of these and tells where the player is:
#   me: { x, z, y, yaw }     puts the player there, on the ground without a `y`
#   camera: [[x, y, z], [x, y, z], fov]     holds the camera there, looking at the second, or null to let go of it
#   settings: { season = "fall" }     as in game/ui/settings.gd
#   settle: true     has the light, the weather and the season be there at once
#   still: true     stops the time, or has it go on
#   emote: "wave"
#   look: { ... }     what the player looks like
#   cast: [{ ... }]     more characters: see cast.gd. What their joints do is in `window.told` then.
#   gallery: [true, false]     draws one of everything there is, with or without shadows, scaled or not: see game/play/shader_tour.gd. Says so once done
#   bare: true     without anything of the interface
#   without: ["grass"]     leaves those parts of LeaveOut out, or what's in _more_to_leave_out(), until it's told which others
#   join: "Ada"     goes to everyone's camp with that name
#   turn: [yaw, pitch, distance]     has the camera go there by itself
#   send: { type = "season", change = "winter" }     tells the server that, as the player
#   do: "world.player.stop_emote()"     anything else, worked out with `world` and what's static, and its answer is in `told`
# What the game did since the page last asked is in `window.sounds`, a list in JSON, one for every sound that was played, and
# `window.told` has the rest: where everything is, and how loud what goes on is.
#   state: { account = "guest" }     as in game/ui/ui_state.gd
#   find: "Settings"     where a button with that name is, as `window.found`, or a field with that text in it
#   controls: true     everything there is to press, drag or write into, as `window.controls`: see _controls()
#   mouse: [x, y, right, down]     moves the mouse by that while it's at a place, also while it's held, which programs say is the middle of the window
#   weigh: true     prints how many triangles there are of what: see weigh.gd
#   words: true     everything there is to read, as `window.words`
#   offers: { ... }     what's offered or a neighbor, held against the world changing it: the same as `state`, again every frame

const Weigh := preload("res://tests/weigh.gd")

var world: World
var _cast := preload("res://tests/cast.gd").new()
# How wide the held camera sees, which the menu would set back
var _fov := 0.0
var _on_told: JavaScriptObject
var _page: JavaScriptObject

func _init(its_world: World) -> void: world = its_world

func _ready() -> void:
	world.add_child(_cast)
	if not OS.has_feature("web"): return
	_on_told = JavaScriptBridge.create_callback(func(told: Array) -> void: _do(JSON.parse_string(str(told[0]))))
	_page = JavaScriptBridge.get_interface("window")
	_page.puppet = _on_told
	_page.sounds = JavaScriptBridge.create_object("Array")
	Sounds.the().played.connect(func(name: StringName, volume: float, pitch: float, place: Variant) -> void:
		var ears := Sounds.the().ears
		var side: float = 0.0 if place == null else (ears.basis.inverse() * (place - ears.position)).x / maxf(2.0, ears.position.distance_to(place))
		_page.sounds.push(JSON.stringify({ at = Time.get_ticks_msec(), name = name, volume = volume, pitch = pitch, side = side })))

func _process(_seconds: float) -> void:
	if _fov: world.orbit.camera.fov = _fov
	if _held: _change(_held)

func _do(what: Dictionary) -> void:
	# With none at all, some things would be divided by it
	if what.has("still"): Engine.time_scale = 0.000001 if what.still else 1.0
	if what.has("settings"): Settings.change(what.settings, false)
	if what.get("me") is Dictionary:
		var to: Dictionary = what.me
		var pose := world.player.pose()
		pose.x = to.x
		pose.z = to.z
		pose.y = to.get("y", Here.land.floor_height(to.x, to.z))
		pose.yaw = to.get("yaw", 0.0)
		pose.grounded = true
		world.player.move_to(pose)
	if what.has("camera"):
		var held: Array[Vector3] = []
		if what.camera:
			for i in 2: held.append(Vector3(what.camera[i][0], what.camera[i][1], what.camera[i][2]))
		_fov = what.camera[2] if what.camera and what.camera.size() > 2 else 0.0
		if not _fov: world.orbit.camera.fov = 50.0
		world.orbit.held = held
	if what.has("look"): world.session.update({ look = what.look })
	if what.has("bare"): for one: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false): one.visible = not what.bare
	if what.has("without"): _leave_out(what.without)
	if what.has("cast"):
		_cast.show_all(what.cast)
		JavaScriptBridge.get_interface("window").told = JSON.stringify(_cast.numbers())
	if what.has("state"): _change(what.state)
	if what.has("offers"): _held = what.offers if what.offers else {}
	if what.has("find"): _tell("found", _find(what.find))
	if what.has("controls"): _tell("controls", { all = _controls(), settings = Settings.the.values, look = UiState.the.look, page = Ui.root.menu.page })
	if what.has("mouse"):
		var moved := InputEventMouseMotion.new()
		moved.position = Vector2(what.mouse[0], what.mouse[1])
		moved.global_position = moved.position
		moved.relative = Vector2(what.mouse[2], what.mouse[3])
		Input.parse_input_event(moved)
	if what.has("words"): _tell("words", _words(Ui.root.get_parent()))
	if what.has("join"):
		world.session.update({ my_name = str(what.join) })
		world.session.join()
	if what.has("settle"):
		var heaven := world.heaven
		heaven.weather_now.started = false
		heaven.season_now.started = false
		heaven.daylight.started = false
	if what.has("emote"): world.player.emote(StringName(str(what.emote)))
	if what.has("turn"):
		world.orbit.yaw = what.turn[0]
		world.orbit.pitch = what.turn[1]
		world.orbit.distance = what.turn[2]
	if what.has("weigh"): Weigh.start(world)
	if what.has("gallery"): _show_gallery(what.gallery)
	if what.has("send"): world.session.send(what.send)
	var answer: Variant = null
	if what.has("do"):
		var expression := Expression.new()
		if expression.parse(what.do, ["world", "Settings", "UiState", "Ui", "Sounds", "Here", "Computer"]) != OK: answer = expression.get_error_text()
		else:
			answer = expression.execute([world, Settings.the, UiState.the, Ui.root, Sounds.the(), Here.land, Computer], self)
			if expression.has_execute_failed(): answer = expression.get_error_text()
	_page.told = JSON.stringify(_told().merged({ answer = answer if answer is not Object else str(answer) }))
	if what.has("quiet"): return
	var at := world.player.body
	print("PUPPET ", JSON.stringify({ x = at.x, y = at.y, z = at.z, yaw = world.player.yaw, playing = world.player.is_playing }))

func _show_gallery(look: Array) -> void:
	await ShaderTour.new().run(self, [look])
	print("GALLERY is done")

func _told() -> Dictionary:
	var player := world.player
	var me := world.me
	var camera := world.orbit.camera
	var loops := {}
	for one in Sounds.the()._loops: loops[one._name] = maxf(loops.get(one._name, 0.0), one._wanted)
	return {
		at = Time.get_ticks_msec(), x = player.body.x, y = player.body.y, z = player.body.z, yaw = player.yaw, speed = player.speed, grounded = player.body.grounded,
		camera = [camera.global_position.x, camera.global_position.y, camera.global_position.z], turned = [world.orbit.yaw, world.orbit.pitch, world.orbit.distance],
		emote = me.animal.emote, sinking = player.water.sinking, floatie = me.animal.has_floatie, fishing = me.angler.phase, meal = me.skewer.phase, stage = me.skewer.stage,
		snow = me.thrower.phase, light = me.lamp.on, offer = player.offers.offer.get("kind", ""), neighbor = player.neighbors.closest.get("id", ""), near_snow = UiState.the.snowball,
		loops = loops, chat = UiState.the.chat.slice(-3).map(func(line: Dictionary) -> String: return line.title + "|" + "".join(line.parts.map(func(part: Dictionary) -> String: return str(part.get("text", part))))),
		board = str(UiState.the.board), held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED,
	}

# What the interface shows, as whatever each of it is
func _change(to: Dictionary) -> void:
	var changes: Dictionary[StringName, Variant] = {}
	for part: String in to:
		var before: Variant = UiState.the.get(part)
		var next: Variant = to[part]
		if before is StringName: next = StringName(next if next else "")
		elif before is String and next == null: next = ""
		elif before is Dictionary and next == null: next = {}
		elif before is int: next = int(next)
		changes[StringName(part)] = next
	UiState.the.change(changes)

var _held := {}

func _tell(what: String, found: Variant) -> void: JavaScriptBridge.eval("window.%s = %s" % [what, JSON.stringify(found)])

# The last one with a name that begins like that, which is the one on top
func _find(wanted: String) -> Variant:
	var found: Control = null
	for one: Node in Ui.root.find_children("*", "Control", true, false):
		if not one is Control or not one.is_visible_in_tree(): continue
		var is_it: bool = one is BaseButton and (one.accessibility_name.begins_with(wanted) or one.text == wanted)
		if is_it or one is LineEdit and wanted in [one.placeholder_text, one.text] or one is Slider and one.accessibility_name == wanted: found = one
	if not found: return null
	var node := found.get_parent()
	while node:
		if node is ScrollContainer: node.ensure_control_visible(found)
		node = node.get_parent()
	var rect := found.get_global_rect()
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

# What can be used right now, and what's wrong with how it's put there
func _controls() -> Array:
	var all := []
	var screen := Rect2(Vector2.ZERO, Ui.size).grow(1)
	for one: Node in Ui.root.get_parent().find_children("*", "Control", true, false):
		if not one is Control or not one.is_visible_in_tree(): continue
		var rect: Rect2 = one.get_global_rect()
		var scrolls: ScrollContainer = null
		var node := one.get_parent()
		while node:
			if not scrolls and node is ScrollContainer: scrolls = node
			node = node.get_parent()
		var wrong := []
		if one is Label and one.text and one.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var needs: float = one.get_theme_font(&"font").get_string_size(one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, one.get_theme_font_size(&"font_size")).x
			if needs > rect.size.x + 1.5 and not one.text.contains("\n"): wrong.append("text cut: needs %d of %d" % [needs, rect.size.x])
		if one is LineEdit and not one.text:
			var room: float = rect.size.x - one.get_theme_stylebox(&"normal").get_minimum_size().x
			var needs: float = one.get_theme_font(&"font").get_string_size(one.placeholder_text, HORIZONTAL_ALIGNMENT_LEFT, -1, one.get_theme_font_size(&"font_size")).x
			if needs > room + 1: wrong.append("what's said in the empty field is cut: needs %d of %d" % [needs, room])
		var is_used := one is BaseButton or one is Slider or one is LineEdit
		if (is_used or wrong) and not scrolls and not screen.encloses(rect): wrong.append("off the screen")
		if is_used and scrolls and (rect.position.x < scrolls.get_global_rect().position.x - 1 or rect.end.x > scrolls.get_global_rect().end.x + 1): wrong.append("wider than what it's in")
		if not is_used and not wrong: continue
		var called: String = one.accessibility_name if one.accessibility_name else one.text if one is BaseButton or one is Label else one.placeholder_text if one is LineEdit else ""
		all.append({ kind = one.get_class(), name = called, off = one is BaseButton and one.disabled, rect = [rect.position.x, rect.position.y, rect.size.x, rect.size.y], wrong = wrong })
	return all

# [what, x, y, width, height, how large it's written, its color] of each line that can be seen
func _words(node: Node) -> Array:
	var found := []
	for one: Node in node.find_children("*", "Control", true, false):
		if not one.is_visible_in_tree(): continue
		var text := ""
		var color := Color.WHITE
		var high := 0
		var rect: Rect2 = one.get_global_rect()
		if one is Label or one is Button or one is LineEdit:
			text = one.text
			if one is LineEdit and not text: text = one.placeholder_text
			color = one.get_theme_color(&"font_color")
			high = one.get_theme_font_size(&"font_size")
			var wide: float = one.get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
			if one is Button and text: rect = Rect2(rect.get_center() - Vector2(wide, high) / 2, Vector2(wide, high))
			if one is Label and text:
				var first: Rect2 = one.get_character_bounds(0)
				rect = Rect2(rect.position + first.position, Vector2(minf(wide, rect.size.x), first.size.y))
		elif one is RichTextLabel:
			text = one.get_parsed_text()
			high = one.get_theme_font_size(&"normal_font_size")
		if not text or rect.size.y <= 0: continue
		var parent: Node = one.get_parent()
		var is_seen := true
		while parent:
			if parent is ScrollContainer and not parent.get_global_rect().intersects(rect): is_seen = false
			parent = parent.get_parent()
		if is_seen: found.append([text, roundf(rect.position.x), roundf(rect.position.y), roundf(rect.size.x), roundf(rect.size.y), high, color.to_html(false), _behind(one)])
	return found

# Where the nearest box is that can be seen behind something
static func _behind(node: Node) -> Variant:
	while node is Control:
		var name := &"panel" if node is Panel or node is PanelContainer else &"normal" if node is Button or node is LineEdit else &""
		var box: StyleBoxFlat = node.get_theme_stylebox(name) as StyleBoxFlat if name else null
		if box and (box.bg_color.a >= 0.02 or box.border_width_top and box.border_color.a >= 0.02):
			var rect: Rect2 = node.get_global_rect()
			return [roundf(rect.position.x), roundf(rect.position.y), roundf(rect.size.x), roundf(rect.size.y)]
		node = node.get_parent()
	return null

# Which face everyone makes, and at which moment: [id, moment, mood, eyes, mouth]
# Where the animals of a kind are that move, and when that was
func animals(kind: String) -> Array:
	var flock: Flock = world.scene.creatures.get_node(kind)
	return [world.session.now(), flock.near.map(func(one: Critter) -> Array: return [one.number, one.at.x, one.at.y, one.at.z])]

func faces() -> Array:
	var all := []
	for id: String in world.everyone:
		var one: Avatar = world.everyone[id]
		all.append([id if id else world.session.you, one._state.time if one.animal.dance() else one._state.moment, one.animal._mood, one.animal._beat.eyes, one.animal._beat.mouth])
	return all

# The chat as its text field and its list show it
func chat_state() -> Dictionary:
	var chat: ChatBox = Ui.root.chat
	var is_open := chat.is_open
	var field: UiField = chat._field if is_open and is_instance_valid(chat._field) else null
	var lists: Array[Node] = []
	if is_open: lists = chat.find_children("*", "UiScroll", true, false)
	var found := chat._suggested()
	var highlighted := chat._highlighted(found)
	var names: Array[String] = []
	for i in found.size():
		var one := found[i]
		var called: String = "/%s %s" % [one.command.name, one.command.needs] if one.kind == "command" else str(one.get("word", one.get("value", one.get("rule", one.get("place", "")))))
		names.append(called.strip_edges() + ("*" if i == highlighted else ""))
	return {
		open = is_open, text = chat._text, caret = field.caret_column if field and field.has_focus() else null, held = HeldMouse.is_held(), options = ",".join(names),
		fromEnd = roundi(lists[0]._room() - lists[0].scroll_vertical) if lists and not found else 0, high = chat._panel.size.y if is_open and is_instance_valid(chat._panel) else null,
	}

var _puts_back: Array[Callable] = []

func _leave_out(names: Array) -> void:
	for one in _puts_back: one.call()
	_puts_back.clear()
	for part: Array in LeaveOut.parts(world) + _more_to_leave_out(): if part[0] in names: _puts_back.append(part[1].call())

# What isn't a thing in the world, or only a part of one
func _more_to_leave_out() -> Array[Array]:
	var screen := get_viewport()
	var more: Array[Array] = [
		["smoothing", LeaveOut._set_on(screen, &"msaa_3d", Viewport.MSAA_DISABLED)],
		["half of the smoothing", LeaveOut._set_on(screen, &"msaa_3d", Viewport.MSAA_2X)],
		["all of the interface", LeaveOut._all(get_tree().root.find_children("*", "CanvasLayer", true, false), &"visible", false)],
		["finer shadows", func() -> Callable:
			var size: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			return func() -> void: RenderingServer.directional_shadow_atlas_set_size(size, true)],
	]
	var kinds := {}
	for one: Node in world.scene.nature.get_children(): if one is Crowd: kinds.get_or_add(String(one.name).rstrip("0123456789"), []).append(one)
	for kind: String in kinds: more.append(["only %s" % kind, LeaveOut._hide(kinds[kind])])
	return more
