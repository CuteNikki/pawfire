class_name Trails
extends RefCounted
## The easiest ways from one place to everywhere else, over squares of `Land.STRIDE` metres.

const STRIDE := Land.STRIDE
## How uneven it is to walk, for none of the ways to be straight, and for no two of them to be equally long.
const UNEVEN := 0.12
const FINE := 0.37

var half: float
var side: int
## How long the way to each square is, INF for those there's none to, and the square before it, or -1.
var lengths := PackedFloat64Array()
var from := PackedInt32Array()


## `costs` says how much harder than level ground each square is to walk through, already uneven (see `Rough`), or INF where
## there's no way, which has to be so all around the edge. None may be below `least`. `links` are pairs of squares with a
## bridge between them: from, to and how long it is, both ways. With a `goal`, everything further away than that square may be
## left out.
func _init(
	its_half: float, starts: PackedInt32Array, costs: PackedFloat64Array, links: Array[Link], least: float, goal := -1
) -> void:
	half = its_half
	side = side_of(half)
	lengths.resize(side * side)
	lengths.fill(INF)
	from.resize(side * side)
	from.fill(-1)
	# Squares sorted by how far they are, in steps that are shorter than any way to the next square
	var step := STRIDE * least
	var ahead: Array[PackedInt32Array] = []
	ahead.resize(256)
	var is_done := PackedByteArray()
	is_done.resize(side * side)
	for start in starts:
		if lengths[start] == 0: continue
		lengths[start] = 0
		ahead[0].append(start)
	var linked := {}
	for link in links:
		linked[link.a] = true
		linked[link.b] = true
	var ways := PackedInt32Array([-1 - side, -1, -1 + side, -side, side, 1 - side, 1, 1 + side])
	var diagonal := STRIDE * sqrt(2.0)
	var long := PackedFloat64Array([diagonal, STRIDE, diagonal, STRIDE, STRIDE, diagonal, STRIDE, diagonal])
	var at := 0
	while at < ahead.size():
		var squares := ahead[at]
		at += 1
		for i in squares:
			if is_done[i]: continue
			is_done[i] = 1
			var length := lengths[i]
			for way in 8:
				var to := i + ways[way]
				var there := length + long[way] * costs[to]
				if there < lengths[to]:
					lengths[to] = there
					from[to] = i
					var step_of := int(there / step)
					if step_of >= ahead.size(): ahead.resize(step_of + 128)
					ahead[step_of].append(to)
			if linked.has(i):
				for link in links:
					if link.a != i and link.b != i: continue
					var to := link.b if link.a == i else link.a
					var there := length + link.length
					if there < lengths[to]:
						lengths[to] = there
						from[to] = i
						var step_of := int(there / step)
						if step_of >= ahead.size(): ahead.resize(step_of + 128)
						ahead[step_of].append(to)
		if goal >= 0 and is_done[goal]: return


## Two squares with a bridge between them.
class Link:
	extends RefCounted
	var a: int
	var b: int
	var length: float


static func side_of(its_half: float) -> int:
	return ceili(its_half * 2 / STRIDE) + 1


static func index_in(its_half: float, x: float, z: float) -> int:
	var last := side_of(its_half) - 1
	var column := clampi(floori((x + its_half) / STRIDE + 0.5), 0, last)
	return clampi(floori((z + its_half) / STRIDE + 0.5), 0, last) * (last + 1) + column


func index(spot: Point) -> int:
	return index_in(half, spot.x, spot.z)


func spot_of(i: int) -> Point:
	return Point.new(i % side * STRIDE - half, i / side * STRIDE - half)


## How long the way to a spot is, or INF if there is none.
func length_to(spot: Point) -> float:
	return lengths[index(spot)]


## The way to a spot, from its start.
func way_to(spot: Point) -> Array[Point]:
	var way: Array[Point] = []
	var i := index(spot)
	while i >= 0:
		way.append(spot_of(i))
		i = from[i]
	way.reverse()
	return way


## Cuts the corners off a way, twice, and leaves out what isn't needed.
static func smoothed(way: Array[Point]) -> Array[Point]:
	var spots := way
	for round_of in 2:
		var cut: Array[Point] = []
		if spots: cut.append(spots[0])
		for i in range(1, spots.size()):
			var a := spots[i - 1]
			var b := spots[i]
			cut.append(Point.new(a.x * 0.75 + b.x * 0.25, a.z * 0.75 + b.z * 0.25))
			cut.append(Point.new(a.x * 0.25 + b.x * 0.75, a.z * 0.25 + b.z * 0.75))
		if spots: cut.append(spots[-1])
		spots = cut
	var found: Array[Point] = []
	for i in spots.size():
		var spot := spots[i]
		if i > 0 and i < spots.size() - 1:
			var a := spots[i - 1]
			var b := spots[i + 1]
			# On a straight line between its neighbors
			if absf((b.x - a.x) * (spot.z - a.z) - (b.z - a.z) * (spot.x - a.x)) <= 0.01: continue
		found.append(spot)
	return found
