class_name KnownTrips
extends RefCounted
# Where the animals of everyone's camp go, worked out beforehand: planning it anew takes a phone seconds. `tools/bakery/trips.gd` writes
# them, and `tests/creatures.gd` checks that they are still what would come out. They are kept by what they depend on, so if anything
# else stands there, or other flowers grow, they are planned as on any other island.

const FOLDER := "res://made/creatures"
# What's this close to each other counts as the same place, in shares of a metre, as not every device has the same last digits
const PER_METER := 100.0

# The trips of all animals of a kind, by the name of it and what they depend on
var _trips := {}

static func path_of(land: Land) -> String: return "%s/%s-%d.trips.bytes" % [FOLDER, land.size, land.seed]

# Without any if there are none for that island
static func of(land: Land) -> KnownTrips:
	var known := KnownTrips.new()
	if not FileAccess.file_exists(path_of(land)): return known
	var file := FileAccess.open(path_of(land), FileAccess.READ)
	var length := file.get_32()
	known._trips = bytes_to_var(file.get_buffer(file.get_length() - file.get_position()).decompress(length, FileAccess.COMPRESSION_ZSTD))
	return known

func write(land: Land) -> void:
	var bytes := var_to_bytes(_trips)
	var file := FileAccess.open(path_of(land), FileAccess.WRITE)
	file.store_32(bytes.size())
	file.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD))

func has_any() -> bool: return not _trips.is_empty()

func keep(kind: String, depends_on: int, trips: Array[Trip]) -> void: _trips["%s %d" % [kind, depends_on]] = trips.map(func(trip: Trip) -> Array: return trip.packed())

# Null if they aren't known
func find(kind: String, depends_on: int, number: int) -> Trip:
	var trips: Array = _trips.get("%s %d" % [kind, depends_on], [])
	return Trip.unpacked(trips[number]) if number < trips.size() else null

# A number for all that stands around, and one for flowers, too
static func number_of(obstacles: Obstacles) -> int:
	var all := PackedInt32Array()
	for body in obstacles.bodies:
		for value: float in [body.x, body.y, body.z, body.rotation, body.reach, body.low, body.high]: all.append(roundi(value * PER_METER))
	return hash(all)

static func number_with(stands: int, flowers: PackedVector3Array) -> int:
	var all := PackedInt32Array([stands])
	for flower in flowers:
		var spot := Vector3i((flower * PER_METER).round())
		all.append_array([spot.x, spot.y, spot.z])
	return hash(all)
