extends SceneTree
# FILM=<what film.ts has written> godot --fixed-fps 60 --resolution 2560x1600 --path . --script tools/film/film.gd: films the real game, with a
# pretend camp. Its clock waits for every picture, so films are smooth however long those take. With POSES=<some folder> it also writes down there
# what everyone looks like in each picture, for poses.ts to compare films.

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
# How long whoever is cut out has their eyes open, in steps
const AWAKE := 12
# How long everything may take to be there, in steps
const PATIENCE := 60 * STEPS
const SECOND := 1000.0
# How long before a film everyone begins to do the same as in the others, in seconds
const SETTLES := 4.0

# Comes after everything else in the game, right before the picture is drawn
class Last extends Node:
	var does: Callable
	func _init(its_does: Callable) -> void:
		process_priority = 10000
		does = its_does
	func _process(_seconds: float) -> void: does.call()

# Does one thing of its own while nothing is up, from the beginning of a film on
class OneThing extends Takes:
	var does := &""
	var seconds := func() -> float: return 0.0
	func update(action: StringName, _who: int, _time: float, _times: int) -> void:
		var all := Poses.ways_of(action)
		style = maxi(0, all.find_custom(func(way: Callable) -> bool: return way.get_method() == does))
		since = maxf(0.0, seconds.call())

# What it's like at the camp for those who are there, whatever the film shows: they do other things in each season, and by day and night
class FeltCamp extends CampNow:
	var felt := {}
	func follow(sky: Dictionary, now: float, seconds: float) -> bool:
		var its := {
			time = sky.time.merged({ hour = felt.hour }, true), season = sky.season.merged({ season = felt.season }, true),
			weather = sky.weather.merged({ auroras = "never" }, true),
		}
		return super(its, now, seconds)

var film: Dictionary
var world: World
var stage: FilmStage
# Which picture of the film it is, those before its beginning are below 0, and which step of the game that is
var _at := 0
var _step := 0
var _is_on := false
# What everyone looked like in each step before the beginning: see `_come_back`
var _before: Dictionary[int, Dictionary] = {}
# What `_lower_aurora` and `_raise_sea` have changed, as it would be loaded anew otherwise
var _changed: Array[Resource] = []
# While they glide: how the game last had them, and how they were put instead
var _own := {}
var _put := {}
var _slow := 0.0
var _short := 0.0
# Where fingers were that touch the screen
var _fingers: Dictionary[int, Vector2] = {}

func _initialize() -> void:
	film = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("FILM")))
	ServerClock.film = CLOCK
	if film.sky.has("low"): _lower_aurora(film.sky.low)
	if film.view.has("tide"): _raise_sea(film.view.tide)
	if film.view.has("mown"): _mow(film.view.mown)
	Settings.change(FINEST.merged(film.get("settings", {}), true), false)
	if film.has("plays"):
		Ui.is_coarse = not film.has("computer")
		if Ui.is_coarse: Ui.device = &"touch"
		# Someone who has played before needs no hints
		for what: StringName in HintRow.FIRST: Learned.master(what)
	change_scene_to_file("res://game/main.tscn")
	_make()

func _process(seconds: float) -> bool:
	ServerClock.film += seconds * SECOND
	return false

# Lets northern lights hang lower than in the game, where the camera would have to look up to see them
func _lower_aurora(share: float) -> void:
	for file: String in ["aurora.gdshaderinc", "aurora.gdshader"]:
		var sky: Resource = load("res://game/sky/" + file)
		sky.code = sky.code.replace("curtain.y", "curtain.y * %f" % share)
		_changed.append(sky)

# How deep it is has to go along, or everything that's under water now would be white like a beach. Where it is, is up to `_aim`.
func _raise_sea(by: float) -> void:
	var sea: Shader = load("res://game/island/sea.gdshader")
	for what: String in ["float depth = ", "float beach = "]: sea.code = sea.code.replace(what, what + "%f + " % by)
	_changed.append(sea)

