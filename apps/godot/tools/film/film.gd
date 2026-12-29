extends SceneTree
# FILM=<what film.ts has written> godot --fixed-fps 60 --resolution 2560x1600 --path . --script tools/film/film.gd: films the real game, with a
# pretend camp. Its clock waits for every picture, so films are smooth however long those take.

const FilmStage := preload("res://tools/film/film_stage.gd")
const FINEST := {
	auto_quality = false, resolution = &"extra", shadows = &"fine", shadow_distance = &"far", lamps = &"12", plants = &"all", particles = &"all", smoothing = &"8",
	animals = false, frames = &"all", frames_away = &"all", vsync = &"off", less_motion = false,
}
const CLOCK := 1000000.0
# How many steps the game takes in a second
const STEPS := 60
const FIELD := 38.0
# The layer that only shows whoever is cut out
const ALONE := 20
# How long everything may take to be there, in steps
const PATIENCE := 60 * STEPS
const SECOND := 1000.0

# Comes after everything else in the game, right before the picture is drawn
class Last extends Node:
	var does: Callable
	func _init(its_does: Callable) -> void:
		process_priority = 10000
		does = its_does
	func _process(_seconds: float) -> void: does.call()

var film: Dictionary
var world: World
var stage: FilmStage
# Which picture of the film it is, those before its beginning are below 0, and which step of the game that is
var _at := 0
var _step := 0
var _is_on := false
# What everyone looked like in each step before the beginning: see `_come_back`
var _before: Dictionary[int, Dictionary] = {}
var _slow := 0.0
var _short := 0.0

func _initialize() -> void:
	film = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("FILM")))
	ServerClock.film = CLOCK
	Settings.change(FINEST.merged(film.get("settings", {}), true), false)
	if film.has("plays"):
		Ui.is_coarse = true
		Ui.device = &"touch"
		# Someone who has played before needs no hints
		for what: StringName in HintRow.FIRST: Learned.master(what)
	change_scene_to_file("res://game/main.tscn")
	_make()

func _process(seconds: float) -> bool:
	ServerClock.film += seconds * SECOND
	return false

func _wait(steps: int) -> void: for i in steps: await process_frame

func _until(is_so: Callable, what: String) -> void:
	for i in PATIENCE:
		if is_so.call(): return
		await process_frame
	printerr("Never came: ", what)
	OS.kill(OS.get_process_id())

func _make() -> void:
	await process_frame
	await process_frame
	var main: Main = current_scene
	world = main.world
	await _until(func() -> bool: return world.scene != null and world.scene.nature.is_made, "the menu's island")
	var about: Dictionary = Camps.EVERYONES_CAMP.merged(film.get("island", {}), true)
	var session := world.session
	if not session.is_here(about):
		await world.travel(about.island, int(about.seed))
		session.settle(about)
	if film.has("plays"): session.update({ look = FilmStage.look_of(film.plays) })
	stage = FilmStage.new(film, about, session.look)
	session.stand_in = stage
	session.join({})
	session.stand_in = null
	if not film.has("plays"): root.add_child(Last.new(_aim))
	await _until(func() -> bool: return session.phase == "playing" and world.others.size() >= film.guests.size() and world.scene.nature.is_made, "everyone")
	if not film.has("plays"): for one: CanvasLayer in root.find_children("*", "CanvasLayer", true, false): one.visible = false
	stage.put(FilmStage._pose(film.me))
	if film.has("plays"): world.orbit.yaw = film.me.yaw + PI
	world.heaven.arrive()
	world.heaven.season_now = SeasonNow.new()
	var since := 0.0
	for cue: Dictionary in film.get("before", []):
		await _wait(roundi((cue.at - since) * STEPS))
		since = cue.at
		stage.play(cue)
	await _wait(roundi(film.waits * STEPS))
	# On the beat, if there is one, with all that comes before the beginning
	var beat: float = film.get("beat", 0.0)
	if beat: await _until(func() -> bool: return fposmod(world.session.now() / SECOND - film.begins / film.fps, beat) < 1.0 / STEPS, "the beat")
	print("SIZE ", root.size)
	if film.has("cutouts"): await _cut_out()
	else: await _shoot()
	# Nothing has to be put away, and quitting takes a while
	OS.kill(OS.get_process_id())

# Holds the camera, and hides whoever holds it. The sky never comes back in time for a film to start over, so it goes back and forth
# instead, once for every round.
func _aim() -> void:
	if world.me: world.me.visible = false
	var view: Dictionary = film.view
	var orbit := world.orbit
	var along := _at / float(film.fps)
	if view.has("around"):
		var turn: float = view.turn + view.by * along
		var middle := Vector3(view.around[0], 0, view.around[1])
		orbit.held = [middle + Vector3(sin(turn) * cos(view.up), sin(view.up), cos(turn) * cos(view.up)) * view.away, middle]
	else:
		var floor_height := Here.land.floor_height(view.floor[0], view.floor[1])
		var spots: Array[Vector3] = []
		for spot: Array in [view.from, view.to]: spots.append(Vector3(spot[0], spot[1] + floor_height, spot[2]))
		orbit.held = spots
	var camera := orbit.camera
	camera.look_at_from_position(orbit.held[0], orbit.held[1])
	# Those who hug turn their faces to whoever is looking, and hearts do too
	var back := orbit.held[0] - orbit.held[1]
	orbit.yaw = atan2(back.x, back.z)
	camera.fov = view.get("fov", FIELD)
	camera.near = view.get("near", 0.1)
	var heaven := world.heaven
	if view.has("far"):
		camera.far = maxf(camera.far, view.far * 3.0)
		heaven.tell("haze_near", view.far * 1.4)
		heaven.tell("haze_far", view.far * 5.0)
	if not _is_on:
		_slow = SharedTime.slow()
		_short = SharedTime.short()
		return
	for i: String in film.get("still", {}):
		var skewer: Skewer = world.others[FilmStage.id_of(int(i))].skewer
		if skewer._snack: skewer._snack.since = world.session.now() - film.still[i] * SECOND
	var swing: float = sin(along / film.loop * TAU) * film.loop / 4.0
	heaven.tell("aurora_time", _slow + swing)
	heaven.dome.set_shader_parameter("time", _short + swing)
	heaven.clouds.material.set_shader_parameter("time", _slow + swing)
	heaven.clouds.rotation.y = fposmod((_slow + swing) * Clouds.DRIFT, TAU)
	_come_back()
	_step += 1

