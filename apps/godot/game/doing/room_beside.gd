class_name RoomBeside
extends RefCounted
# Which of a few ways there are to hold a stick or a rod keeps what's on it out of everyone's face: the first one, as long as that has room.
# It's the same on every screen, as it only goes by where they all are.
#
#   var room := RoomBeside.new()
#   room.look(seconds, animal, people, WAYS.size(), func(way: int) -> PackedVector3Array: ...)     # every frame, with where it would be, in the world
#   hold(WAYS[room.way])

# How close someone has to be for that, and how much higher or lower at most, in metres
const NEAR := 1.7
const LEVEL := 1.0
# How often it's looked at, in seconds
const EVERY := 0.1
# How much air there has to be around the middle of it, also for ears and gills, how much its owner needs, and how much more to go back to a way that's further ahead in the list, or it would
# swing to and fro, in metres
const AIR := 0.13
const OWN_AIR := 0.06
const MORE := 0.08

var way := 0
var _ago := EVERY

func look(seconds: float, own: Animal, people: Array[Animal], ways: int, spots_of: Callable) -> void:
	_ago += seconds
	if _ago < EVERY: return
	_ago = 0.0
	var here := own.position
	var close: Array[Animal] = []
	for one in people:
		var away := one.position - here
		if absf(away.x) < NEAR and absf(away.z) < NEAR and absf(away.y) < LEVEL and one != own: close.append(one)
	if close: way = _pick(own, close, ways, spots_of)
	else: way = 0

func _pick(own: Animal, close: Array[Animal], ways: int, spots_of: Callable) -> int:
	var best := way
	var most := -INF
	for i in ways:
		var room := INF
		for spot: Vector3 in spots_of.call(i):
			room = minf(room, own.distance_to_spot(spot) + AIR - OWN_AIR)
			for one in close: room = minf(room, one.distance_to_spot(spot))
		if room > AIR + (MORE if i < way else 0.0): return i
		if room <= most: continue
		most = room
		best = i
	return best
