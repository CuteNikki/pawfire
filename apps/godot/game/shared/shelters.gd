class_name Shelters
extends RefCounted
## Everything there is to wait under until the rain is over. A prop of kind 'shelter' has the number of one in `shape`.

const NAMES: Array[StringName] = [&'hut', &'long', &'round', &'mushroom', &'boat']

## What's underfoot on top of those with a roof that isn't made of planks.
const ROOF_FLOORS: Dictionary[StringName, StringName] = { &'mushroom': &'mushroom', &'boat': &'hull' }

## How high the planks are, and the step before them. Heights are counted from the highest ground below.
const PLANKS_FLOOR := 0.13
const PLANKS_STEP := -0.02
## As high as anything that nobody gets over.
const WALL := 9.0
const THIRD := PI / 3

## Four posts with a bench at the back. Roofs have half their width and depth, how high the middle is, and how high the edge,
## and whether they go down to the left and the right (sides), to the front and the back, or to all sides (around).
const HUT := {
	roof = { half = 2.15, depth = 1.8, ridge = 3.1, eaves = 2.25, falls = &'sides' },
	floor = { half = 1.8, depth = 1.5 },
	step = { half = 1.5, depth = 1.8 },
	posts = { x = 1.6, z = 1.3, radius = 0.1 },
	bench = { half = 1.35, back = -1.22, front = -0.74, height = 0.48 },
	rest = { back = -1.32, front = -1.24 },
}
## A wide one, with a table and a bench on each side of it.
const LONG := {
	roof = { half = 3.3, depth = 2.15, ridge = 3.25, eaves = 2.25, falls = &'front' },
	floor = { half = 2.9, depth = 1.75 },
	step = { half = 2.6, depth = 2.05 },
	posts = { x = 2.65, z = 1.5, radius = 0.1 },
	table = { half = 1.4, depth = 0.38, height = 0.76 },
	bench = { half = 1.35, depth = 0.17, away = 0.92, height = 0.46 },
}
## Six posts under a pointed roof of straw, with benches between them everywhere but in front, around a stump.
const ROUND := {
	roof = { half = 2.55, depth = 2.55, ridge = 3.5, eaves = 2.15, falls = &'around' },
	floor = 2.1,
	step = 2.42,
	posts = { away = 1.86, radius = 0.09 },
	bench = { away = 1.38, half = 0.72, depth = 0.2, height = 0.46 },
	rest = { away = 1.63, half = 0.82, depth = 0.04 },
	stump = { radius = 0.32, height = 0.5 },
}
## A huge mushroom. `top` is how high its cap is on top.
const MUSHROOM := {
	roof = { half = 2.35, depth = 2.35, ridge = 2.25, eaves = 1.95, falls = &'around' },
	top = 3.25,
	stem = 0.4,
}
## An old rowing boat, upside down on four posts, with a log below it.
const BOAT := {
	roof = { half = 2.75, depth = 1.6, ridge = 2.75, eaves = 2.0, falls = &'around' },
	posts = { x = 1.45, z = 0.98, radius = 0.085 },
	bench = { half = 1.1, z = -0.5, depth = 0.2, height = 0.42 },
}
## How round the hull of the boat is: the power of how much of the way up to the keel is left.
const HULL_ROUND := 0.75
## How much higher than what it lies on the top of boards and of straw is, and the bundle at the top of the straw.
const BOARDS := 0.085
const STRAW := 0.15
const TIP := { radius = 0.34, high = 0.43 }

## Between which posts there are benches.
const ROUND_SIDES: Array[float] = [1 * PI / 3, 2 * PI / 3, 3 * PI / 3, 4 * PI / 3, 5 * PI / 3]
const ROUND_POSTS: Array[float] = [0.5 * PI / 3, 1.5 * PI / 3, 2.5 * PI / 3, 3.5 * PI / 3, 4.5 * PI / 3, 5.5 * PI / 3]

## By `shape`: `roof`, half the width and depth of the `ground` it needs, its planks as `floor`, which reach as far as `half`
## for a `round` one, and `step`, what is a little lower than those, in front or all `around`. Both can be empty.
const KINDS: Array[Dictionary] = [
	{ roof = HUT.roof, ground = { x = 1.8, z = 1.5 }, floor = HUT.floor, step = HUT.step },
	{
		roof = LONG.roof,
		ground = { x = 2.9, z = 1.75 },
		floor = LONG.floor,
		step = { half = 2.6, depth = 2.05, around = true },
	},
	{
		roof = ROUND.roof,
		ground = { x = 1.9, z = 1.9 },
		floor = { half = 2.1, depth = 2.1, round = true },
		step = { half = 2.42, depth = 2.42, around = true },
	},
	{ roof = MUSHROOM.roof, ground = { x = 1.6, z = 1.6 }, floor = {}, step = {} },
	{ roof = BOAT.roof, ground = { x = 1.6, z = 1.1 }, floor = {}, step = {} },
]