# Leaves out the grass that's closer than this, of which only the tips would be in the picture
func _mow(to: float) -> void:
	var grass: Shader = load("res://game/island/grass.gdshader")
	var near := "grows = grows && distance(at, eye.xz) < ends"
	grass.code = grass.code.replace(near, near + " && dot(at - eye.xz, -normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xz)) > %f" % to)
	_changed.append(grass)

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
	if film.has("plays"): session.update({ look = FilmStage.look_of(film.plays), kept = film.get("kept", []).map(FilmStage.look_of) })
	if film.has("alike"):
		# It stays the same object, which is known in several places
		world.camp_now.set_script(FeltCamp)
		world.camp_now.set("felt", film.alike)
	stage = FilmStage.new(film, about, session.look)
	session.stand_in = stage
	session.join({})
	session.stand_in = null
	if not film.has("plays"): root.add_child(Last.new(_aim))
	await _until(func() -> bool: return session.phase == "playing" and world.others.size() >= film.guests.size() and world.scene.nature.is_made, "everyone")
	if not film.has("plays"): for one: CanvasLayer in root.find_children("*", "CanvasLayer", true, false): one.visible = film.has("voices") and one == world.above.get_parent()
	if film.get("wordless"):
		for things: Things in root.find_children("*", "Things", true, false):
			for one: MeshInstance3D in things.find_children("*", "MeshInstance3D", true, false):
				if one.material_override in [things.paints.signs.whole, things.paints.signs.clear]: one.visible = false
	stage.put(FilmStage._pose(film.me))
	if film.has("plays"): world.orbit.yaw = film.me.yaw + PI
	world.heaven.arrive()
	world.heaven.season_now = SeasonNow.new()
	if film.has("plays"): for what: String in film.get("orbit", {}): world.orbit.set(what, world.orbit.get(what) + film.orbit[what])
	if film.has("page"): main.ui.show_page(StringName(film.page))
	for words: String in film.get("presses", []):
		await _wait(STEPS)
		_click(words)
	var since := 0.0
	for cue: Dictionary in film.get("before", []):
		await _wait(roundi((cue.at - since) * STEPS))
		since = cue.at
		stage.play(cue)
	await _wait(roundi(film.waits * STEPS))
	# On the beat, if there is one, with all that comes before the beginning
	var beat: float = film.get("beat", 0.0)
	if beat: await _until(func() -> bool: return fposmod(world.session.now() / SECOND - film.begins / film.fps, beat) < 1.0 / STEPS, "the beat")
	if film.has("alike"): await _get_alike(film.alike.at)
	print("SIZE ", root.size)
	if film.has("cutouts"): await _cut_out()
	else:
		if film.has("mine"): root.add_child(Last.new(func() -> void: world.me.animal._face.wear(StringName(film.mine[0]), StringName(film.mine[1]))))
		await _shoot()
	# What was heard gets to its file a little later than the pictures
	if film.has("heard"): await _wait(STEPS)
	# Nothing has to be put away, and quitting takes a while
	OS.kill(OS.get_process_id())

# Waits until so many seconds after everyone came, on the camp's clock, which all movements and faces go by, however long loading took. Until then
# they get rid of all that's up to chance.
func _get_alike(at: float) -> void:
	var is_at := func(moment: float) -> bool: return world.session.now() > CLOCK + moment * SECOND - SECOND / STEPS / 2.0
	if is_at.call(at - SETTLES):
		printerr("ERROR: Everything was only there after %.1f s, too late to begin after %.1f s" % [(world.session.now() - CLOCK) / SECOND, at])
		OS.kill(OS.get_process_id())
	await _until(is_at.bind(at - SETTLES), "the moment to settle")
	# They look around every so often, all at the same time from now on
	world.awareness._looked = 0.0
	world.causes._owed = 0.0
	world.camp_now._owed = 0.0
	# Those further away wait until enough of them has moved to be seen, which is another moment on each screen
	for one: RemoteAvatar in world.others.values(): one._patience = 0.0
	await _until(is_at.bind(at), "the moment to begin")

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
	Sounds.listen(orbit.held[0], orbit.yaw)
	camera.fov = view.get("fov", FIELD)
	camera.near = view.get("near", 0.1)
	var heaven := world.heaven
	if film.sky.has("moon"): heaven.dome.set_shader_parameter("moon", camera.project_ray_normal(Vector2(film.sky.moon[0], film.sky.moon[1]) * Vector2(root.size)))
	if view.has("far"):
		camera.far = maxf(camera.far, view.far * 3.0)
		heaven.tell("haze_near", view.far * 1.4)
		heaven.tell("haze_far", view.far * 5.0)
	if view.has("tide"): world.scene.nature.sea.position.y = view.tide
	if not _is_on:
		_slow = SharedTime.slow()
		_short = SharedTime.short()
		return
	for i: String in film.get("still", {}):
		var skewer: Skewer = world.others[FilmStage.id_of(int(i))].skewer
		if skewer._snack: skewer._snack.since = world.session.now() - film.still[i] * SECOND
	var swing: float = sin(along / film.loop * TAU) * film.loop / 4.0
	heaven.tell("aurora_time", _slow + swing + film.sky.get("later", 0.0))
	heaven.dome.set_shader_parameter("time", _short + swing)
	heaven.clouds.material.set_shader_parameter("time", _slow + swing)
	heaven.clouds.rotation.y = fposmod((_slow + swing) * Clouds.DRIFT, TAU)
	_talk(along)
	var faces: Array = film.get("faces", [])
	for i in faces.size(): (world.others[FilmStage.id_of(i)] as Avatar).animal._face.wear(StringName(faces[i][0]), StringName(faces[i][1]))
	# So that nobody blinks in the picture that's there before it moves
	if film.has("cutouts") and _step < AWAKE: (world.others[FilmStage.id_of(0)] as Avatar).animal._face.wear(&"open", &"smile")
	_come_back()
	_step += 1

