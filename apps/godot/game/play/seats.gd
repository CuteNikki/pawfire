class_name Seats
extends RefCounted
## The places made for sitting: logs, the bench around the old tree and those in shelters. Finds the free one closest to someone, facing the
## fire if there's one, with room for all of them (see `RestingSpots`).
##
##   seats.find(land, things, body, animal, others)     # { x, y, z, yaw }, or empty

## What has some of them.
const KINDS: Array[StringName] = [&"log", &"oldTree", &"shelter"]
## How far away from its middle line someone can be for that, in metres.
const REACH := 1.2
## How far apart those who sit next to each other are, how much of it is left at its ends, and how far along it is looked at, in metres.
const APART := 0.62
const ENDS := 0.12
const ALONG: Array[float] = [0.0, 0.2, -0.2, 0.4, -0.4, 0.7, -0.7, 1.0, -1.0, 1.3, -1.3]
## Nobody sits down closer to the middle of one with room for two, or there's none left for a friend, and how far to both sides those go at
## least, in metres.
const ASIDE := 0.45
const FOR_TWO := 0.65
## How far behind the edge they can sit, in metres: logs are round, so all of them may only have room a little further back.
const BEHIND: Array[float] = [Edges.SEAT, 0.065, 0.08]
## A fire this close to a log is what people look at there, in metres: also the outer ring of the largest camp, 6.6 m away. Logs that have
## none are 30 m away from the next one.
const FIRE := 10.0
## A place stays the same until someone is this much further along, in metres. Where there was none it looks again after so long, in ms.
const STAYS := 0.3
const AGAIN := 1000
## How far away from a seat someone stands who had to get off it, in metres.
const DOWN := 0.9
## How closely the way there is looked at, in metres.
const STEP := 0.1
## How wide the way has to be to both sides: they slide past what they only touch.
const WIDE := Movement.PLAYER_RADIUS - Movement.TOUCHING

## A middle line to sit on: its middle, which way it goes, how far to both sides, how high it is, and which ways people can face there, the
## first one first.
class Bench:
	var middle: Vector2
	var way: Vector2
	var half: float
	var height: float
	var faces: Array[Vector2] = []
	## What it goes around, if it isn't straight. Its middle is wherever someone is the closest to it, then.
	var around := Vector2.INF

	func along(at: Vector2) -> float: return clampf((at - middle).dot(way), -half, half)
	func turned(far: float) -> float: return far / around.distance_to(middle) if around.is_finite() else 0.0
	func spot(far: float) -> Vector2: return around + (middle - around).rotated(turned(far)) if around.is_finite() else middle + way * far

var _found := {}
# The last one, which stays the offer while it's looking for the next one
var _before := {}
var _line_now: Bench
# How far along that they were when it began to look, and since when it has been looking, in ms
var _from := 0.0
var _since := 0
# The places left to try: { x, y, z, yaw }, from the best one on, and what tells whether someone has room there
var _left: Array[Dictionary] = []
var _spots: RestingSpots


## Asked every frame, and looks for `micro` microseconds at most, so it can take some frames. `others` is everyone who is there.
func find(land: Land, things: Array[Prop], body: Body, one: Animal, others: Array[Animal], micro := INF) -> Dictionary:
	var began := Time.get_ticks_usec()
	var at := Vector2(body.x, body.z)
	var line := _closest(land, at, body.y)
	if not line:
		_found = {}
		_before = {}
		_line_now = null
		return {}
	var is_same := _line_now and line.middle.distance_to(_line_now.middle) < STAYS and absf(line.along(at) - _from) < STAYS
	var is_late := not _found and not _left and began / 1000 - _since > AGAIN
	if not is_same or is_late or (_found and _is_taken(_found, others)):
		_before = _found
		_found = {}
		_line_now = line
		_from = line.along(at)
		_since = began / 1000
		_left = _places(at, line)
		var middle := line.spot(_from)
		_spots = RestingSpots.new(land, things, Body.new(middle.x, line.height, middle.y), 0.0, one, others)
	while not _found and _left:
		var seat := _left.pop_front() as Dictionary
		if _is_good(land, things, at, seat, others): _found = seat
		if Time.get_ticks_usec() - began > micro: break
	if _found or not _left or not _before or _is_taken(_before, others) or at.distance_to(Vector2(_before.x, _before.z)) > REACH: return _found
	return _before


static func _is_taken(seat: Dictionary, others: Array[Animal]) -> bool:
	return others.any(func(other: Animal) -> bool: return is_at(other, seat))


## Whether someone is where only one of them has room.
static func is_at(other: Animal, seat: Dictionary) -> bool:
	return absf(other.position.y - seat.y) < APART and Vector2(other.position.x - seat.x, other.position.z - seat.z).length() < APART


## Where whoever is on one gets down from it, in front of it or behind it, or empty.
static func way_down(land: Land, things: Array[Prop], body: Body, others: Array[Animal]) -> Dictionary:
	var at := Vector2(body.x, body.z)
	var line := _closest(land, at, body.y)
	if not line: return {}
	for face in line.faces:
		var ahead := face.rotated(line.turned(line.along(at)))
		var down := at + ahead * DOWN
		if Movement.free_way(land, body, ahead, DOWN, things) < DOWN: continue
		var place := { x = down.x, y = land.floor_height(down.x, down.y, body.y), z = down.y, yaw = atan2(ahead.x, ahead.y) }
		if not _is_taken(place, others): return place
	return {}