## Getting out of one thing can end in another one, so the way out of a corner takes a few tries.
const TRIES := 8

## The same for each kind, for players to walk around, or hop onto: what is round, with x, z, its radius and how high it is, or
## INF for a post without that, and what has corners, with x, z, half its width and depth, its height, and the sine and cosine
## of how far it's turned.
static var _rounds: Array[PackedFloat64Array] = _make_rounds()
static var _blocks: Array[PackedFloat64Array] = _make_blocks()


static func _make_rounds() -> Array[PackedFloat64Array]:
	var found: Array[PackedFloat64Array] = [
		_four(HUT.posts), _four(LONG.posts), PackedFloat64Array(), PackedFloat64Array([0, 0, MUSHROOM.stem, INF]),
		_four(BOAT.posts),
	]
	for side: float in [-1.0, 1.0]: found[1].append_array([0, side * LONG.posts.z, LONG.posts.radius, INF])
	for angle in ROUND_POSTS:
		found[2].append_array([
			Exact.sin(angle) * ROUND.posts.away, Exact.cos(angle) * ROUND.posts.away, ROUND.posts.radius, INF,
		])
	found[2].append_array([0, 0, ROUND.stump.radius, ROUND.stump.height])
	return found


static func _four(posts: Dictionary) -> PackedFloat64Array:
	var found := PackedFloat64Array()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: found.append_array([posts.x * x, posts.z * z, posts.radius, INF])
	return found


static func _make_blocks() -> Array[PackedFloat64Array]:
	var bench: Dictionary = HUT.bench
	var rest: Dictionary = HUT.rest
	var found: Array[PackedFloat64Array] = [
		PackedFloat64Array([
			0, (bench.back + bench.front) / 2, bench.half, (bench.front - bench.back) / 2, bench.height, 0, 1,
			# There's no way over it, for those who hop onto the bench
			0, (rest.back + rest.front) / 2, HUT.posts.x, (rest.front - rest.back) / 2, WALL, 0, 1,
		]),
		PackedFloat64Array([0, 0, LONG.table.half, LONG.table.depth, LONG.table.height, 0, 1]),
		PackedFloat64Array(),
		PackedFloat64Array(),
		PackedFloat64Array([0, BOAT.bench.z, BOAT.bench.half, BOAT.bench.depth, BOAT.bench.height, 0, 1]),
	]
	for side: float in [-1.0, 1.0]:
		found[1].append_array([
			0, side * LONG.bench.away, LONG.bench.half, LONG.bench.depth, LONG.bench.height, 0, 1,
		])
	for turn in ROUND_SIDES:
		var ahead := Exact.sin(turn)
		var aside := Exact.cos(turn)
		for part: Dictionary in [ROUND.bench, ROUND.rest]:
			found[2].append_array([
				ahead * part.away, aside * part.away, part.half, part.depth, part.get('height', WALL), ahead, aside,
			])
	return found


## How far a spot is from the middle of a roof to its edge, where 1 is right below that.
static func _outward(falls: StringName, half: float, depth: float, x: float, z: float) -> float:
	if falls == &'around': return Exact.hypot(x / half, z / depth)
	if falls == &'sides': return maxf(absf(x) / half, 2.0 if absf(z) > depth else 0.0)
	return maxf(absf(z) / depth, 2.0 if absf(x) > half else 0.0)


## How high the bottom of a roof is above a spot, as seen from its middle, or INF for one that isn't below it or within `margin`
## of that.
static func roof_over(shape: int, x: float, z: float, margin := 0.0) -> float:
	var roof: Dictionary = KINDS[shape].roof
	var half: float = roof.half
	var depth: float = roof.depth
	var falls: StringName = roof.falls
	if _outward(falls, half + margin, depth + margin, x, z) > 1: return INF
	return roof.ridge - (roof.ridge - roof.eaves) * minf(1, _outward(falls, half, depth, x, z))


