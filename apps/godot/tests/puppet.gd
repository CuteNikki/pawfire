extends Node
# What tools/pair.ts does to the game from outside. In the page, `puppet(json)` takes any of these and tells where the player is:
#   me: { x, z, y, yaw }     puts the player there, on the ground without a `y`
#   camera: [[x, y, z], [x, y, z], fov]     holds the camera there, looking at the second, or null to let go of it
#   settings: { season = "fall" }     as in game/ui/settings.gd
#   emote: "wave"
#   look: { ... }     what the player looks like
#   cast: [{ ... }]     more characters: see cast.gd. What their joints do is in `window.told` then.
#   bare: true     without anything of the interface
#   join: "Ada"     goes to everyone's camp with that name

var world: World
var _cast := preload("res://tests/cast.gd").new()
# How wide the held camera sees, which the menu would set back
var _fov := 0.0
var _on_told: JavaScriptObject

func _init(its_world: World) -> void: world = its_world

func _ready() -> void:
	world.add_child(_cast)
	if not OS.has_feature("web"): return
	_on_told = JavaScriptBridge.create_callback(func(told: Array) -> void: _do(JSON.parse_string(str(told[0]))))
	JavaScriptBridge.get_interface("window").puppet = _on_told

func _process(_seconds: float) -> void: if _fov: world.orbit.camera.fov = _fov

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
		_fov = what.camera[2] if what.camera and what.camera.size() > 2 else 0.0
		if not _fov: world.orbit.camera.fov = 50.0
		world.orbit.held = held
	if what.has("look"): world.session.update({ look = what.look })
	if what.has("bare"): for one: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false): one.visible = not what.bare
	if what.has("cast"):
		_cast.show_all(what.cast)
		JavaScriptBridge.get_interface("window").told = JSON.stringify(_cast.numbers())
	if what.has("join"):
		world.session.update({ my_name = str(what.join) })
		world.session.join()
	if what.has("emote"): world.player.emote(StringName(str(what.emote)))
	var at := world.player.body
	print("PUPPET ", JSON.stringify({ x = at.x, y = at.y, z = at.z, yaw = world.player.yaw, playing = world.player.is_playing }))
