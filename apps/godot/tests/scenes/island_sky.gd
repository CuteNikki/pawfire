extends Node3D
# Everyone's camp with everything that falls, flies and glows there: rain under no roof, leaves off the trees, fireflies at flowers,
# for tools/shot

const HOURS := { sunrise = 6.0, noon = 12.0, evening = 18.5, sunset = 20.1, night = 0.0 }
const STEP := 0.1
const SETTLES := 60.0
const EYES := 0.85
# After so many frames it says how much there is to draw
const COUNTED := 60

var heaven := Heaven.new()
var nature := Nature.new()
var camera := Camera3D.new()
var eyes := Vector3(0, 1, 5)
var frames := 0

func _ready() -> void:
	add_child(camera)
	camera.near = 0.1
	camera.far = 600
	camera.look_at_from_position(Vector3(9, 5, 14), Vector3.UP)
	add_child(heaven)
	var spec := Shot.spec
	heaven.set_shadows(spec.get("shadows", "fine"))
	if spec:
		Shot.aim(camera)
		eyes = Shot.point([spec.me.x, spec.me.y + EYES, spec.me.z])
		heaven.hour = HOURS[spec.time]
		heaven.weather = spec.weather
		heaven.season = spec.season
		nature.season = StringName(Season.nature_of(spec.season))
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	add_child(nature)
	await nature.make(Here.land)
	heaven.settle(Here.land, nature.growing.shared_flowers, nature.puddles)
	for i in roundi(SETTLES / STEP): SharedTime.exact += STEP; heaven.update(STEP, eyes, camera)
	add_child(Shot.new())

func _process(seconds: float) -> void:
	if not nature.is_made: return
	SharedTime.exact += seconds; heaven.update(seconds, eyes, camera)
	nature.update(seconds, { me = { at = eyes - Vector3.UP * EYES, speed = 0.0 } }, camera, eyes, heaven.weather_now)
	frames += 1
	if frames == COUNTED: print("%d draw calls, %d triangles" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
