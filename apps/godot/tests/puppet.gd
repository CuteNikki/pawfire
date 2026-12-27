extends Node
# What tools/pair.ts does to the game from outside. In the page, `puppet(json)` takes any of these and tells where the player is:
#   me: { x, z, y, yaw }     puts the player there, on the ground without a `y`
#   camera: [[x, y, z], [x, y, z], fov]     holds the camera there, looking at the second, or null to let go of it
#   settings: { season = "fall" }     as in game/ui/settings.gd
#   settle: true     has the light, the weather and the season be there at once
#   emote: "wave"
#   look: { ... }     what the player looks like
#   cast: [{ ... }]     more characters: see cast.gd. What their joints do is in `window.told` then.
#   bare: true     without anything of the interface
#   join: "Ada"     goes to everyone's camp with that name
#   turn: [yaw, pitch, distance]     has the camera go there by itself
#   send: { type = "season", change = "winter" }     tells the server that, as the player
#   do: "world.player.stop_emote()"     anything else, worked out with `world` and what's static, and its answer is in `told`
# What the game did since the page last asked is in `window.sounds`, a list in JSON, one for every sound that was played, and
# `window.told` has the rest: where everything is, and how loud what goes on is.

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
	if what.has("send"): world.session.send(what.send)
	var answer: Variant = null
	if what.has("do"):
		var expression := Expression.new()
		if expression.parse(what.do, ["world", "Settings", "UiState", "Ui", "Sounds", "Here"]) != OK: answer = expression.get_error_text()
		else:
			answer = expression.execute([world, Settings.the, UiState.the, Ui.root, Sounds.the(), Here.land], self)
			if expression.has_execute_failed(): answer = expression.get_error_text()
	_page.told = JSON.stringify(_told().merged({ answer = answer if answer is not Object else str(answer) }))
	if what.has("quiet"): return
	var at := world.player.body
	print("PUPPET ", JSON.stringify({ x = at.x, y = at.y, z = at.z, yaw = world.player.yaw, playing = world.player.is_playing }))

func _told() -> Dictionary:
	var player := world.player
	var me := world.me
	var camera := world.orbit.camera
	var loops := {}
	for one in Sounds.the()._loops: loops[one._name] = maxf(loops.get(one._name, 0.0), one._wanted)
	return {
		at = Time.get_ticks_msec(), x = player.body.x, y = player.body.y, z = player.body.z, yaw = player.yaw, speed = player.speed, grounded = player.body.grounded,
		camera = [camera.global_position.x, camera.global_position.y, camera.global_position.z], turned = [world.orbit.yaw, world.orbit.pitch, world.orbit.distance],
		emote = me.animal.emote, sinking = player.sinking, floatie = me.animal.has_floatie, fishing = me.angler.phase, meal = me.skewer.phase, stage = me.skewer.stage,
		snow = me.thrower.phase, light = me.lamp.on, offer = player.offer.get("kind", ""), neighbor = player.neighbor.get("id", ""), near_snow = UiState.the.snowball,
		loops = loops, chat = UiState.the.chat.slice(-3).map(func(line: Dictionary) -> String: return line.title + "|" + "".join(line.parts.map(func(part: Dictionary) -> String: return str(part.get("text", part))))),
		board = str(UiState.the.board), held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED,
	}