# A picture that fades into the first one shows heads and tails twice, so everyone is on their way back before it ends: they glide into
# what they did right before the beginning, and then do that again.
func _come_back() -> void:
	var steps := _steps_each()
	var glides: int = film.get("glides", 0) * steps
	if not glides: return
	if _step < 0: _before[_step] = _all_poses()
	var again := _step - roundi(film.loop * STEPS)
	var part := smoothstep(0.0, 1.0, (again - _before.keys().min()) / float(glides)) if _before else 0.0
	if again >= 0 or not _before.has(again) or part <= 0.0: return
	var now := _all_poses()
	for id: String in now:
		var animal: Animal = world.others[id].animal
		var poses: Dictionary = _before[again][id]
		for bone in animal._skeleton.get_bone_count():
			animal._skeleton.set_bone_pose(bone, _between(now[id].bones[bone], poses.bones[bone], part))
		for node: Node3D in now[id].nodes: if poses.nodes.has(node): node.transform = _between(now[id].nodes[node], poses.nodes[node], part)
		for mesh: MeshInstance3D in now[id].shapes:
			for shape: String in now[id].shapes[mesh]:
				var to: Variant = poses.shapes.get(mesh, {}).get(shape)
				var from: Variant = now[id].shapes[mesh][shape]
				if to != null and from != null: mesh.set(shape, lerp(from, to, part) if typeof(to) in [TYPE_FLOAT, TYPE_VECTOR3, TYPE_VECTOR4] else to)
		if part > 0.5: animal._face.wear(poses.face[0], poses.face[1])

static func _between(from: Transform3D, to: Transform3D, part: float) -> Transform3D:
	return to if part >= 1.0 or is_zero_approx(from.basis.determinant()) or is_zero_approx(to.basis.determinant()) else from.interpolate_with(to, part)

func _steps_each() -> int: return int(STEPS / film.fps)

func _all_poses() -> Dictionary:
	var all := {}
	for id: String in world.others:
		var avatar: Avatar = world.others[id]
		var skeleton := avatar.animal._skeleton
		var one := { bones = [], nodes = {}, shapes = {}, face = [avatar.animal._face._eyes, avatar.animal._face._mouth] }
		for bone in skeleton.get_bone_count(): one.bones.append(skeleton.get_bone_pose(bone))
		for node: Node3D in [avatar] + avatar.find_children("*", "Node3D", true, false):
			one.nodes[node] = node.transform
			if node is MeshInstance3D:
				one.shapes[node] = {}
				for property in node.get_property_list():
					if property.name.begins_with("instance_shader_parameters/"): one.shapes[node][property.name] = node.get(property.name)
		all[id] = one
	return all

func _shoot() -> void:
	var skips := _steps_each()
	_step = int(film.get("begins", 0)) * skips
	_is_on = true
	var cues: Array = film.get("cues", [])
	var ffmpeg := OS.execute_with_pipe("ffmpeg", film.ffmpeg) if film.has("ffmpeg") else {}
	for i in range(int(film.get("begins", 0)), int(film.ends)):
		_at = i
		while cues and cues[0].at <= i / float(film.fps): stage.play(cues.pop_front())
		for k in skips: await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		if ffmpeg: ffmpeg.stdio.store_buffer(picture.get_data())
		else: picture.save_png(film.picture)
	if ffmpeg:
		ffmpeg.stdio.close()
		while OS.is_process_running(ffmpeg.pid): await create_timer(0.05).timeout

# The first one in each of these looks, without anything around: once before black and once before white. What differs is see-through.
func _cut_out() -> void:
	var avatar: Avatar = world.others[FilmStage.id_of(0)]
	var file := FileAccess.open(film.picture, FileAccess.WRITE)
	# What the camera doesn't see gives no light either
	for light: Light3D in root.find_children("*", "Light3D", true, false): light.set_layer_mask_value(ALONE, true)
	for look: String in film.cutouts:
		avatar.set_look(FilmStage.look_of(look))
		await _wait(roundi(film.waits * STEPS))
		avatar.animal._face.wear(&"open", &"smile")
		for node: VisualInstance3D in avatar.find_children("*", "VisualInstance3D", true, false):
			if not node is Light3D: node.set_layer_mask_value(ALONE, not node is ContactShadow)
		var camera := world.orbit.camera
		var usual := camera.cull_mask
		camera.cull_mask = 1 << ALONE - 1
		for ground: Color in [Color.BLACK, Color.WHITE]:
			RenderingServer.set_default_clear_color(ground)
			# The picture of the first one is only there after the second
			for i in 3: RenderingServer.force_draw()
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			file.store_buffer(picture.get_data())
		camera.cull_mask = usual
	file.close()
