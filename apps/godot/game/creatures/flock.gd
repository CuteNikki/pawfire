@abstract
class_name Flock
extends MultiMeshInstance3D
# All animals of one kind, drawn at once. Only those around the camera move, the others are looked at now and then: for where they
# should be by now. That is up to their trips and the time, so it's the same on every screen.

# It looks at some of them in each frame: which are close to the camera, and who is close to them. This long until it did for all.
const ROUNDS := 8
# How much closer than they can be seen they start to move, and up to where someone is close to them, in metres: more than either
# gets in a round
const EARLY := 5.0
const CLOSE := 7.0
# How long one takes to get out of sight when it goes to sleep, in seconds
const LEAVES := 0.8
# Animals go to sleep, and get up, one after the other while it's this dark, from 0 to 1
const BEDTIME := Vector2(0.3, 0.85)
const SIZES := Vector2(0.85, 1.2)
# How they go around someone: from how many times their room on they turn away, how hard, by the second, and how much of that is
# up. Where they sit down or stay for a while they need more room than to get by.
const TURNS_FROM := 3.0
const TURNS := 14.0
const TURNS_UP := 0.6
const STAYS := 1.5
# How far above someone one waits who is in its way, in metres
const ABOVE_THEM := 2.0
# From far away enough for the haze to have hidden it already
const EVERYWHERE := 10000.0

var creatures: Creatures
var critters: Array[Critter] = []
var near: Array[Critter] = []
# From how far away they can be seen, and how much room there has to be between their middle and someone, in metres
var seen := EVERYWHERE
var room := 0.0
var _next := 0

# What one of them does in so many seconds, and whether it moved
@abstract func move(critter: Critter, seconds: float) -> bool

func _init(kind: String, its_creatures: Creatures, its_seen: float, its_room: float, material: ShaderMaterial) -> void:
	name = kind
	creatures = its_creatures
	seen = its_seen
	room = its_room
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# They are wherever the camera is
	custom_aabb = AABB(Vector3.ONE * -EVERYWHERE, Vector3.ONE * EVERYWHERE * 2)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = Creatures.shape(kind)
	visible = false

# Everything about one animal is up to this, so it's the same on every screen, whatever else there is
static func chances_of(about: Array) -> PawRandom: return PawRandom.new(Rounds.seed_of(about))

# One for each of these trips
func settle(trips: Array[Trip], tints: Array[String]) -> void:
	multimesh.instance_count = trips.size()
	multimesh.visible_instance_count = 0
	for i in trips.size():
		var random := chances_of([name, i, "looks"])
		var critter := Critter.new()
		critter.number = i
		critter.size = random.between(SIZES.x, SIZES.y)
		critter.bedtime = random.between(BEDTIME.x, BEDTIME.y)
		critter.heading = random.next() * TAU
		critter.phase = random.next() * TAU
		critter.tint = Color(tints[i % tints.size()]).srgb_to_linear()
		critter.tint.a = seen
		critters.append(critter)
		send(critter, trips[i])

# Has one go another way from now on
func send(critter: Critter, trip: Trip) -> void:
	critter.trip = trip
	critter.home = trip.places[0]
	critter.roofs = creatures.roofs_near(critter.home)

# Puts one where it would be by now if nobody was in its way
func put(critter: Critter) -> void:
	var trip := critter.trip
	critter.target = trip.stop
	critter.at = trip.from.lerp(trip.stop, trip.done())
	critter.speed = Vector3.ZERO
	critter.heading = trip.heading
	critter.is_resting = false

# Has one go where it should be at this time, or wait where it comes from while someone is there. Returns whether it waits.
func head(critter: Critter, is_scared := false) -> bool:
	var trip := critter.trip
	var waits := is_scared or not critter.around.is_empty() and creatures.is_taken(trip.stop, room * STAYS)
	critter.target = trip.from if waits else trip.stop
	# Above them, if they're there as well
	if waits and (trip.from == trip.stop or creatures.is_taken(trip.from, room * STAYS)):
		critter.target.y = maxf(critter.target.y, creatures.land.floor_height(critter.target.x, critter.target.z)) + ABOVE_THEM
	return waits