## All places on a line, the closest to whoever is at `at` first, and those with their back to what there is to see last.
static func _places(at: Vector2, line: Bench) -> Array[Dictionary]:
	var places: Array[Dictionary] = []
	var from := line.along(at)
	if line.half > FOR_TWO and not line.around.is_finite() and absf(from) < ASIDE: from = ASIDE if from > 0.0 else -ASIDE
	# Between two posts there's often only room in the middle, and beside someone else at an end
	var fars := ALONG.map(func(aside: float) -> float: return from + aside) + [0.0, -signf(from) * line.half, signf(from) * line.half]
	for face in line.faces: for far: float in fars:
		if absf(far) > line.half: continue
		var spot := line.spot(far)
		var ahead := face.rotated(line.turned(far))
		var way := atan2(ahead.x, ahead.y)
		for behind in BEHIND: places.append({ x = spot.x, y = line.height, z = spot.y, yaw = way, behind = behind })
	return places


## Whether someone gets to a place and has room there, which moves it to where that is: with their legs over the edge.
func _is_good(land: Land, things: Array[Prop], from: Vector2, seat: Dictionary, others: Array[Animal]) -> bool:
	var edge := Edges.ahead(Vector3(seat.x, seat.y, seat.z), seat.yaw, Edges.REACH)
	if edge == INF: return false
	var ahead := Vector2(sin(seat.yaw), cos(seat.yaw))
	var on: Vector2 = Vector2(seat.x, seat.z) + ahead * (edge - seat.behind)
	seat.x = on.x
	seat.z = on.y
	if _is_taken(seat, others) or not _is_clear(land, from, on, seat.y) or not _spots.fits(&"sit", seat): return false
	seat.y = Surfaces.surface_at(land, on.x, on.y, seat.y, 0.0, things).height
	# Also where they stop just short of it
	var short: Vector2 = on - ahead * Resting.ARRIVED_UP
	return Edges.dangles(Vector3(on.x, seat.y, on.y), seat.yaw) and Edges.dangles(Vector3(short.x, seat.y, short.y), seat.yaw)


## Whether there's no wall, post or trunk on the way, for someone who hops up to that height.
static func _is_clear(land: Land, from: Vector2, to: Vector2, height: float) -> bool:
	var steps := ceili(from.distance_to(to) / STEP)
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps)
		for prop in land.near(at.x, at.y): if Surfaces.push_out(prop, at.x, at.y, height, WIDE, Movement.PROP_STEP): return false
	return true


## The closest one within reach, or null.
static func _closest(land: Land, at: Vector2, height: float) -> Bench:
	var best: Bench = null
	var least := REACH
	for prop in land.near(at.x, at.y):
		if prop.kind not in KINDS: continue
		if Vector2(prop.x, prop.z).distance_to(at) > Surfaces.reach_of(prop) + REACH: continue
		for line in _lines(land, prop, at):
			var far := line.spot(line.along(at)).distance_to(at)
			if far >= least or line.height - height >= PatSpots.HOPS or height - line.height >= Movement.STEP_HEIGHT: continue
			least = far
			best = line
	return best


static func _lines(land: Land, prop: Prop, at: Vector2) -> Array[Bench]:
	var lines: Array[Bench] = []
	# How it's turned is only known once someone was close to it
	Surfaces.reach_of(prop)
	match prop.kind:
		&"log":
			var line := _line(prop, Vector2.ZERO, Vector2(1, 0), Surfaces.LOG_HALF, Surfaces.LOG_MIDDLE + Surfaces.LOG_RADIUS)
			var fire := land.fire_near(prop.x, prop.z)
			var looks_at := Vector2(fire.x, fire.z)
			# Without a fire they turn around to where they came from
			if looks_at.distance_to(line.middle) > FIRE: looks_at = at
			var face := line.way.orthogonal()
			if face.dot(looks_at - line.middle) < 0: face = -face
			line.faces = [face, -face]
			lines.append(line)
		&"oldTree":
			var out := (at - Vector2(prop.x, prop.z)).normalized()
			var line := Bench.new()
			line.middle = Vector2(prop.x, prop.z) + out * Surfaces.TREE_BENCH * prop.scale
			line.way = out.orthogonal()
			line.half = ALONG[-2]
			line.around = Vector2(prop.x, prop.z)
			line.height = prop.y + Spot.OLD_TREE.bench.height * prop.scale
			line.faces = [out]
			lines.append(line)
		&"shelter":
			for bench in Shelters.benches(prop.shape):
				var line := _line(prop, bench.middle, bench.way, bench.half, bench.height)
				# Towards the middle, where the others are, or a table
				var face := line.way.orthogonal()
				if face.dot(Vector2(prop.x, prop.z) - line.middle) < 0: face = -face
				line.faces = [face, -face]
				lines.append(line)
	return lines


## One as the prop sees it, before it was turned and scaled.
static func _line(prop: Prop, middle: Vector2, way: Vector2, half: float, height: float) -> Bench:
	var line := Bench.new()
	var turned := func(one: Vector2) -> Vector2: return Vector2(one.x * prop.aside + one.y * prop.ahead, one.y * prop.aside - one.x * prop.ahead)
	line.middle = Vector2(prop.x, prop.z) + turned.call(middle) * prop.scale
	line.way = turned.call(way)
	line.half = half * prop.scale - ENDS
	line.height = prop.y + height * prop.scale
	return line
