class_name LandCoast
extends LandField
## The shape of an island: about how many metres a spot is from its coast, below 0 on land. It's made of round pieces of land
## in a few arms that grow into each other, with coves cut out of it, and a coast that wanders. Some have an `isle` beside
## them.

## An island of its own beside the big one: how often there's one, how wide it is, how much water is around it at least, and
## from how far away people swim there at most, in metres.
const ISLE_CHANCE := 0.6
const ISLE_RADIUS: Array[float] = [12.0, 14.5]
const ISLE_WATER := 14.0
const ISLE_REACH := 26.0
const ISLE_TRIES := 500
## Land between two pieces that aren't close enough to touch: how wide it is next to the smaller one, and at least, in metres.
const NECK_SHARE := 0.62
const NECK_LEAST := 9.0
## How softly round pieces of land grow together, in metres.
const SOFT := 9.0
const SOFT_CUT := SOFT * 0.8
## How far the coast wanders in and out, in metres: in long curves and in short ones.
const WANDERS_FAR := 11.0
const WANDERS_LONG := 27.0
const WANDERS_NEAR := 4.5
const WANDERS_SHORT := 9.5
## At the edge of its square it's at least this far to the coast, in metres.
const EDGE := 32.0
## How far apart the spots are where its size is measured, in metres.
const SAMPLE := 4
## How many of those a square has that is looked at as a whole.
const SAMPLES := 4

## How wide the squares are that know which pieces of land matter in them, in metres and in corners of the grid.
const BLOCK := 8
const BLOCK_CELLS := 16
## Half of the way across one, and a little more, as nothing may be left out by rounding.
const BLOCK_REACH := BLOCK * 0.70711 + 1e-6
## What is known about a whole square is right by at least this much, in metres.
const BLOCK_SURE := 1e-4

## How many numbers one piece of land takes: where it begins, how far it goes from there, the square of that, and its width.
const PIECE := 6


## A piece of land, or of water.
class Round:
	extends Point
	var radius: float

	func _init(at_x: float, at_z: float, its_radius: float) -> void:
		super(at_x, at_z)
		radius = its_radius


## A piece of an arm, and the number of the one before it, or -1.
class Piece:
	extends Round
	var after: int


## Null if there's none.
var isle: Round
var _core: float
var _noises: Array[LandNoise] = []
## All pieces of land, and what's between them, `PIECE` numbers each.
var _land := PackedFloat64Array()
var _cuts: Array[Round] = []
var _islets: Array[Round] = []
## How many squares there are in a row, and the pieces that matter in each.
var _blocks: int
var _pieces: Array[PackedFloat64Array] = []
## At least and at most how far the coast is from anywhere in a square. NAN for those that nobody asked for yet.
var _low: PackedFloat64Array
var _high: PackedFloat64Array
## What is cut out of each square, or beside it, once that was measured.
var _cuts_in: Array[Array] = []
var _islets_in: Array[Array] = []


## Without anything random it's only the squares, for an island whose corners are all known.
func _init(random: LandRandom, plan: Dictionary, shape: StringName) -> void:
	super(plan.half)
	_core = plan.core
	_blocks = ceili(half * 2 / BLOCK)
	_forget()
	if random: _make(random, plan, shape)


func _forget() -> void:
	_pieces.clear()
	_pieces.resize(_blocks * _blocks)
	_cuts_in.resize(_blocks * _blocks)
	_islets_in.resize(_blocks * _blocks)
	_low.resize(_blocks * _blocks)
	_low.fill(NAN)
	_high.resize(_blocks * _blocks)
	_high.fill(NAN)


