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
		nature.season = NATURE[spec.season]
		nature.plants = StringName(spec.get("plants", "all"))
	else: camera.look_at_from_position(Vector3(9, 5, 14), Vector3.UP)
	visitors = { me = { at = eyes - Vector3.UP * 0.85, speed = 0.0 } }
	Here.land = StandinLand.new(load("res://tests/standin.res"))
	add_child(nature)
	var began := Time.get_ticks_msec()
	await nature.make(Here.land)
	print("made in %d ms" % (Time.get_ticks_msec() - began))
	nature.melt(0, 0, 0, 1)
	for i in roundi(SETTLES / STEP): heaven.update(STEP, eyes, camera)
	_turn_camera(0)
	add_child(Shot.new())

func _process(seconds: float) -> void:
	if not nature.is_made: return
	_turn_camera(seconds)
	frames += 1
	if frames != 90: return
	print("%d draw calls, %d objects, %d triangles, %.1f ms" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), 1000 / maxf(1, Performance.get_monitor(Performance.TIME_FPS))])

func _turn_camera(seconds: float) -> void:
	heaven.update(seconds, eyes, camera)
	nature.update(seconds, visitors, camera, eyes, heaven.weather_now)
