extends Node3D
# The animals of everyone's camp with what grows there, under the sky. Next to what tools/shot asks for, a picture may have `stage`
# for one of each kind in a row around that spot, holding still, `after` for how many seconds went by before, and `guest` for
# someone who sits still long enough to get a butterfly on their head. With `follows`, the camera is next to one of that kind, and
# someone who runs into it so many seconds before the picture `scares` it. `person` has the player stand there, and
# `thump` land there, up to 1 for the hardest.

const HOURS := { sunrise = 6.0, noon = 12.0, evening = 18.5, sunset = 20.1, night = 0.0 }
const STEP := 0.05
const SETTLES := 60.0
# Where each kind is on the stage, how far up its wings are, and which way it looks
const STAGE := {
	butterflies = [Vector3(-0.8, 0, 0), 0.3], bees = [Vector3(-0.45, 0, 0), 0.35], ladybugs = [Vector3(-0.2, 0, 0), 0.0],
	dragonflies = [Vector3(0.1, 0, 0), 0.1], birds = [Vector3(0.6, -0.1, 0), -1.25], gulls = [Vector3(0, 1.2, -2), 0.14],
}
const TURNED := 0.7

var heaven := Heaven.new()
var nature := Nature.new()
var things := Things.new()
var lamps := Lamps.new()
var creatures := Creatures.new()
var camera := Camera3D.new()
var visitor := Visitor.new()
var visitors: Array[Visitor] = []
var is_ready := false
var frames := 0
var spent := 0

func _ready() -> void:
	add_child(camera)
	camera.near = 0.1
	camera.far = 600
	add_child(heaven)
	var spec := Shot.spec
	Shot.aim(camera)
	var me := Shot.point([spec.me.x, spec.me.y, spec.me.z])
	heaven.hour = spec.get("hour", HOURS[spec.time])
	heaven.weather = spec.weather
	heaven.season = spec.season
	nature.season = StringName(spec.season)
	creatures.season = spec.season
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	add_child(nature)
	await nature.make(Here.land, INF)
	things.season = StringName(spec.season)
	add_child(lamps)
	lamps.set_shadows("fine")
	heaven.set_shadows("fine")
	add_child(things)
	await things.make(Here.land, Here.extras, lamps)
	creatures.log_top = things.log_top
	add_child(creatures)
	if spec.has("person"):
		var person := Animal.new(spec.look)
		person.position = me
		person.rotation.y = spec.me.yaw
		add_child(person)
		person.set_who("test")
		for i in 60: person.update(Animal.State.new(), 1.0 / 60.0)
	creatures.flowers = nature.growing.shared_flowers
	creatures.bushes = nature.growing.bushes()
	await creatures.make(Here.land, INF)
	for i in roundi(SETTLES / STEP): SharedTime.exact += STEP; heaven.update(STEP, me, camera)
	if spec.has("thump"): heaven.flying.thump(me, &"dirt", spec.thump)
	if spec.has("thump"): for i in 4: SharedTime.exact += STEP; heaven.update(STEP, me, camera)
	if spec.has("stage"):
		for kind: String in STAGE:
			var flock: Flock = creatures.get_node(kind)
			var critter := flock.critters[0]
			critter.at = Shot.point(spec.stage) + STAGE[kind][0]
			critter.heading = TURNED
			critter.size = 1
			critter.wings = Vector3(STAGE[kind][1], 0, 0)
			critter.slot = 0
			flock.multimesh.visible_instance_count = 1
			flock.visible = true
			flock._show(critter)
		add_child(Shot.new())
		return
	if spec.get("guest", false):
		visitor.at = me
		visitor.head = me + Vector3.UP
		visitor.still = 60
		visitors.append(visitor)
		# Up to where one of them comes to visit
		SharedTime.exact = 0.0
		while not creatures.host: _go()
	for i in roundi(spec.get("after", 5) / STEP): _go()
	if spec.has("follows"): _follow(spec.follows)
	is_ready = true
	add_child(Shot.new())

func _go() -> void:
	SharedTime.exact += STEP
	creatures.update(STEP, visitors, heaven.dark, 0, camera)

# The one that has the most others around it
func _follow(kind: String) -> void:
	var critters: Array[Critter] = creatures.get_node(kind).critters
	var best := critters[0]
	var most := 0
	for critter in critters:
		var others := critters.filter(func(one: Critter) -> bool: return one.at.distance_to(critter.at) < 10).size()
		if others > most and not Roofs.is_under(Here.land, critter.at.x, critter.at.z, 1):
			most = others
			best = critter
	var offset := Shot.point(Shot.spec.camera) - Shot.point(Shot.spec.at)
	camera.look_at_from_position(best.at + offset, best.at)
	for i in roundi(5 / STEP): _go()
	if not Shot.spec.has("scares"): return
	visitor.at = best.at + Vector3.RIGHT
	visitor.head = visitor.at + Vector3.UP
	visitors.append(visitor)
	for i in roundi(Shot.spec.scares / STEP): _go()
	visitors.clear()
	camera.look_at_from_position(best.at + offset, best.at)

func _process(seconds: float) -> void:
	SharedTime.exact += seconds; heaven.update(seconds, camera.global_position, camera)
	if not things.is_made: return
	things.update(seconds, camera, camera.global_position, heaven.dark)
	lamps.dark = heaven.dark
	lamps.update(seconds, camera.global_position)
	if not is_ready: return
	nature.update(seconds, {}, camera, camera.global_position, heaven.weather_now)
	var began := Time.get_ticks_usec()
	creatures.update(seconds, visitors, heaven.dark, 0, camera)
	spent += Time.get_ticks_usec() - began
	frames += 1
	if frames != 90: return
	print("%.3f ms a frame, %d flowers" % [spent / 1000.0 / frames, creatures.flowers.size()])
	for flock: Flock in creatures.get_children(): print(flock.name, " ", flock.near.size(), " of ", flock.critters.size())
	var before := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	creatures.visible = false
	for i in 3: await get_tree().process_frame
	print("%d draw calls" % (before - Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	creatures.visible = true
