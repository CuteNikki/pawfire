class_name Trip
extends RefCounted
# Where an animal goes, and then back the same way, over and over (route.ts). All of it is made up beforehand, so where it is only
# depends on the time, and everyone who has the same time sees the same, whenever they start to watch.

# Where it goes at first and then back, how long it stays at each, in seconds, and whether it sits down there
var places := PackedVector3Array()
var stays := PackedFloat64Array()
var rests := PackedByteArray()
# How far into it time began, up to 1
var begins := 0.0

# As of the last call of `follow`: which stop it's at, or on its way to, and which one it comes from
var stop := Vector3.ZERO
var from := Vector3.ZERO
var is_rest := false
# How long ago it left for that, in seconds, how many seconds that takes, and which way that is
var since := 0.0
var way := 0.0
var heading := 0.0
# How many stops there were before this one, which no other time has
var count := 0

# How fast it goes, in metres a second, and how many places there are until it goes back
var _pace := 0.0
var _there := 0
var _starts := PackedFloat64Array()
var _ways := PackedFloat64Array()
var _headings := PackedFloat32Array()
var _long := 0.0
var _index := 0

# Another place to go to
func add(place: Vector3, its_stay: float, is_its_rest := false) -> void:
	places.append(place)
	stays.append(its_stay)
	rests.append(int(is_its_rest))

# Once all of them are there. `pace` is how fast it goes, in metres a second.
func finish(pace: float, it_begins := 0.0) -> Trip:
	begins = it_begins
	_pace = pace
	_there = places.size()
	for i in range(places.size() - 2, 0, -1): add(places[i], stays[i], rests[i] == 1)
	# Whoever stays where they are looks the same way as before, also at the start
	for once in 2:
		var before := places[-1]
		for i in places.size():
			var there := places[i] - before
			if there.x != 0 or there.z != 0: heading = atan2(there.x, there.z)
			before = places[i]
			if not once: continue
			_starts.append(_long)
			_ways.append(there.length() / pace)
			_headings.append(heading)
			_long += there.length() / pace + stays[i]
	return self

# All that's needed to make the same one again
func packed() -> Array: return [places.slice(0, _there), stays.slice(0, _there), rests.slice(0, _there), _pace, begins]

static func unpacked(all: Array) -> Trip:
	var trip := Trip.new()
	# The way back gets added to these
	trip.places = all[0].duplicate()
	trip.stays = all[1].duplicate()
	trip.rests = all[2].duplicate()
	return trip.finish(all[3], all[4])

# Goes on, or back, to a time in seconds
func follow(time: float) -> void:
	var all := time + begins * _long
	var lap := floori(all / _long)
	var passed := all - lap * _long
	while _index > 0 and _starts[_index] > passed: _index -= 1
	while _index + 1 < _starts.size() and _starts[_index + 1] <= passed: _index += 1
	stop = places[_index]
	from = places[_index - 1]
	is_rest = rests[_index] == 1
	since = passed - _starts[_index]
	way = _ways[_index]
	heading = _headings[_index]
	count = lap * places.size() + _index

# How much of the way it went, from 0 to 1
func done() -> float: return since / way if since < way else 1.0

# The stop that comes after so many others
func next(after: int) -> Vector3: return places[(_index + after) % places.size()]
