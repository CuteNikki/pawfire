class_name PatSpots
extends RefCounted
## Finds out where someone can walk to so that they can pat somebody, with room for them there and nothing in between.

## How much higher or lower than somebody it's possible to pat them from, in metres, first for the best places and then for any. Not every
## head is within reach from further down.
const LEVELS: Array[float] = [0.12, 0.45]
## How deep the water can be there, in metres, for those who don't swim.
const DEEPEST := 0.3
## So many more places around them to try, and so many to walk past them from, which are this far away from them, in metres.
const AROUND := 8
const PAST := 1.1
## How much further away than usual a paw still gets there from, in metres.
const FURTHER := 0.2
## And how much closer than that, which it leans back from.
const TOO_CLOSE := 0.1
## How close is close enough, and how close to where somebody else is nobody can stand, in metres.
const ARRIVED := 0.04
const ELBOW_ROOM := 0.6
## From how far away they hop onto a log or a rock for it, and how high up that can be, in metres.
const HOPS_FROM := 0.9
const HOPS := 0.8


## The places to pat `whom` from, the best one first. Each of them is a list of spots to walk to one after the other, seen from where
## `whom` is. `others` is where everyone else is. There's none if that's out in deep water for someone who can't swim.
static func find(land: Land, things: Array[Prop], body: Body, one: Animal, whom: Animal, others: PackedVector2Array) -> Array[PackedVector2Array]:
	var root := _flat(whom.position)
	var from := Vector2(body.x, body.z)
	var comes_from := whom.way_to(one.position)
	var around := Pats.sides(comes_from, one.has_lamp)
	var up := whom.position.y
	# Logs are narrow, and whoever is on one of them mostly looks to one side of it
	if up - land.floor_height(root.x, root.y, up) > Movement.PROP_STEP: around.append_array([PI / 2.0, -PI / 2.0])
	for i in AROUND: around.append(around[i % 2] + ceilf((i + 1) / 4.0) * (1.0 if i % 4 < 2 else -1.0) * TAU / AROUND)
	var spots: Array[PackedVector2Array] = []
	var further: Array[Vector2] = []
	for level in LEVELS: for angle in around:
		var spot := _spot(land, things, one, whom, angle)
		if not _reaches(land, things, one, whom, angle, spot): continue
		if spot in further or not _has_room(land, things, spot + root, whom.position.y, level, others, one.has_floatie): continue
		further.append(spot)
		if _gets_to(land, things, body.y, from, root + spot, up, one.has_floatie): spots.append(PackedVector2Array([spot]))
	# Past something, or past them
	if not spots: for spot in further:
		for i in AROUND:
			var past := Vector2.from_angle(i * TAU / AROUND) * PAST
			if not _gets_to(land, things, body.y, from, root + past, body.y, one.has_floatie) or not _gets_to(land, things, body.y, root + past, root + spot, up, one.has_floatie): continue
			spots.append(PackedVector2Array([past, spot]))
			break
	if spots: return spots
	# As close as it gets, then, but not into deep water
	var closest := _spot(land, things, one, whom, comes_from)
	if _standing_at(land, things, closest + root, up, one.has_floatie).y >= -DEEPEST: spots.append(PackedVector2Array([closest]))
	return spots


## Whether a paw gets to `whom` from right where `body` is, with nothing in the way of the step ahead that takes.
static func is_close_enough(land: Land, things: Array[Prop], body: Body, one: Animal, whom: Animal) -> bool:
	var way := _flat(whom.position) - Vector2(body.x, body.z)
	var higher := whom.position.y - body.y
	if absf(higher) > LEVELS[-1]: return false
	var angle := whom.way_to(one.position)
	var is_sitting := whom.emote == &"sit"
	if not _gets_there(angle, one, whom, higher): return false
	if way.length() > Pats.stands(angle, is_sitting, _hat(whom), _hat(one), higher) + FURTHER: return false
	var steps := way.length() - maxf(Pats.beside_rings(one, whom), Pats.apart(angle, is_sitting, _hat(whom), _hat(one), higher))
	if steps < -TOO_CLOSE: return false
	return steps <= ARRIVED or Movement.free_way(land, body, way.normalized(), steps, things, one.has_floatie) >= steps


static func _flat(at: Vector3) -> Vector2: return Vector2(at.x, at.z)
static func _hat(animal: Animal) -> String: return CharacterShapes.hat_on(animal.look)


## Where to stand around `whom`, seen from them.
static func _spot(land: Land, things: Array[Prop], one: Animal, whom: Animal, angle: float) -> Vector2:
	var at := whom.position
	var way := Vector2(sin(whom.rotation.y + angle), cos(whom.rotation.y + angle))
	var is_sitting := whom.emote == &"sit"
	var far := Pats.stands(angle, is_sitting, _hat(whom), _hat(one), 0.0)
	var higher := at.y - _standing_at(land, things, _flat(at) + way * far, at.y, one.has_floatie).y
	return way * Pats.stands(angle, is_sitting, _hat(whom), _hat(one), higher)


static func _reaches(land: Land, things: Array[Prop], one: Animal, whom: Animal, angle: float, spot: Vector2) -> bool:
	var higher := whom.position.y - _standing_at(land, things, _flat(whom.position) + spot, whom.position.y, one.has_floatie).y
	return _gets_there(angle, one, whom, higher)


## Whether a paw gets there, and no snorkel into the head that belongs to it.
static func _gets_there(angle: float, one: Animal, whom: Animal, higher: float) -> bool:
	var is_sitting := whom.emote == &"sit"
	if Pats.is_in_the_way(whom.look.face, angle, is_sitting, _hat(whom), _hat(one), higher): return false
	return Pats.gets_there(angle, is_sitting, _hat(whom), _hat(one), higher)


static func _has_room(land: Land, things: Array[Prop], spot: Vector2, height: float, level: float, others: PackedVector2Array, floats: bool) -> bool:
	var there := _standing_at(land, things, spot, height, floats)
	if absf(there.y - height) > level or there.y < -DEEPEST: return false
	for other in others: if other.distance_to(spot) < ELBOW_ROOM: return false
	return Movement.has_room(land, there, things)


static func _standing_at(land: Land, things: Array[Prop], spot: Vector2, height: float, floats := false) -> Body:
	var there := Body.new()
	there.x = spot.x
	there.z = spot.y
	there.y = Surfaces.surface_at(land, spot.x, spot.y, height, Movement.PROP_STEP, things).height
	if floats: there.y = maxf(there.y, -Movement.FLOAT_DEPTH)
	there.grounded = true
	return there


## Whether nothing is in the way from one spot to another, or only what they can hop onto.
static func _gets_to(land: Land, things: Array[Prop], height: float, from: Vector2, to: Vector2, up: float, floats: bool) -> bool:
	var far := from.distance_to(to)
	if far < ARRIVED: return true
	var body := _standing_at(land, things, from, height, floats)
	var free := Movement.free_way(land, body, (to - from) / far, far, things, floats)
	return free >= far or (far - free <= HOPS_FROM and _is_up(land, things, body, to, up))


static func _is_up(land: Land, things: Array[Prop], body: Body, to: Vector2, up: float) -> bool:
	var higher := _standing_at(land, things, to, up).y - body.y
	return higher > Movement.PROP_STEP and higher < HOPS


## Whether it's time to hop to get to a spot from where `body` is. `up` is how high up whoever gets the pat is.
static func hops(land: Land, things: Array[Prop], body: Body, to: Vector2, up: float) -> bool:
	return body.grounded and Vector2(body.x, body.z).distance_to(to) <= HOPS_FROM and _is_up(land, things, body, to, up)