func _make(random: LandRandom, plan: Dictionary, shape: StringName) -> void:
	var far := half - 34
	var arms: Array[Piece] = []
	for arm: Dictionary in _make_arms(random, shape, plan):
		var turn: float = arm.turn
		var x := Exact.sin(turn) * _core * 0.5
		var z := Exact.cos(turn) * _core * 0.5
		var after := -1
		for i: int in arm.pieces:
			var radius := random.between(arm.radius[0], arm.radius[1]) * (1 - i * 0.1)
			var stride := radius * random.between(0.75, 1.25) + 5
			x += Exact.sin(turn) * stride
			z += Exact.cos(turn) * stride
			turn += arm.bend + random.between(-0.3, 0.3)
			var piece := Piece.new(x, z, radius)
			piece.after = after
			after = arms.size()
			arms.append(piece)
	# Stretched until it's as big as it should be, apart from the camp's own piece
	for wide: float in [WANDERS_LONG, WANDERS_SHORT]:
		_noises.append(LandNoise.new(floori(random.next() * 2147483648.0), ceili(half / wide) + 1))
	var scale := 1.0
	var size := AreaCheck.new(self)
	for i in 5:
		var scaled: Array[Round] = []
		for one in arms:
			var reach := Exact.hypot(one.x, one.z) * scale
			var radius := one.radius * scale
			var pull := minf(1, (far - radius) / maxf(1, reach))
			scaled.append(Round.new(one.x * scale * pull, one.z * scale * pull, radius))
		var middle := Round.new(0, 0, _core)
		_land.clear()
		_land.append_array([0, 0, 0, 0, 0, _core])
		for k in arms.size():
			var one := scaled[k]
			var from := scaled[arms[k].after] if arms[k].after >= 0 else middle
			_land.append_array([one.x, one.z, 0, 0, 0, one.radius])
			var dx := one.x - from.x
			var dz := one.z - from.z
			var wide := maxf(NECK_LEAST, minf(one.radius, from.radius) * NECK_SHARE)
			_land.append_array([from.x, from.z, dx, dz, maxf(1, dx * dx + dz * dz), wide])
		# Not all of the way at once, or it goes too far
		if i < 4: scale *= 1 + (minf(1.3, sqrt(plan.area / size.measure(_land))) - 1) * 0.9

	var coves: Array[Round] = []
	for left in floori(random.between(1, 3) + 0.5):
		var turn := random.next() * PI * 2
		var reach := _last_shore(turn)
		var radius := random.between(7, 14)
		if reach - radius < _core + 6: continue
		coves.append(Round.new(Exact.sin(turn) * reach, Exact.cos(turn) * reach, radius))
	_cuts = coves
	var small: Array[Round] = []
	for left in floori(random.between(0, 3) + 0.5):
		var turn := random.next() * PI * 2
		var radius := random.between(6, 9)
		var reach := _last_shore(turn) + radius + random.between(8, 15)
		if reach < half - 32: small.append(Round.new(Exact.sin(turn) * reach, Exact.cos(turn) * reach, radius))
	_islets = small
	isle = _find_isle(random) if random.next() < ISLE_CHANCE else null
	if isle: _islets.append(isle)
	# How far the coast can be changes with what was cut out of it and what is beside it
	_low.fill(NAN)


## Arms of land: which way they go, how they bend, and what they are made of.
func _make_arms(random: LandRandom, shape: StringName, plan: Dictionary) -> Array[Dictionary]:
	var arms: Array[Dictionary] = []
	var start := random.next() * PI * 2
	if shape == &'long':
		for turn: float in [0.0, PI]:
			arms.append({
				turn = start + turn + random.between(-0.4, 0.4),
				bend = random.between(-0.3, 0.3),
				pieces = floori(random.between(3, 6)),
				radius = [9.0, 15.0],
			})
		return arms
	if shape == &'bay':
		# Both of them bend towards each other, with the bay in between
		for side_of: float in [-1.0, 1.0]:
			arms.append({
				turn = start + side_of * random.between(1.2, 1.6),
				bend = -side_of * random.between(0.34, 0.5),
				pieces = floori(random.between(3, 5.4)),
				radius = [10.0, 16.0],
			})
		return arms
	var is_round := shape == &'round'
	var count := 6 if is_round else floori(random.between(plan.arms[0], plan.arms[1]) + 0.5)
	for i in count:
		arms.append({
			turn = start + ((i + random.between(-0.28, 0.28)) / count) * PI * 2,
			bend = random.between(-0.75, 0.75),
			pieces = 1 if is_round else floori(random.between(1, 4.6)),
			radius = [14.0, 22.0] if is_round else [10.0, 21.0],
		})
	return arms