# Everyone with a voice has their microphone on, and is as loud as syllables come and go while it's their turn. Before the film nobody talks.
func _talk(along: float) -> void:
	var voices: Array = film.get("voices", [])
	for i in voices.size():
		var loud := 0.0
		for turn: Array in voices[i]:
			var part := clampf((along - turn[0]) * 6.0, 0.0, 1.0) * clampf((turn[1] - along) * 6.0, 0.0, 1.0)
			loud = maxf(loud, part * (0.5 + 0.28 * sin(along * 17.0 + i) + 0.2 * sin(along * 7.3 + i * 2.0)))
		(world.others[FilmStage.id_of(i)] as Avatar).show_voice(loud, loud > 0.0)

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
	var now := _own_poses()
	for id: String in now:
		var animal: Animal = world.others[id].animal
		var poses: Dictionary = _before[again][id]
		for bone in animal.figure.skeleton.get_bone_count():
			animal.figure.skeleton.set_bone_pose(bone, _between(now[id].bones[bone], poses.bones[bone], part))
		for node: Node3D in now[id].nodes: if poses.nodes.has(node): node.transform = _between(now[id].nodes[node], poses.nodes[node], part)
		for mesh: MeshInstance3D in now[id].shapes:
			for shape: String in now[id].shapes[mesh]:
				var to: Variant = poses.shapes.get(mesh, {}).get(shape)
				var from: Variant = now[id].shapes[mesh][shape]
				if to != null and from != null: mesh.set(shape, lerp(from, to, part) if typeof(to) in [TYPE_FLOAT, TYPE_VECTOR3, TYPE_VECTOR4] else to)
		if part > 0.5: animal._face.wear(poses.face[0], poses.face[1])
	_own = now
	_put = _all_poses()

# What the game has them do. It doesn't move those who rest in every step, and then what's there is how far they glided in the last one: to glide
# on from that would take them ahead, and back again as soon as the game moves them.
func _own_poses() -> Dictionary:
	var now := _all_poses()
	for id: String in now:
		if not _put.has(id): continue
		for bone in now[id].bones.size(): if now[id].bones[bone] == _put[id].bones[bone]: now[id].bones[bone] = _own[id].bones[bone]
		for node: Node3D in now[id].nodes: if _put[id].nodes.has(node) and now[id].nodes[node] == _put[id].nodes[node]: now[id].nodes[node] = _own[id].nodes[node]
		for mesh: MeshInstance3D in now[id].shapes:
			if not _put[id].shapes.has(mesh): continue
			for shape: String in now[id].shapes[mesh]:
				if now[id].shapes[mesh][shape] == _put[id].shapes[mesh].get(shape): now[id].shapes[mesh][shape] = _own[id].shapes[mesh][shape]
	return now

static func _between(from: Transform3D, to: Transform3D, part: float) -> Transform3D:
	return to if part >= 1.0 or is_zero_approx(from.basis.determinant()) or is_zero_approx(to.basis.determinant()) else from.interpolate_with(to, part)

func _steps_each() -> int: return int(STEPS / film.fps)

func _all_poses() -> Dictionary:
	var all := {}
	for id: String in world.others:
		var avatar: Avatar = world.others[id]
		var skeleton := avatar.animal.figure.skeleton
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

# One line for each of them: which picture, who, their face, and where all of them is
func _write_down(to: FileAccess) -> void:
	var all := _all_poses()
	for id: String in all:
		var one: Dictionary = all[id]
		to.store_line("%d %s %s %s" % [_at, id, " ".join(one.face), var_to_str([one.bones, one.nodes.values(), one.shapes.values()]).remove_chars("\n")])

