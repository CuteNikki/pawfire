extends Node
# What tools/pair.ts does to the game from outside. In the page, `puppet(json)` takes any of these and tells where the player is:
#   me: { x, z, y, yaw }     puts the player there, on the ground without a `y`
#   camera: [[x, y, z], [x, y, z], fov]     holds the camera there, looking at the second, or null to let go of it
#   settings: { season = "fall" }     as in game/ui/settings.gd
#   settle: true     has the light, the weather and the season be there at once
#   emote: "wave"
#   join: "Ada"     goes to everyone's camp with that name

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
	if what.has("join"):
		world.session.update({ my_name = str(what.join) })
		world.session.join()
	if what.has("settle"):
		var heaven := world.heaven
		heaven.weather_now.started = false
		heaven.season_now.started = false
		heaven.daylight.started = false
	if what.has("emote"): world.player.emote(StringName(str(what.emote)))
	var at := world.player.body
	print("PUPPET ", JSON.stringify({ x = at.x, y = at.y, z = at.z, yaw = world.player.yaw, playing = world.player.is_playing }))