## Where a line from the middle outwards last crosses the coast.
func _last_shore(angle: float) -> float:
	var distance := half
	while distance > 0:
		if shore(Exact.sin(angle) * distance, Exact.cos(angle) * distance) < 0: return distance
		distance -= 1
	return 0.0


## A place in the sea with water all around it, but not too far from the coast.
func _find_isle(random: LandRandom) -> Round:
	for i in ISLE_TRIES:
		var radius := random.between(ISLE_RADIUS[0], ISLE_RADIUS[1])
		var most := half - EDGE - radius - 2
		var x := random.between(-most, most)
		var z := random.between(-most, most)
		if shore(x, z) < radius: continue
		if _is_closer(x, z, radius + ISLE_WATER, 4): continue
		if _is_closer(x, z, radius + ISLE_WATER / 2, 1.5): continue
		if _is_closer(x, z, radius + ISLE_REACH, -2): return Round.new(x, z, radius)
	return null


## Whether the coast is closer than `least` to any spot that is `away` from another one.
func _is_closer(x: float, z: float, away: float, least: float) -> bool:
	for k in 48:
		var angle := (k / 48.0) * PI * 2
		if shore(x + Exact.sin(angle) * away, z + Exact.cos(angle) * away) < least: return true
	return false


func _work_out(column: int, row: int) -> float:
	return shore(column * Land.CELL - half, row * Land.CELL - half)


## The square a spot is in.
func block_at(x: float, z: float) -> int:
	var column := clampi(int((x + half) / BLOCK), 0, _blocks - 1)
	return clampi(int((z + half) / BLOCK), 0, _blocks - 1) * _blocks + column


## At least so far away is the coast from anywhere in a square.
func low(block: int) -> float:
	var known := _low[block]
	if is_nan(known):
		_measure(block)
		return _low[block]
	return known


## And at most.
func high(block: int) -> float:
	if is_nan(_low[block]): _measure(block)
	return _high[block]


## The smaller of two distances, rounded off where they are nearly the same.
static func soft_min(a: float, b: float, soft: float) -> float:
	var h := maxf(0, soft - absf(a - b)) / soft
	return minf(a, b) - (h * h * soft) / 4


## Which pieces of land matter in a square: all others are too far away to change anything there, not even the last digit.
func _pieces_in(block: int) -> PackedFloat64Array:
	var x := (block % _blocks + 0.5) * BLOCK - half
	var z := (block / _blocks + 0.5) * BLOCK - half
	var found := PackedFloat64Array()
	var least := INF
	var most := INF
	for k in range(0, _land.size(), PIECE):
		var px := x - _land[k]
		var pz := z - _land[k + 1]
		var long := _land[k + 4]
		if long > 0:
			var dx := _land[k + 2]
			var dz := _land[k + 3]
			var part := clampf((px * dx + pz * dz) / long, 0, 1)
			px -= dx * part
			pz -= dz * part
		var away := sqrt(px * px + pz * pz) - _land[k + 5]
		var nearest := away - BLOCK_REACH
		var furthest := away + BLOCK_REACH
		if nearest >= most + SOFT: continue
		if furthest <= least - SOFT:
			found.clear()
			least = nearest
			most = furthest
		else:
			least = nearest if is_inf(least) else soft_min(least, nearest, SOFT)
			most = furthest if is_inf(most) else soft_min(most, furthest, SOFT)
		found.append_array(_land.slice(k, k + PIECE))
	_pieces[block] = found
	_low[block] = NAN
	return found


