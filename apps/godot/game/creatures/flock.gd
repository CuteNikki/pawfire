@abstract
class_name Flock
extends MultiMeshInstance3D
# All animals of one kind, drawn at once. Only those around the camera move, the others are looked at now and then: for where they
# should be by now. That is up to their trips and the time, so it's the same on every screen.

# It looks at some of them in each frame: which are close to the camera, and who is close to them. This long until it did for all.
const ROUNDS := 8
# How often those out of the picture do something, and those that are slow, from `smooth_to` metres on, in seconds. Around the camera
# all of them always do, up to so many metres.
const UNSEEN := 1.0 / 12
const SLOWLY := 1.0 / 32
const AROUND_EYE := 2.5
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
# This close to where it's going one is back on its way, in metres
const BACK := 0.4
# How fast one gets out of what it was pushed into, in m/s
const GETS_OUT := 4.0
# From far away enough for the haze to have hidden it already
const EVERYWHERE := 10000.0

var creatures: Creatures
var critters: Array[Critter] = []
var near: Array[Critter] = []
# From how far away they can be seen, and how much room there has to be between their middle and someone, in metres
var seen := EVERYWHERE
var room := 0.0
# From this far away on nobody sees that they don't move in each frame, as slow as they are, in metres
var smooth_to := INF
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
	# Or it's worked out again whenever one of them moves
	multimesh.custom_aabb = custom_aabb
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

# Has one go another way from now on. It may be far from there, so it goes away first and comes up again there.
func send(critter: Critter, trip: Trip) -> void:
	critter.next_trip = trip
	if critter.slot < 0 or critter.awake == 0: _begin(critter)

func _begin(critter: Critter) -> void:
	critter.trip = critter.next_trip
	critter.next_trip = null
	critter.home = critter.trip.places[0]
	critter.strays = false
	critter.climbs_for = -1
	var places := AABB(critter.home, Vector3.ZERO)
	for place in critter.trip.places: places = places.expand(place)
	critter.middle = _on_map(places.get_center())
	critter.reach = _on_map(places.size).length() / 2
	critter.trip.follow(SharedTime.exact)
	put(critter)

static func _on_map(at: Vector3) -> Vector2: return Vector2(at.x, at.z)

# Puts one where it would be by now if nobody was in its way
func put(critter: Critter) -> void:
	var trip := critter.trip
	critter.target = trip.stop
	critter.at = trip.from.lerp(trip.stop, trip.done())
	critter.speed = Vector3.ZERO
	critter.heading = trip.heading
	critter.is_resting = false
	critter.is_put = true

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
		# Fast asleep
		if critter.awake == 0 and tired >= critter.bedtime and not critter.next_trip:
			critter.owed = 0
			continue
		critter.owed += seconds
		if critter.owed < _waits(critter, eye) and not critter.is_put:
			are_out = are_out or critter.awake > 0
			continue
		var passed := critter.owed
		critter.owed = 0
		critter.is_put = false
		critter.trip.follow(SharedTime.exact)
		var awake := move_toward(critter.awake, float(tired < critter.bedtime and not critter.next_trip), passed / LEAVES)
		var changes := awake != critter.awake
		critter.awake = awake
		are_out = are_out or awake > 0
		if awake == 0 and critter.next_trip: _begin(critter)
		if critter.around: critter.strays = true
		elif critter.strays and (critter.is_resting or critter.at.distance_squared_to(critter.trip.stop) < BACK * BACK): critter.strays = false
		if (awake > 0 and move(critter, passed)) or changes: _place(critter)
	multimesh.visible_instance_count = near.size()
	visible = are_out

# How long one can do nothing without anyone seeing it, in seconds
func _waits(critter: Critter, eye: Vector3) -> float:
	var to := critter.at - eye
	var away := to.length_squared()
	var ahead := to.dot(creatures.eye_way)
	if away > AROUND_EYE * AROUND_EYE and (ahead < 0 or ahead * ahead < away * creatures.eye_sees): return UNSEEN
	return SLOWLY if away > smooth_to * smooth_to else 0.0

func _look_around(eye: Vector3, tired: float) -> void:
	var reach := (seen + EARLY) * (seen + EARLY)
	for i in ceili(critters.size() / float(ROUNDS)):
		_next = (_next + 1) % critters.size()
		var critter := critters[_next]
		var is_close := critter.slot >= 0 or _comes_close(critter, eye)
		if is_close and critter.slot < 0: put(critter)
		if not is_close or critter.at.distance_squared_to(eye) > reach:
			if critter.slot >= 0: _leave(critter)
			if critter.next_trip: _begin(critter)
			critter.is_new = false
			continue
		if critter.slot < 0:
			# Nobody saw it fall asleep, or wake up. The first ones come up along with the plants.
			critter.awake = 0.0 if critter.is_new else float(tired < critter.bedtime)
			critter.is_new = false
			_join(critter)
		critter.around.clear()
		for visitor in creatures.people:
			if visitor.at.distance_squared_to(critter.at) < CLOSE * CLOSE: critter.around.append(visitor)

# Whether one that isn't among those that move could be close enough by now. Where it would be then is only worked out if it is.
func _comes_close(critter: Critter, eye: Vector3) -> bool:
	var spot := _on_map(eye)
	if critter.middle.distance_to(spot) > seen + EARLY + critter.reach: return false
	critter.trip.follow(SharedTime.exact)
	critter.at = critter.trip.from.lerp(critter.trip.stop, critter.trip.done())
	return _on_map(critter.at).distance_to(spot) <= seen + EARLY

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

# Keeps one that left its way because of someone out of everything that stands around
func stay_out(critter: Critter, seconds: float, margin: float) -> void:
	if not critter.strays: return
	critter.at.y = maxf(critter.at.y, creatures.land.terrain_height(critter.at.x, critter.at.z) + margin)
	var way := creatures.obstacles.out_of(critter.at, margin)
	if way == Vector3.ZERO: return
	critter.at += way.limit_length(GETS_OUT * seconds)
	way = way.normalized()
	critter.speed += way * maxf(0, -critter.speed.dot(way))