## How high the top of a roof is at a spot, as seen from its middle, which is where people stand on it.
static func top_at(shape: int, x: float, z: float) -> float:
	var roof: Dictionary = KINDS[shape].roof
	match NAMES[shape]:
		&'mushroom':
			# Half of a ball, pressed flat
			var from: float = roof.eaves + 0.12
			return from + (MUSHROOM.top - from) * sqrt(maxf(0, 1 - (x * x + z * z) / (roof.half * roof.half)))
		&'boat': return _hull_top(x, z)
	var bottom: float = roof.ridge - (roof.ridge - roof.eaves) * minf(1, _outward(roof.falls, roof.half, roof.depth, x, z))
	if shape != NAMES.find(&'round'): return bottom + BOARDS
	return maxf(bottom + STRAW, roof.ridge + TIP.high * (1 - Exact.hypot(x, z) / TIP.radius))


static func _hull_top(x: float, z: float) -> float:
	var roof: Dictionary = BOAT.roof
	var along := absf(clampf(x / roof.half, -1, 1))
	var wide: float = roof.depth * pow(maxf(0, 1 - pow(along, 2.6)), 0.6)
	var side: float = roof.eaves - along * along * 0.1
	var keel: float = roof.ridge - along * along * along * 0.42
	var across := minf(1, absf(z) / wide) if wide else 1.0
	return side + (keel - side) * pow(1 - across * across, HULL_ROUND / 2)


static func _reaches(area: Dictionary, is_round: bool, x: float, z: float) -> bool:
	return Exact.hypot(x, z) < area.half if is_round else absf(x) < area.half and absf(z) < area.depth


## How high the highest there is to stand on below a roof is at a spot, or -INF for the ground.
static func floor_below(shape: int, x: float, z: float) -> float:
	var highest := -INF
	var blocks := _blocks[shape]
	for k in range(0, blocks.size(), 7):
		var dx := x - blocks[k]
		var dz := z - blocks[k + 1]
		var ahead := blocks[k + 5]
		var aside := blocks[k + 6]
		if absf(dx * aside - dz * ahead) < blocks[k + 2] and absf(dx * ahead + dz * aside) < blocks[k + 3]:
			highest = maxf(highest, blocks[k + 4])
	var rounds := _rounds[shape]
	for k in range(0, rounds.size(), 4):
		var high := rounds[k + 3]
		if not is_inf(high) and Exact.hypot(x - rounds[k], z - rounds[k + 1]) < rounds[k + 2]: highest = maxf(highest, high)
	if not is_inf(highest): return highest
	var planks: Dictionary = KINDS[shape].floor
	if planks.is_empty(): return -INF
	var is_round: bool = planks.get('round', false)
	if _reaches(planks, is_round, x, z): return PLANKS_FLOOR
	var step: Dictionary = KINDS[shape].step
	if (z > 0 or step.get('around', false)) and _reaches(step, is_round, x, z): return PLANKS_STEP
	return -INF


## The way out for someone whose feet are at `y`, `feet` wide down there and `radius` further up, or null if none is needed.
static func push_out_of(shape: int, x: float, z: float, y: float, feet: float, radius: float) -> Point:
	var way: Point = null
	for i in TRIES:
		var push := _push_once(shape, x + way.x, z + way.z, y, feet, radius) if way \
			else _push_once(shape, x, z, y, feet, radius)
		if not push: break
		if way:
			way.x += push.x
			way.z += push.z
		else: way = push
	return way if way and (way.x or way.z) else null


