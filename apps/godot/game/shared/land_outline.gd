class_name LandOutline
extends RefCounted
## What a rubber band around an island would look like: straight across every bay, so that what goes along it doesn't wind in
## and out with the coast.

## Its sides as five numbers each: where they begin, where they end, and how long they are.
const SIDE := 5

var _sides := PackedFloat64Array()
## So far away from the middle nothing is further out than that, for the many who are on the island.
var _inner := 0.0


## Out of spots that are sorted by x, and by z for those with the same.
func _init(spots: Array[Point]) -> void:
	var corners := _half(spots)
	var back: Array[Point] = spots.duplicate()
	back.reverse()
	corners.append_array(_half(back))
	_inner = INF
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var length := Exact.hypot(b.x - a.x, b.z - a.z)
		_sides.append_array([a.x, a.z, b.x, b.z, length])
		_inner = minf(_inner, (a.x * b.z - a.z * b.x) / length)


## Below 0 if the way from `a` over `b` to `c` turns one way, and above it for the other.
static func _turn_at(ax: float, az: float, bx: float, bz: float, cx: float, cz: float) -> float:
	return (bx - ax) * (cz - az) - (bz - az) * (cx - ax)


## Half of the outline, from one end of the sorted spots to the other.
static func _half(spots: Array[Point]) -> Array[Point]:
	var found: Array[Point] = []
	for spot in spots:
		while found.size() > 1:
			var a := found[-2]
			var b := found[-1]
			if _turn_at(a.x, a.z, b.x, b.z, spot.x, spot.z) > 0: break
			found.pop_back()
		found.append(spot)
	found.pop_back()
	return found


## How many metres a spot is outside of it, or 0 inside.
func distance_to(x: float, z: float) -> float:
	if x * x + z * z < _inner * _inner and _inner > 0: return 0.0
	var least := INF
	var is_inside := true
	for k in range(0, _sides.size(), SIDE):
		var from_x := _sides[k]
		var from_z := _sides[k + 1]
		var dx := _sides[k + 2] - from_x
		var dz := _sides[k + 3] - from_z
		var length := _sides[k + 4]
		var px := x - from_x
		var pz := z - from_z
		if dx * pz - dz * px < 0: is_inside = false
		var part := clampf((px * dx + pz * dz) / (length * length), 0, 1)
		px -= dx * part
		pz -= dz * part
		least = minf(least, px * px + pz * pz)
	return 0.0 if is_inside else sqrt(least)


## Where someone goes on along the edge who would get further out than that: the closest spot that isn't.
func brought_in(x: float, z: float, out: float) -> Point:
	var least := INF
	var near_x := 0.0
	var near_z := 0.0
	for k in range(0, _sides.size(), SIDE):
		var dx := _sides[k + 2] - _sides[k]
		var dz := _sides[k + 3] - _sides[k + 1]
		var length := _sides[k + 4]
		var part := clampf(((x - _sides[k]) * dx + (z - _sides[k + 1]) * dz) / (length * length), 0, 1)
		var on_x := _sides[k] + dx * part
		var on_z := _sides[k + 1] + dz * part
		var far := Exact.hypot(x - on_x, z - on_z)
		if far >= least: continue
		least = far
		near_x = on_x
		near_z = on_z
	return Point.new(near_x + (x - near_x) * out / least, near_z + (z - near_z) * out / least)


## Whether a spot is further out than that.
func is_beyond(x: float, z: float, out: float) -> bool:
	var sure := _inner + out
	if x * x + z * z < sure * sure and _inner > 0: return false
	return distance_to(x, z) > out


## Spots all around it, `out` metres outside of it and about `every` so many metres.
func around(out: float, every: float) -> Array[Point]:
	var total := 2 * PI * out
	for k in range(0, _sides.size(), SIDE): total += _sides[k + 4]
	var count := floori(total / every + 0.5)
	var step := total / count
	var found: Array[Point] = []
	# How far it is to the next one
	var left := 0.0
	for k in range(0, _sides.size(), SIDE):
		var from := Point.new(_sides[k], _sides[k + 1])
		var to := Point.new(_sides[k + 2], _sides[k + 3])
		var length := _sides[k + 4]
		var facing := Exact.atan2(to.z - from.z, -(to.x - from.x))
		while left < length:
			var part := left / length
			var on := Point.new(from.x + (to.x - from.x) * part, from.z + (to.z - from.z) * part)
			found.append(on.beside(facing, out))
			left += step
		left -= length
		# Around the corner
		var next := (k + SIDE) % _sides.size()
		var ahead := Exact.atan2(_sides[next + 3] - _sides[next + 1], -(_sides[next + 2] - _sides[next]))
		var turn := fmod(fmod(facing - ahead, PI * 2) + PI * 2, PI * 2)
		while left < turn * out:
			found.append(to.beside(facing - left / out, out))
			left += step
		left -= turn * out
	# Rounding may lead back to the first one
	return found.slice(0, count)
