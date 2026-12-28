class_name BenchmarkActor
extends RefCounted
# The one who plays in the benchmark: goes to places, looks around, and changes settings for a while (benchmark/scenes.ts)

const SKY: Dictionary[StringName, StringName] = { &"time": &"noon", &"weather": &"clear", &"season": &"summer", &"aurora": &"off" }
const PITCH := 0.3
const DISTANCE := 5.2
# How far from a fire they stand, in metres
const AWAY := 4.0
# How many places around it are tried
const WAYS := 24
# How far from any fire it's only woods, how far around someone there trees count, how far their branches reach and how much worse a
# place is with some of them right in front of the camera, for every quarter of a turn it makes, in metres
const FAR_FROM_FIRES := 14.0
const AMONG := 14.0
const BRANCHES := 3.2
const IN_THE_WAY := 12
const TREES: Array[StringName] = [&"pine", &"oak", &"birch"]
const EVERY := 3

# Walks to a goal as if they held a stick that way, and does nothing else that the player presses
class Legs extends Controls:
	var world: World
	# A Point, or null to stand still
	var goal: Point = null

	func _init(its_world: World) -> void:
		super(its_world.stick)
		world = its_world
	func input(_event: InputEvent) -> bool: return false
	func runs() -> bool: return goal != null
	func hurries() -> bool: return goal != null
	func lift() -> float: return 0.0
	func take_jump() -> bool: return false
	func directions() -> int: return 0
	func lean() -> float: return 1.0 if goal else -1.0
	# As seen from the camera
	func direction() -> Vector2:
		if not goal: return Vector2.ZERO
		var way := Vector2(goal.x - world.player.body.x, goal.z - world.player.body.z).normalized()
		var yaw := world.orbit.yaw
		return Vector2(way.x * cos(yaw) - way.y * sin(yaw), way.x * sin(yaw) + way.y * cos(yaw))

var world: World
var session: Session
var stage: Stage
var legs: Legs
# How long the last island took to be there, in ms, or 0 if it was already
var loading := 0.0
# See `find_woods`
var woods: Pose
var _own_controls: Controls

func _init(its_world: World) -> void:
	world = its_world
	session = world.session
	legs = Legs.new(world)
	_own_controls = world.controls
	_take_over(legs)

# The player has their legs back, and nothing on them of the weather they were in
func end() -> void:
	_take_over(_own_controls)
	world.me.animal.wet.dry()

func _take_over(controls: Controls) -> void:
	world.controls = controls
	world.player.controls = controls

func land() -> Land: return Here.land
func fire() -> Point: return land().fires[0] if land().fires else land().spawn
func spot(kind: StringName) -> Point:
	for one in land().spots: if one.kind == kind: return one
	return fire()
func hangout(kind: StringName) -> Point:
	for one in land().hangouts: if one.kind == kind: return one
	return fire()

# Where a path leads through the thickest woods, looking along it, with room for the camera to turn a while (see `turn`). Finding that
# takes a moment, which has no place in a scene.
func find_woods() -> Pose:
	var best := standing(land().spawn, land().heading)
	var most := -INF
	var trees := land().props.filter(func(prop: Prop) -> bool: return prop.kind in TREES)
	for way in land().ways:
		for i in range(0, way.spots.size() - 1, EVERY):
			var here := way.spots[i]
			if land().fire_near(here.x, here.z).distance_to(here) < FAR_FROM_FIRES or not Stage.has_room(here): continue
			var yaw := atan2(way.spots[i + 1].x - here.x, way.spots[i + 1].z - here.z)
			var around := trees.filter(func(tree: Prop) -> bool: return tree.distance_to(here) < AMONG)
			var good := around.size()
			for k in 4:
				var camera := here.beside(yaw + PI + k * PI / 6, DISTANCE)
				if around.any(func(tree: Prop) -> bool: return tree.distance_to(camera) < BRANCHES * tree.scale): good -= IN_THE_WAY
			if good <= most: continue
			most = good
			best = standing(here, yaw)
	return best

func float_them(on: bool) -> void:
	world.me.animal.has_floatie = on
	session.set_floatie(on)

# Changes settings for now, without keeping them
func change(changes: Dictionary) -> void: Settings.change(changes, false)

# At once, with the snow and the puddles that come with it
func set_sky(sky: Dictionary) -> void:
	change(SKY.merged(sky, true))
	world.heaven.weather_now = WeatherNow.new()
	world.heaven.season_now = SeasonNow.new()

static func standing(at: Point, yaw: float) -> Pose: return Pose.at(Vector3(at.x, Here.land.floor_height(at.x, at.z), at.z), yaw)

func put(pose: Pose) -> void:
	legs.goal = null
	stage.put(pose)
	look(pose.yaw)
	world.orbit.snap(world.player.eyes())

# With empty paws, dry, and nothing left of what they did before
func start_over() -> void:
	legs.goal = null
	var me := world.me
	for part: Object in [me.angler, me.skewer, me.thrower]: part.stop()
	world.set_light(false)
	float_them(false)
	world.snowballs.clear()
	me.animal.stop_looping()
	me.animal.wet.dry()
	me.tag.hush()

# Next to a fire, looking at it, where nothing is in the way, nor between the player and the camera
func put_at(place: Point, away := AWAY) -> void:
	var spot := place.beside(land().heading, away)
	var least := INF
	for i in WAYS:
		# To both sides, further and further around
		var turn := land().heading + (i + 1) / 2 * (1 if i % 2 else -1) * TAU / WAYS
		var there := place.beside(turn, away)
		var behind := 0
		for k in range(1, 4): behind += int(not Stage.has_room(place.beside(turn, away + DISTANCE * k / 3)))
		var bad := behind + (0 if Stage.has_room(there) else WAYS)
		if bad < least:
			least = bad
			spot = there
	put(standing(spot, atan2(place.x - spot.x, place.z - spot.z)))

# Has the camera look where `yaw` points, from behind the player
func look(yaw: float, pitch := PITCH) -> void:
	var orbit := world.orbit
	orbit.yaw = yaw + PI
	orbit.pitch = pitch
	orbit.distance = DISTANCE

func turn(by: float) -> void: world.orbit.yaw += by

# Goes to a camp as after the game was closed, with this many others there. `more` is what's different about its Stage.
func arrive(count: int, island := {}, more := {}) -> void:
	var about: Dictionary = Camps.EVERYONES_CAMP.merged(island, true)
	loading = 0.0
	if not session.is_here(about):
		var from := ServerClock.here()
		await world.travel(about.island, int(about.seed))
		session.settle(about)
		loading = ServerClock.here() - from
	stage = Stage.new(count, about, session.look)
	for part: String in more: stage.set(part, more[part])
	session.stand_in = stage
	if session.phase == "playing": session.move_to_camp({})
	else: session.join({})
	session.stand_in = null
	while session.is_moving or session.phase != "playing": await world.get_tree().process_frame

# Whether everyone who is there can be seen, and all plants are up
func is_all_there() -> bool: return world.others.size() >= stage.count and world.scene.nature.is_made