## How close and how far the coast can be in a square.
func _measure(block: int) -> void:
	var pieces := _pieces[block]
	if pieces.is_empty(): pieces = _pieces_in(block)
	var x := (block % _blocks + 0.5) * BLOCK - half
	var z := (block / _blocks + 0.5) * BLOCK - half
	var least := INF
	var most := INF
	for k in range(0, pieces.size(), PIECE):
		var px := x - pieces[k]
		var pz := z - pieces[k + 1]
		var long := pieces[k + 4]
		if long > 0:
			var dx := pieces[k + 2]
			var dz := pieces[k + 3]
			var part := clampf((px * dx + pz * dz) / long, 0, 1)
			px -= dx * part
			pz -= dz * part
		var away := sqrt(px * px + pz * pz) - pieces[k + 5]
		least = away - BLOCK_REACH if is_inf(least) else soft_min(least, away - BLOCK_REACH, SOFT)
		most = away + BLOCK_REACH if is_inf(most) else soft_min(most, away + BLOCK_REACH, SOFT)
	# What the corners around it say about how far it wanders here
	var wander_low := 0.0
	var wander_high := 0.0
	for n in 2:
		var wide := WANDERS_SHORT if n else WANDERS_LONG
		var far := WANDERS_NEAR if n else WANDERS_FAR
		var lowest := 1.0
		var highest := 0.0
		for column in range(floori((x - BLOCK / 2.0) / wide), floori((x + BLOCK / 2.0) / wide) + 2):
			for row in range(floori((z - BLOCK / 2.0) / wide), floori((z + BLOCK / 2.0) / wide) + 2):
				var value := _noises[n].corner(column, row)
				lowest = minf(lowest, value)
				highest = maxf(highest, value)
		wander_low += (lowest - 0.5) * 2 * far
		wander_high += (highest - 0.5) * 2 * far
	var reach := Exact.hypot(x, z)
	# At the camp there's less of that, so anything from nothing to all of it
	if reach - BLOCK_REACH < _core * 1.1:
		wander_low = minf(0, wander_low)
		wander_high = maxf(0, wander_high)
	least += wander_low
	most += wander_high
	# Only what is close enough to change anything counts from now on
	var cuts: Array[Round] = []
	var islets: Array[Round] = []
	for cut in _cuts:
		var away := Exact.hypot(x - cut.x, z - cut.z) - cut.radius
		if away - BLOCK_REACH < SOFT_CUT - least + BLOCK_SURE: cuts.append(cut)
		most = -soft_min(-most, away - BLOCK_REACH, SOFT_CUT)
	for islet in _islets:
		var away := Exact.hypot(x - islet.x, z - islet.z) - islet.radius
		if away - BLOCK_REACH + wander_low * 0.3 < most + BLOCK_SURE: islets.append(islet)
		least = minf(least, away - BLOCK_REACH + wander_low * 0.3)
		most = minf(most, away + BLOCK_REACH + wander_high * 0.3)
	var out := maxf(absf(x), absf(z)) - half + EDGE
	_cuts_in[block] = cuts
	_islets_in[block] = islets
	_low[block] = maxf(least, out - BLOCK / 2.0) - BLOCK_SURE
	_high[block] = maxf(most, out + BLOCK / 2.0) + BLOCK_SURE


