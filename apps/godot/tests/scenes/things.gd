extends Node3D
# Everyone's camp with everything made by hand, under the sky and among everything that grows there. Next to what tools/shot asks
# for, a picture may have `bare` to leave out what grows, and `lit` for which of the smaller fires burn,
# `size` and `seed` for another island, `then` for the season it changes to, and `tails` for where burning tails are, each as
# [x, y, z, how long it has burned].

const HOURS := { sunrise = 6.0, noon = 12.0, evening = 18.5, sunset = 20.1, night = 0.0 }
const NATURES := { winter = &"winter", christmas = &"winter", newyear = &"winter", valentines = &"spring", easter = &"spring", spring = &"spring", pride = &"summer", summer = &"summer", halloween = &"fall", fall = &"fall" }
const STEP := 0.1
const SETTLES := 60.0
const CHANGES := 2.0

var heaven := Heaven.new()
var nature := Nature.new()
var lamps := Lamps.new()
var things := Things.new()
var camera := Camera3D.new()
var eyes := Vector3(0, 1.0, 5)
var is_bare := false
var frames := 0
var spent := 0
var tails: Array[TailFire] = []

func _ready() -> void:
	add_child(camera)
	camera.near = 0.1
	camera.far = 600
	add_child(heaven)
	heaven.set_shadows("simple")
	add_child(lamps)
	var season := "summer"
	var spec := Shot.spec
	if spec:
		Shot.aim(camera)
		eyes = Shot.point([spec.me.x, spec.me.y + 0.85, spec.me.z])
		heaven.hour = HOURS[spec.time]
		heaven.weather = spec.weather
		season = spec.season
		is_bare = spec.get("bare", false)
	else: camera.look_at_from_position(Vector3(9, 5, 14), Vector3.UP)
	heaven.season = season
	nature.season = NATURES[season]
	nature.plants = &"some"
	await Here.travel_to(StringName(spec.get("size", "huge")), int(spec.get("seed", 153)))
	for fire: int in spec.get("lit", []): Here.set_lit(fire, true)
	add_child(nature)
	if is_bare:
		await nature.maps.make(Here.land, Pause.new(INF))
		nature.add_child(nature.terrain)
		await nature.terrain.make(nature.maps, Pause.new(INF))
	else: await nature.make(Here.land)
	things.season = StringName(season)
	add_child(things)
	var began := Time.get_ticks_msec()
	await things.make(Here.land, Here.extras, lamps)
	print("things made in %d ms" % (Time.get_ticks_msec() - began))
	things.melts = nature.melt
	for i in roundi(SETTLES / STEP):
		SharedTime.exact += STEP; heaven.update(STEP, eyes, camera)
		lamps.update(STEP, eyes)
	if spec.has("then"):
		await get_tree().create_timer(CHANGES).timeout
		things.season = StringName(spec.then)
		await get_tree().create_timer(CHANGES).timeout
	for one: Array in spec.get("tails", []):
		var tail := TailFire.new()
		add_child(tail)
		tail.position = Vector3(one[0], one[1], one[2])
		tail.light()
		tails.append(tail)
	_turn(0)
	add_child(Shot.new())

func _process(seconds: float) -> void:
	if not things.is_made: return
	_turn(seconds)
	frames += 1
	if frames != 90: return
	print("%d draw calls, %d objects, %d triangles, things take %.3f ms" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), spent / 90000.0])

func _turn(seconds: float) -> void:
	SharedTime.exact += seconds; heaven.update(seconds, eyes, camera)
	if not is_bare: nature.update(seconds, {}, camera, eyes, heaven.weather_now)
	for i in tails.size(): tails[i].age = Shot.spec.tails[i][3]
	var began := Time.get_ticks_usec()
	things.update(seconds, camera, eyes, heaven.dark)
	lamps.update(seconds, eyes)
	spent += Time.get_ticks_usec() - began
