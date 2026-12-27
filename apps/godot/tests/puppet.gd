extends Node
# What tools/pair.ts does to the game from outside. In the page, `puppet(json)` takes any of these and tells where the player is:
#   me: { x, z, y, yaw }     puts the player there, on the ground without a `y`
#   camera: [[x, y, z], [x, y, z], fov]     holds the camera there, looking at the second, or null to let go of it
#   settings: { season = "fall" }     as in game/ui/settings.gd
#   emote: "wave"
#   join: "Ada"     goes to everyone's camp with that name
#   state: { account = "guest" }     as in game/ui/ui_state.gd
#   find: "Settings"     where a button with that name is, as `window.found`, or a field with that text in it
#   words: true     everything there is to read, as `window.words`
#   offers: { ... }     what's offered or a neighbor, held against the world changing it: the same as `state`, again every frame

var world: World
var _on_told: JavaScriptObject

func _init(its_world: World) -> void: world = its_world

func _ready() -> void:
	if not OS.has_feature("web"): return
	_on_told = JavaScriptBridge.create_callback(func(told: Array) -> void: _do(JSON.parse_string(str(told[0]))))
	JavaScriptBridge.get_interface("window").puppet = _on_told

func _do(what: Dictionary) -> void:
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
			world.orbit.camera.fov = what.camera[2] if what.camera.size() > 2 else 50.0
		else: world.orbit.camera.fov = 50.0
		world.orbit.held = held
	if what.has("state"): _change(what.state)
	if what.has("offers"): _held = what.offers if what.offers else {}
	if what.has("find"): _tell("found", _find(what.find))
	if what.has("words"): _tell("words", _words(Ui.root.get_parent()))
	if what.has("join"):
		world.session.update({ my_name = str(what.join) })
		world.session.join()
	if what.has("emote"): world.player.emote(StringName(str(what.emote)))
	var at := world.player.body
	print("PUPPET ", JSON.stringify({ x = at.x, y = at.y, z = at.z, yaw = world.player.yaw, playing = world.player.is_playing }))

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
func _process(_seconds: float) -> void: if _held: _change(_held)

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
		if is_seen: found.append([text, roundf(rect.position.x), roundf(rect.position.y), roundf(rect.size.x), roundf(rect.size.y), high, color.to_html(false)])
	return found