func shore(x: float, z: float) -> float:
	var block := block_at(x, z)
	var pieces := _pieces[block]
	if pieces.is_empty(): pieces = _pieces_in(block)
	var distance := INF
	for k in range(0, pieces.size(), PIECE):
		var px := x - pieces[k]
		var pz := z - pieces[k + 1]
		var long := pieces[k + 4]
		if long > 0:
			var dx := pieces[k + 2]
			var dz := pieces[k + 3]
			var part := (px * dx + pz * dz) / long
			if part >= 1:
				px -= dx
				pz -= dz
			elif part > 0:
				px -= dx * part
				pz -= dz * part
		var away := sqrt(px * px + pz * pz) - pieces[k + 5]
		var over := distance - away
		if over >= SOFT: distance = away
		elif over > -SOFT:
			var h := (SOFT - absf(over)) / SOFT
			distance = minf(distance, away) - (h * h * SOFT) / 4
	var wander := (_noises[0].at(x / WANDERS_LONG, z / WANDERS_LONG) - 0.5) * 2 * WANDERS_FAR \
		+ (_noises[1].at(x / WANDERS_SHORT, z / WANDERS_SHORT) - 0.5) * 2 * WANDERS_NEAR
	# Less of it at the camp, which needs its room
	distance += wander * smoothstep(_core * 0.5, _core * 1.1, sqrt(x * x + z * z))
	var is_measured := not is_nan(_low[block])
	var cuts: Array[Round] = _cuts_in[block] if is_measured else _cuts
	var islets: Array[Round] = _islets_in[block] if is_measured else _islets
	for cut in cuts:
		var px := x - cut.x
		var pz := z - cut.z
		distance = -soft_min(-distance, sqrt(px * px + pz * pz) - cut.radius, SOFT_CUT)
	for islet in islets:
		var px := x - islet.x
		var pz := z - islet.z
		distance = minf(distance, sqrt(px * px + pz * pz) - islet.radius + wander * 0.3)
	# Whatever happens, it ends in time
	return maxf(distance, maxf(absf(x), absf(z)) - half + EDGE)


## Works out all corners of a square that nobody asked for yet. It's `shore` for many spots, with what's the same for all of
## them left out of it.
func finish_block(block: int) -> void:
	low(block)
	var pieces := _pieces[block]
	var cuts: Array[Round] = _cuts_in[block]
	var islets: Array[Round] = _islets_in[block]
	var block_row := block / _blocks
	var block_column := block % _blocks
	var last_row := side if block_row == _blocks - 1 else (block_row + 1) * BLOCK_CELLS
	var last_column := side if block_column == _blocks - 1 else (block_column + 1) * BLOCK_CELLS
	var camp_from := _core * 0.5
	var camp_to := _core * 1.1
	var long := _noises[0]
	var short := _noises[1]
	for row in range(block_row * BLOCK_CELLS, last_row):
		var z := row * Land.CELL - half
		for column in range(block_column * BLOCK_CELLS, last_column):
			var i := row * side + column
			if not is_nan(values[i]): continue
			var x := column * Land.CELL - half
			var distance := INF
			for k in range(0, pieces.size(), PIECE):
				var px := x - pieces[k]
				var pz := z - pieces[k + 1]
				var far := pieces[k + 4]
				if far > 0:
					var dx := pieces[k + 2]
					var dz := pieces[k + 3]
					var part := (px * dx + pz * dz) / far
					if part >= 1:
						px -= dx
						pz -= dz
					elif part > 0:
						px -= dx * part
						pz -= dz * part
				var away := sqrt(px * px + pz * pz) - pieces[k + 5]
				var over := distance - away
				if over >= SOFT: distance = away
				elif over > -SOFT:
					var h := (SOFT - absf(over)) / SOFT
					distance = minf(distance, away) - (h * h * SOFT) / 4
			var wander := (long.at(x / WANDERS_LONG, z / WANDERS_LONG) - 0.5) * 2 * WANDERS_FAR \
				+ (short.at(x / WANDERS_SHORT, z / WANDERS_SHORT) - 0.5) * 2 * WANDERS_NEAR
			distance += wander * smoothstep(camp_from, camp_to, sqrt(x * x + z * z))
			for cut in cuts:
				var px := x - cut.x
				var pz := z - cut.z
				distance = -soft_min(-distance, sqrt(px * px + pz * pz) - cut.radius, SOFT_CUT)
			for islet in islets:
				var px := x - islet.x
				var pz := z - islet.z
				distance = minf(distance, sqrt(px * px + pz * pz) - islet.radius + wander * 0.3)
			values[i] = maxf(distance, maxf(absf(x), absf(z)) - half + EDGE)


