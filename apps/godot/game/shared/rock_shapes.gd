class_name RockShapes
extends RefCounted
## The rocks around the island, as bumpy balls. A prop of kind 'rock' has the number of one in `shape`.

## How each kind bulges, how long, high and wide it is, and how far it's out of the ground.
const KINDS: Array[Dictionary] = [
	{ seed = 3, size = [0.95, 0.72, 0.85], up = 0.14 },
	{ seed = 9, size = [1.02, 0.55, 0.78], up = 0.1 },
	{ seed = 16, size = [0.82, 0.84, 0.88], up = 0.16 },
	{ seed = 27, size = [1.0, 0.64, 0.92], up = 0.08 },
	{ seed = 34, size = [0.88, 0.7, 0.7], up = 0.12 },
]
const COUNT := 5
## Edges of a ball with 20 sides are shorter than this.
const EDGE := 1.1
## How many numbers a triangle seen from above takes: a corner, the ways to the two others, and twice its size.
const SLAB := 10

## The corners of the triangles of a ball with 80 sides, as x, y and z.
static var _ball: PackedFloat64Array = _make_ball()
## The triangles of each kind, as the x, y and z of their corners. Their front is as in three.js.
static var triangles: Array[PackedFloat64Array] = _make_all()
static var _slabs: Array[PackedFloat64Array] = _make_slabs()


static func _unit(x: float, y: float, z: float) -> PackedFloat64Array:
	var length := sqrt(x * x + y * y + z * z)
	return [x / length, y / length, z / length]


static func _make_ball() -> PackedFloat64Array:
	var t := (1 + sqrt(5)) / 2
	# An icosahedron: its corners, and every three of them that are next to each other
	var corners: Array[PackedFloat64Array] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-t, t]:
			corners.append(_unit(a, b, 0))
			corners.append(_unit(0, a, b))
			corners.append(_unit(b, 0, a))
	var found := PackedFloat64Array()
	for i in 12:
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				var a := corners[i]
				var b := corners[j]
				var c := corners[k]
				if not _is_edge(a, b) or not _is_edge(b, c) or not _is_edge(a, c): continue
				# Counterclockwise from the outside
				var out := a[0] * (b[1] * c[2] - b[2] * c[1]) + a[1] * (b[2] * c[0] - b[0] * c[2]) \
					+ a[2] * (b[0] * c[1] - b[1] * c[0])
				if out <= 0:
					b = corners[k]
					c = corners[j]
				var ab := _unit(a[0] + b[0], a[1] + b[1], a[2] + b[2])
				var bc := _unit(b[0] + c[0], b[1] + c[1], b[2] + c[2])
				var ca := _unit(c[0] + a[0], c[1] + a[1], c[2] + a[2])
				for corner: PackedFloat64Array in [a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]: found.append_array(corner)
	return found


static func _is_edge(a: PackedFloat64Array, b: PackedFloat64Array) -> bool:
	var x := a[0] - b[0]
	var y := a[1] - b[1]
	var z := a[2] - b[2]
	return sqrt(x * x + y * y + z * z) < EDGE


## A bumpy ball of about 1 around, as the x, y and z of each triangle's corners.
static func rock_triangles(seed: int) -> PackedFloat64Array:
	var random := LandRandom.new(seed)
	# The same corner is pushed as far in all triangles
	var pushes := {}
	var found := PackedFloat64Array()
	for i in range(0, _ball.size(), 3):
		var corner := Vector3i(roundi(_ball[i] * 1000), roundi(_ball[i + 1] * 1000), roundi(_ball[i + 2] * 1000))
		if not pushes.has(corner): pushes[corner] = random.between(0.8, 1.12)
		var push: float = pushes[corner]
		for k in 3: found.append(_ball[i + k] * push)
	return found


static func _make_all() -> Array[PackedFloat64Array]:
	var all: Array[PackedFloat64Array] = []
	for kind in KINDS:
		var found := rock_triangles(kind.seed)
		for i in found.size(): found[i] = found[i] * kind.size[i % 3] + (kind.up if i % 3 == 1 else 0.0)
		all.append(found)
	return all


## Their triangles seen from above, as what it takes to work out a height on them.
static func _make_slabs() -> Array[PackedFloat64Array]:
	var all: Array[PackedFloat64Array] = []
	for rock in triangles:
		var found := PackedFloat64Array()
		for i in range(0, rock.size(), 9):
			var ax := rock[i]
			var ay := rock[i + 1]
			var az := rock[i + 2]
			var bx := rock[i + 3] - ax
			var bz := rock[i + 5] - az
			var cx := rock[i + 6] - ax
			var cz := rock[i + 8] - az
			var area := bx * cz - cx * bz
			if area: found.append_array([ax, ay, az, bx, rock[i + 4] - ay, bz, cx, rock[i + 7] - ay, cz, area])
		all.append(found)
	return all


## How high a rock of some kind is at a spot, or -INF next to it.
static func height_at(kind: int, x: float, z: float) -> float:
	var slabs := _slabs[kind]
	var highest := -INF
	for k in range(0, slabs.size(), SLAB):
		var dx := x - slabs[k]
		var dz := z - slabs[k + 2]
		var area := slabs[k + 9]
		var along_b := (dx * slabs[k + 8] - slabs[k + 6] * dz) / area
		if along_b < 0: continue
		var along_c := (slabs[k + 3] * dz - dx * slabs[k + 5]) / area
		if along_c < 0 or along_b + along_c > 1: continue
		var y := slabs[k + 1] + slabs[k + 4] * along_b + slabs[k + 7] * along_c
		if y > highest: highest = y
	return highest
