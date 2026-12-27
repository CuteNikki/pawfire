extends Node3D
# Everyone's camp with everything that grows there, under the sky. Next to what tools/shot asks for, a picture may have `sway` for
# how many seconds went by, and `plants` for the setting.

const HOURS := { sunrise = 6.0, noon = 12.0, evening = 18.5, sunset = 20.1, night = 0.0 }
const NATURE := { spring = &"spring", summer = &"summer", fall = &"fall", winter = &"winter" }
const STEP := 0.1
const SETTLES := 60.0

var heaven := Heaven.new()
var nature := Nature.new()
var camera := Camera3D.new()
var visitors := {}
var eyes := Vector3(0, 1.0, 5)
var turn := 0.0
var frames := 0

func _ready() -> void:
	add_child(camera)
	camera.near = 0.1
	camera.far = 600
	add_child(heaven)
	heaven.set_shadows("simple")
	var spec := Shot.spec
	if spec:
		Shot.aim(camera)
		eyes = Shot.point([spec.me.x, spec.me.y + 0.85, spec.me.z])
		heaven.hour = HOURS[spec.time]
		heaven.weather = spec.weather
		heaven.season = spec.season
		heaven.aurora = spec.get("aurora", "none")
		nature.season = NATURE[spec.season]
		nature.plants = StringName(spec.get("plants", "all"))
	else: camera.look_at_from_position(Vector3(9, 5, 14), Vector3.UP)
	visitors = { me = { at = eyes - Vector3.UP * 0.85, speed = 0.0 } }
	var began := Time.get_ticks_msec()
	await Here.travel_to(StringName(spec.get("size", Land.HUB_SIZE)), spec.get("seed", Land.HUB_SEED))
	print("land grown in %d ms" % (Time.get_ticks_msec() - began))
	add_child(nature)
	began = Time.get_ticks_msec()
	await nature.make(Here.land)
	print("made in %d ms" % (Time.get_ticks_msec() - began))
	nature.melt(0, 0, 0, 1)
	for i in roundi(SETTLES / STEP): SharedTime.exact += STEP; heaven.update(STEP, eyes, camera)
	_turn_camera(0)
	if spec.get("acts"): await _act(spec.acts)
	add_child(Shot.new())

func _process(seconds: float) -> void:
	if not nature.is_made: return
	_turn_camera(seconds)
	frames += 1
	if frames != 90: return
	if Shot.spec.get("parts", false): await _count_parts()
	print("%d draw calls, %d objects, %d triangles, %.1f ms" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), 1000 / maxf(1, Performance.get_monitor(Performance.TIME_FPS))])

func _turn_camera(seconds: float) -> void:
	SharedTime.exact += seconds; heaven.update(seconds, eyes, camera)
	nature.update(seconds, visitors, camera, eyes, heaven.weather_now)

# What each part takes, by what's left without it
func _count_parts() -> void:
	var before := _drawn()
	for part: Node3D in nature.find_children("*", "Node3D", false, false) + nature.growing.find_children("*", "Node3D", false, false):
		if not part.visible or part == nature.growing: continue
		part.visible = false
		for i in 3: await get_tree().process_frame
		var now := _drawn()
		part.visible = true
		if now != before: print("%s: %d draw calls, %d triangles" % [part.name, before.x - now.x, before.y - now.y])
	for i in 3: await get_tree().process_frame

func _drawn() -> Vector2i:
	return Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))

# Someone walks from one spot to another in 3 seconds, leaving prints, or a trail in the water, and jumps at the end
func _act(way: Array) -> void:
	const STEPS := 180
	const SECONDS := 3.0
	var from := Vector2(way[0], way[1])
	var to := Vector2(way[2], way[3])
	var yaw := atan2(to.x - from.x, to.y - from.y)
	var speed := from.distance_to(to) / SECONDS
	for i in STEPS:
		var at := from.lerp(to, i / float(STEPS))
		var ground := Here.land.terrain_height(at.x, at.y)
		var feet := Vector3(at.x, maxf(ground, -0.5), at.y)
		visitors.walker = { at = feet, speed = speed }
		if i % 18 == 0: nature.footprints.leave(feet, yaw, Footing.ground_at(Here.land, at.x, at.y), 1 if i % 36 else -1, SharedTime.exact)
		nature.footprints.tell(SharedTime.exact)
		if i == STEPS - 14: nature.splashes.puddle(feet, 1)
		if i == STEPS - 25: nature.splashes.plop(at.x, at.y, 1)
		_turn_camera(SECONDS / STEPS)
	set_process(false)