func _shoot() -> void:
	var skips := _steps_each()
	# The frame that this is in counts as well, and is over before the first picture
	_step = int(film.get("begins", 0)) * skips - 1
	_is_on = true
	var cues: Array = film.get("cues", [])
	var clicks: Array = film.get("clicks", [])
	var keys: Array = film.get("keys", [])
	print("BEGINS ", Engine.get_process_frames(), " after ", (world.session.now() - CLOCK) / SECOND)
	var poses: FileAccess = null
	if OS.has_environment("POSES"): poses = FileAccess.open(OS.get_environment("POSES").path_join(film.name + ".txt"), FileAccess.WRITE)
	var ffmpeg := OS.execute_with_pipe("ffmpeg", film.ffmpeg) if film.has("ffmpeg") else {}
	for i in range(int(film.get("begins", 0)), int(film.ends)):
		_at = i
		while cues and cues[0].at <= i / float(film.fps): stage.play(cues.pop_front())
		while clicks and clicks[0][0] <= i / float(film.fps): _click(clicks.pop_front()[1])
		while keys and keys[0][0] <= i / float(film.fps): _hold(keys.pop_front())
		for k in skips:
			for finger: int in film.get("fingers", []).size(): _touch(finger, i / float(film.fps) + k / float(STEPS))
			await process_frame
		await RenderingServer.frame_post_draw
		if poses: _write_down(poses)
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		if ffmpeg: ffmpeg.stdio.store_buffer(picture.get_data())
		else: picture.save_png(film.picture)
	if poses: poses.close()
	if ffmpeg:
		ffmpeg.stdio.close()
		while OS.is_process_running(ffmpeg.pid): await create_timer(0.05).timeout

# Presses the button with these words
func _click(words: String) -> void:
	for button: Button in root.find_children("*", "Button", true, false):
		if words in [button.text, button.accessibility_name] and button.is_visible_in_tree(): button.pressed.emit()

# A key that goes down or up: [when, which, whether it's down]
func _hold(key: Array) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = OS.find_keycode_from_string(key[1])
	event.keycode = event.physical_keycode
	event.pressed = key[2]
	Input.parse_input_event(event)

# Where a finger of whoever plays is on the screen by now, and whether it still is
func _touch(finger: int, now: float) -> void:
	var way: Array = film.fingers[finger]
	var is_down: bool = now >= way[0][0] and now < way[-1][0]
	if not is_down and not _fingers.has(finger): return
	var next := clampi(way.find_custom(func(there: Array) -> bool: return there[0] > now), 1, way.size() - 1) if is_down else way.size() - 1
	var part := clampf((now - way[next - 1][0]) / (way[next][0] - way[next - 1][0]), 0.0, 1.0)
	var at := Vector2(way[next - 1][1], way[next - 1][2]).lerp(Vector2(way[next][1], way[next][2]), part) * Vector2(root.size)
	var event: InputEvent
	if is_down and _fingers.has(finger):
		event = InputEventScreenDrag.new()
		event.relative = at - _fingers[finger]
	else:
		event = InputEventScreenTouch.new()
		event.pressed = is_down
	event.index = finger
	event.position = at
	if is_down: _fingers[finger] = at
	else: _fingers.erase(finger)
	Input.parse_input_event(event)

# The first one in each of these looks, without anything around, and each does something. Every picture is there once before black and once
# before white: what differs is see-through.
func _cut_out() -> void:
	var avatar: Avatar = world.others[FilmStage.id_of(0)]
	var ffmpeg := OS.execute_with_pipe("ffmpeg", film.ffmpeg)
	# What the camera doesn't see gives no light either
	for light: Light3D in root.find_children("*", "Light3D", true, false): light.set_layer_mask_value(ALONE, true)
	var skips := _steps_each()
	for cutout: Dictionary in film.cutouts:
		avatar.set_look(FilmStage.look_of(cutout.look))
		var takes := OneThing.new()
		takes.does = StringName(cutout.does)
		takes.seconds = func() -> float: return _step / float(STEPS) if _is_on else 0.0
		avatar.animal._takes = takes
		await _wait(roundi(film.waits * STEPS))
		for node: VisualInstance3D in avatar.find_children("*", "VisualInstance3D", true, false):
			if not node is Light3D: node.set_layer_mask_value(ALONE, not node is ContactShadow)
		_before.clear()
		_own.clear()
		_put.clear()
		_step = -int(film.glides) * skips - 1
		_is_on = true
		for i in range(-int(film.glides), roundi(film.loop * film.fps)):
			if i == int(film.glides) and Emotes.SETS.has(StringName(cutout.does)): avatar.act_out(cutout.does)
			for k in skips: await process_frame
			await RenderingServer.frame_post_draw
			if i >= 0: for ground: Color in [Color.BLACK, Color.WHITE]: ffmpeg.stdio.store_buffer(_before_ground(ground))
		_is_on = false
	ffmpeg.stdio.close()
	while OS.is_process_running(ffmpeg.pid): await create_timer(0.05).timeout

func _before_ground(ground: Color) -> PackedByteArray:
	var camera := world.orbit.camera
	var usual := camera.cull_mask
	camera.cull_mask = 1 << ALONE - 1
	RenderingServer.set_default_clear_color(ground)
	# The picture of the first one is only there after the second
	for i in 3: RenderingServer.force_draw()
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	camera.cull_mask = usual
	return picture.get_data()