static func _push_once(shape: int, x: float, z: float, y: float, feet: float, radius: float) -> Point:
	# The furthest of all ways out in each direction. Whoever is between two things ends up in the middle, and stays there.
	var left := 0.0
	var right := 0.0
	var back := 0.0
	var ahead := 0.0
	var is_pushed := false
	var rounds := _rounds[shape]
	var blocks := _blocks[shape]
	# Planks that are too high to step on count as well, and come last
	var planks: Dictionary = KINDS[shape].floor
	var is_round: bool = planks.get('round', false)
	var is_block := not planks.is_empty() and not is_round
	for k in range(0, rounds.size() + (4 if is_round else 0), 4):
		var is_planks := k == rounds.size()
		var high := PLANKS_FLOOR if is_planks else rounds[k + 3]
		if y >= (WALL if is_inf(high) else high): continue
		var dx := x if is_planks else x - rounds[k]
		var dz := z if is_planks else z - rounds[k + 1]
		var far := sqrt(dx * dx + dz * dz)
		# Those with a height are only as high as feet are
		var depth: float = (planks.half if is_planks else rounds[k + 2]) + (radius if is_inf(high) else feet) - far
		if depth <= 0: continue
		is_pushed = true
		var out_x := dx / far * depth if far else depth
		var out_z := dz / far * depth if far else 0.0
		left = minf(left, out_x)
		right = maxf(right, out_x)
		back = minf(back, out_z)
		ahead = maxf(ahead, out_z)
	for k in range(0, blocks.size() + (7 if is_block else 0), 7):
		var is_planks := k == blocks.size()
		if y >= (PLANKS_FLOOR if is_planks else blocks[k + 4]): continue
		var dx := x if is_planks else x - blocks[k]
		var dz := z if is_planks else z - blocks[k + 1]
		var sine := 0.0 if is_planks else blocks[k + 5]
		var cosine := 1.0 if is_planks else blocks[k + 6]
		var across := dx * cosine - dz * sine
		var along := dx * sine + dz * cosine
		var over_x: float = (planks.half if is_planks else blocks[k + 2]) + feet - absf(across)
		var over_z: float = (planks.depth if is_planks else blocks[k + 3]) + feet - absf(along)
		if over_x <= 0 or over_z <= 0: continue
		is_pushed = true
		var side := (-over_x if across < 0 else over_x) if over_x < over_z else 0.0
		var front := 0.0 if over_x < over_z else (-over_z if along < 0 else over_z)
		var out_x := side * cosine + front * sine
		var out_z := front * cosine - side * sine
		left = minf(left, out_x)
		right = maxf(right, out_x)
		back = minf(back, out_z)
		ahead = maxf(ahead, out_z)
	if not is_pushed: return null
	return Point.new(
		(left + right) / 2 if left and right else left + right, (back + ahead) / 2 if back and ahead else back + ahead
	)


# --- For those who lie down or sit

## The same as `floor_below` with what nobody gets on top of as well, which is INF there and taken for so much `wider`.
static func solid_at(shape: int, x: float, z: float, wider: float) -> float:
	var top := -INF
	var rounds := _rounds[shape]
	for k in range(0, rounds.size(), 4):
		var from_x := x - rounds[k]
		var from_z := z - rounds[k + 1]
		var far := rounds[k + 2] + wider
		if from_x * from_x + from_z * from_z < far * far: top = maxf(top, rounds[k + 3])
	if top == INF: return INF
	var blocks := _blocks[shape]
	for k in range(0, blocks.size(), 7):
		var dx := x - blocks[k]
		var dz := z - blocks[k + 1]
		var is_wall := blocks[k + 4] >= WALL
		var more := wider if is_wall else 0.0
		if absf(dx * blocks[k + 6] - dz * blocks[k + 5]) >= blocks[k + 2] + more: continue
		if absf(dx * blocks[k + 5] + dz * blocks[k + 6]) >= blocks[k + 3] + more: continue
		if is_wall: return INF
		top = maxf(top, blocks[k + 4])
	if top > -INF: return top
	# Planks stick out a bit as well, all around the middle
	var planks: Dictionary = KINDS[shape].floor
	if planks.is_empty(): return -INF
	x = maxf(0.0, absf(x) - wider)
	var is_round: bool = planks.get('round', false)
	if _reaches(planks, is_round, x, maxf(0.0, absf(z) - wider)): return PLANKS_FLOOR
	var step: Dictionary = KINDS[shape].step
	return PLANKS_STEP if (z > 0 or step.get('around', false)) and _reaches(step, is_round, x, maxf(0.0, absf(z) - wider)) else -INF


## All of its benches: the `middle` of each, which `way` its line goes and how far to both sides, and how high it is.
static func benches(shape: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var blocks := _blocks[shape]
	for k in range(0, blocks.size(), 7):
		if blocks[k + 4] > HUT.bench.height: continue
		found.append({ middle = Vector2(blocks[k], blocks[k + 1]), way = Vector2(blocks[k + 6], -blocks[k + 5]), half = blocks[k + 2], height = blocks[k + 4] })
	return found


## The bench at a spot: the closest `spot` on its middle line, and which `way` that goes. Tables are no benches.
static func bench_at(shape: int, x: float, z: float) -> Dictionary:
	var blocks := _blocks[shape]
	for k in range(0, blocks.size(), 7):
		if blocks[k + 4] > HUT.bench.height: continue
		var dx := x - blocks[k]
		var dz := z - blocks[k + 1]
		var across := dx * blocks[k + 6] - dz * blocks[k + 5]
		if absf(across) >= blocks[k + 2] or absf(dx * blocks[k + 5] + dz * blocks[k + 6]) >= blocks[k + 3]: continue
		var way := Vector2(blocks[k + 6], -blocks[k + 5])
		return { spot = Vector2(blocks[k], blocks[k + 1]) + way * across, way = way }
	return {}