# `tired` is how dark it is for them, or how bad the weather
func update(seconds: float, eye: Vector3, tired: float) -> void:
	_look_around(eye, tired)
	var are_out := false
	for critter in near:
		critter.trip.follow(SharedTime.exact)
		var awake := move_toward(critter.awake, float(tired < critter.bedtime), seconds / LEAVES)
		var changes := awake != critter.awake
		critter.awake = awake
		are_out = are_out or awake > 0
		if (awake > 0 and move(critter, seconds)) or changes: _place(critter)
	multimesh.visible_instance_count = near.size()
	visible = are_out

func _look_around(eye: Vector3, tired: float) -> void:
	var reach := (seen + EARLY) * (seen + EARLY)
	for i in ceili(critters.size() / float(ROUNDS)):
		_next = (_next + 1) % critters.size()
		var critter := critters[_next]
		if critter.slot < 0:
			critter.trip.follow(SharedTime.exact)
			put(critter)
		if critter.at.distance_squared_to(eye) > reach:
			if critter.slot >= 0: _leave(critter)
			continue
		if critter.slot < 0:
			# Nobody saw it fall asleep, or wake up
			critter.awake = float(tired < critter.bedtime)
			_join(critter)
		critter.around.clear()
		for visitor in creatures.people:
			if visitor.at.distance_squared_to(critter.at) < CLOSE * CLOSE: critter.around.append(visitor)

# Looks at all of them at once, for when the camera is somewhere else all of a sudden. If the time is, too, all of them are put where
# they should be.
func look_again(eye: Vector3, tired: float, is_other_time: bool) -> void:
	if is_other_time:
		for critter in near:
			critter.trip.follow(SharedTime.exact)
			put(critter)
	for i in ROUNDS: _look_around(eye, tired)

func _join(critter: Critter) -> void:
	critter.slot = near.size()
	near.append(critter)
	_show(critter)

func _leave(critter: Critter) -> void:
	var last: Critter = near.pop_back()
	if last != critter:
		last.slot = critter.slot
		near[last.slot] = last
		_show(last)
	critter.slot = -1

func _show(critter: Critter) -> void:
	multimesh.set_instance_color(critter.slot, critter.tint)
	_flap(critter)
	_place(critter)

func _place(critter: Critter) -> void:
	var turned := Basis.from_euler(Vector3(critter.pitch, critter.heading, 0)).scaled(Vector3.ONE * (critter.size * critter.awake))
	multimesh.set_instance_transform(critter.slot, Transform3D(turned, critter.at))

func _flap(critter: Critter) -> void:
	multimesh.set_instance_custom_data(critter.slot, Color(critter.wings.x, critter.wings.y, critter.wings.z, critter.phase))

# Holds or beats its wings another way from now on
func hold(critter: Critter, wings: Vector3) -> void:
	if critter.wings == wings: return
	critter.wings = wings
	critter.phase = fposmod(-creatures.time * wings.z, TAU)
	if critter.slot >= 0: _flap(critter)

# Keeps one that flies out of everyone: it turns away before it gets there. `host` is who it goes to, and needs only so much room.
func go_around(critter: Critter, seconds: float, host: Visitor = null, host_room := 0.0) -> void:
	for visitor in critter.around:
		if not visitor.is_shown: continue
		var wants := maxf(0, host_room) if visitor == host else room
		var begins := wants * TURNS_FROM
		var distance := visitor.away_from(critter.at)
		if distance >= begins: continue
		var way := visitor.way
		# Not into the ground, which they lie on
		if way.y < 0 and critter.at.y - creatures.land.floor_height(critter.at.x, critter.at.z) < room: way.y = 0
		if way.length_squared() < 0.0001: way = Vector3.UP
		way = way.normalized()
		var towards := -critter.speed.dot(way)
		if towards > 0:
			var share := minf(1, (begins - distance) / (begins - wants))
			var turned := towards if distance < wants else towards * (1 - exp(-TURNS * share * seconds))
			critter.speed += way * turned
			critter.speed.y += turned * TURNS_UP
		if distance < wants: critter.at += way * (wants - distance)

# Stops one that came from `before` at the cloth of a tent, and returns whether it had to
func stop_at_roof(critter: Critter, before: Vector3) -> bool:
	for roof in critter.roofs:
		if Roofs.outside(roof, critter.at.x, critter.at.z, Creatures.ROOF_WINGS) > 0: continue
		# One that is in there already gets out
		if Roofs.outside(roof, before.x, before.z, Creatures.ROOF_WINGS) <= 0: continue
		critter.at = Vector3(before.x, critter.at.y, before.z)
		critter.speed = Vector3(0, critter.speed.y, 0)
		return true
	return false