## Measures how much land there is while the island is stretched, as if there was nothing cut out of it yet. How far the coast
## wanders at each spot stays the same meanwhile.
class AreaCheck:
	extends RefCounted
	const LAND_FROM := -3.0
	## Half of the way across a square, and a little more.
	const REACH := SAMPLE * (SAMPLES - 1) * 0.70711 + 1e-6

	## For each square: where its middle is, the least and the most a spot may be from land, and where its spots begin.
	var _squares := PackedFloat64Array()
	## Up to which distance from the pieces of land a spot is land, and where it is.
	var _limits := PackedFloat64Array()
	var _spots := PackedFloat64Array()

	func _init(coast: LandCoast) -> void:
		var half := coast.half
		var core := coast._core
		var count := int(half * 2 / SAMPLE) + 1
		for first_x in range(0, count, SAMPLES):
			for first_z in range(0, count, SAMPLES):
				var least := INF
				var most := -INF
				var begin := _limits.size()
				for i in range(first_x, mini(count, first_x + SAMPLES)):
					for j in range(first_z, mini(count, first_z + SAMPLES)):
						var x := i * SAMPLE - half
						var z := j * SAMPLE - half
						if maxf(absf(x), absf(z)) - half + EDGE >= LAND_FROM: continue
						var wander := (coast._noises[0].at(x / WANDERS_LONG, z / WANDERS_LONG) - 0.5) * 2 * WANDERS_FAR \
							+ (coast._noises[1].at(x / WANDERS_SHORT, z / WANDERS_SHORT) - 0.5) * 2 * WANDERS_NEAR
						wander *= smoothstep(core * 0.5, core * 1.1, sqrt(x * x + z * z))
						_limits.append(wander)
						_spots.append(x)
						_spots.append(z)
						least = minf(least, LAND_FROM - wander)
						most = maxf(most, LAND_FROM - wander)
				if _limits.size() == begin: continue
				var middle := (SAMPLES - 1) * SAMPLE / 2.0 - half
				_squares.append_array([
					first_x * SAMPLE + middle, first_z * SAMPLE + middle, least - 1e-6, most + 1e-6, begin, _limits.size(),
				])

	## In square metres.
	func measure(land: PackedFloat64Array) -> float:
		var count := 0
		for square in range(0, _squares.size(), 6):
			var x := _squares[square]
			var z := _squares[square + 1]
			var least := INF
			var most := INF
			var pieces := PackedInt32Array()
			for k in range(0, land.size(), PIECE):
				var px := x - land[k]
				var pz := z - land[k + 1]
				var long := land[k + 4]
				if long > 0:
					var dx := land[k + 2]
					var dz := land[k + 3]
					var part := clampf((px * dx + pz * dz) / long, 0, 1)
					px -= dx * part
					pz -= dz * part
				var away := sqrt(px * px + pz * pz) - land[k + 5]
				var nearest := away - REACH
				var furthest := away + REACH
				if nearest >= most + SOFT: continue
				if furthest <= least - SOFT:
					pieces.clear()
					least = nearest
					most = furthest
				else:
					least = nearest if is_inf(least) else LandCoast.soft_min(least, nearest, SOFT)
					most = furthest if is_inf(most) else LandCoast.soft_min(most, furthest, SOFT)
				pieces.append(k)
			var begin := int(_squares[square + 4])
			var end := int(_squares[square + 5])
			if least >= _squares[square + 3]: continue
			if most <= _squares[square + 2]:
				count += end - begin
				continue
			for i in range(begin, end):
				x = _spots[i * 2]
				z = _spots[i * 2 + 1]
				var distance := INF
				for k in pieces:
					var px := x - land[k]
					var pz := z - land[k + 1]
					var long := land[k + 4]
					if long > 0:
						var dx := land[k + 2]
						var dz := land[k + 3]
						var part := clampf((px * dx + pz * dz) / long, 0, 1)
						px -= dx * part
						pz -= dz * part
					var away := sqrt(px * px + pz * pz) - land[k + 5]
					var over := distance - away
					if over >= SOFT: distance = away
					elif over > -SOFT:
						var h := (SOFT - absf(over)) / SOFT
						distance = minf(distance, away) - (h * h * SOFT) / 4
				if distance + _limits[i] < LAND_FROM: count += 1
		return count * SAMPLE * SAMPLE
