class_name River
extends RefCounted
## A river, or the brook that comes out of a pond, as the spots its middle goes through.

## How far apart the spots are that its middle goes through, in metres.
const STEP := 2.5
## Half its width, in metres: where it's narrow and where it's wide.
const NARROW := 1.8
const WIDE := 3.9
const MOUTH := 4.8
const AT_BRIDGE := 2.6
## How far its edges, and those of a pond, are from smooth, in metres, and how wide the waves of that are.
const UNEVEN := 1.7
const WAVES := 5.0
const UNEVEN_POND := 5.5
const BAYS := 7.5
const FINE := 0.8
const RIPPLES := 2.2
## Where a pond and its brook meet, their edges run into each other over this many metres.
const MEETS := 4.0
## How far below the sea its bed is. Players can wade through it, and fish can swim in it.
const BED := 0.72
## How far its banks go up beside the water, in metres, and how far next to a bridge.
const STEEP := 2.6
const GENTLE := 8.5
const BANKS_WIDE := 13.0
const BANKS_BRIDGE := 2.5
## This close to the coast, in metres, a river turns to the sea, for as much of that as it can on each metre. It doesn't flow
## `COAST_ALONG` it for longer than that before it's there.
const COAST_NEAR := 17.0
const COAST_THERE := 9.0
const COAST_TURNS := 0.16
const COAST_ALONG := 32.0
## Nobody asks about anything further away from it than this, in metres.
const REACH := 24.0
const SQUARE := 8
## Half of the way across a square, and a little more, as nothing may be left out by rounding.
const SQUARE_REACH := SQUARE * 0.70711 + 1e-6
## Its water is never further from its middle than that, and neither are banks from the water, in metres.
const WIDEST := MOUTH + (UNEVEN + FINE) / 2
## It's as wide as usual this far from a bridge, and calm and narrow up to there, in metres.
const CALM: Array[float] = [6.0, 12.0]
const TRIES := 80
const LONGEST := 150.0
const POND_CHANCE := 0.4

## How many numbers one piece takes: its beginning, how far it goes from there, the square of that, and how far along it is
## and how wide at its beginning, with how much of that is added up to its end.
const PIECE := 9


class Bend:
	extends Point
	## Half its width there.
	var width: float
	## How far it's from its beginning, in metres.
	var along: float
	## Which way it flows.
	var turn: float


class Pond:
	extends Point
	var radius: float


class Near:
	extends RefCounted
	## How far a spot is from the middle of the river, below 0 on its left.
	var distance: float
	## Where along it that is, and how wide it is there.
	var along: float
	var width: float


var bends: Array[Bend] = []
## Where it begins, or null if that's the sea.
var pond: Pond
var length: float:
	get: return bends[-1].along if bends else 0.0

## How far its banks go up at the spot that `away` was asked about last.
var banks: float

var _noise_seed: int
var _ripples: LandNoise
var _waves: LandNoise
var _bays: LandNoise
var _gentle: LandNoise
## The pieces that can be the closest to anywhere in a square of `SQUARE` metres, by where that is.
var _squares := {}


func _init(its_bends: Array[Bend], its_pond: Pond, noise_seed: int) -> void:
	bends = its_bends
	pond = its_pond
	_noise_seed = noise_seed


## Which of its pieces are close enough to matter in a square.
func _close_to(column: int, row: int) -> PackedFloat64Array:
	var x := (column + 0.5) * SQUARE
	var z := (row + 0.5) * SQUARE
	var pieces := PackedFloat64Array()
	var least := INF
	for i in range(1, bends.size()):
		var b := bends[i]
		if Exact.hypot(b.x - x, b.z - z) >= REACH + SQUARE: continue
		var a := bends[i - 1]
		var dx := b.x - a.x
		var dz := b.z - a.z
		var long := dx * dx + dz * dz
		pieces.append_array([a.x, a.z, dx, dz, long, a.along, b.along - a.along, a.width, b.width - a.width])
		var part := clampf(((x - a.x) * dx + (z - a.z) * dz) / long, 0, 1)
		least = minf(least, Exact.hypot(x - a.x - dx * part, z - a.z - dz * part))
	# Without those that another one is always closer than
	var found := PackedFloat64Array()
	for k in range(0, pieces.size(), PIECE):
		var px := x - pieces[k]
		var pz := z - pieces[k + 1]
		var part := clampf((px * pieces[k + 2] + pz * pieces[k + 3]) / pieces[k + 4], 0, 1)
		if Exact.hypot(px - pieces[k + 2] * part, pz - pieces[k + 3] * part) - SQUARE_REACH <= least + SQUARE_REACH:
			found.append_array(pieces.slice(k, k + PIECE))
	_squares[(column + 512) * 1024 + row + 512] = found
	return found


## Whether its water and its banks are too far away from a square to change anything there.
func is_far_from(x: float, z: float) -> bool:
	var most := WIDEST + GENTLE + SQUARE_REACH
	if pond and Exact.hypot(x - pond.x, z - pond.z) < pond.radius + most: return false
	for i in range(1, bends.size()):
		var a := bends[i - 1]
		if absf(a.x - x) > most + STEP * 2 or absf(a.z - z) > most + STEP * 2: continue
		var dx := bends[i].x - a.x
		var dz := bends[i].z - a.z
		var part := clampf(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz), 0, 1)
		if Exact.hypot(x - a.x - dx * part, z - a.z - dz * part) < most: return false
	return true


## How far a spot is from its middle, below 0 on its left, and where along it that is. Null if it's far away.
func near(x: float, z: float) -> Near:
	var column := floori(x / SQUARE)
	var row := floori(z / SQUARE)
	var known: Variant = _squares.get((column + 512) * 1024 + row + 512)
	var pieces: PackedFloat64Array = _close_to(column, row) if known == null else known
	if pieces.is_empty(): return null
	var least := INF
	var piece := 0
	var at := 0.0
	var is_left := false
	for k in range(0, pieces.size(), PIECE):
		var px := x - pieces[k]
		var pz := z - pieces[k + 1]
		var dx := pieces[k + 2]
		var dz := pieces[k + 3]
		var part := clampf((px * dx + pz * dz) / pieces[k + 4], 0, 1)
		px -= dx * part
		pz -= dz * part
		var square := px * px + pz * pz
		if square < least:
			least = square
			piece = k
			at = part
			is_left = dx * pz - dz * px < 0
	var found := Near.new()
	found.distance = -sqrt(least) if is_left else sqrt(least)
	found.along = pieces[piece + 5] + pieces[piece + 6] * at
	found.width = pieces[piece + 7] + pieces[piece + 8] * at
	return found


## How far a spot is from its water, below 0 in it, and how far its banks go up there, which is in `banks` afterwards.
## `bridges` are the middles of those that it's calm below.
func away(x: float, z: float, bridges: Array[Point] = []) -> float:
	if not _gentle: _make_noises()
	var column := floori(x / SQUARE)
	var row := floori(z / SQUARE)
	var known: Variant = _squares.get((column + 512) * 1024 + row + 512)
	var pieces: PackedFloat64Array = _close_to(column, row) if known == null else known
	# Bridges are all equally long, so it's calm and not too wide below them
	var free := 1.0
	if bridges:
		var closest := INF
		for one in bridges: closest = minf(closest, Exact.hypot(one.x - x, one.z - z))
		free = smoothstep(CALM[0], CALM[1], closest)
	var small := (_ripples.at(x / RIPPLES + 100, z / RIPPLES) - 0.5) * FINE
	var far := REACH
	if pieces:
		var least := INF
		var width := 0.0
		for k in range(0, pieces.size(), PIECE):
			var px := x - pieces[k]
			var pz := z - pieces[k + 1]
			var dx := pieces[k + 2]
			var dz := pieces[k + 3]
			var part := clampf((px * dx + pz * dz) / pieces[k + 4], 0, 1)
			px -= dx * part
			pz -= dz * part
			var square := px * px + pz * pz
			if square < least:
				least = square
				width = pieces[k + 7] + pieces[k + 8] * part
		width = minf(width, AT_BRIDGE) * (1 - free) + width * free
		far = sqrt(least) - width + ((_waves.at(x / WAVES + 200, z / WAVES) - 0.5) * UNEVEN + small) * free
	if pond:
		var px := x - pond.x
		var pz := z - pond.z
		var shore := sqrt(px * px + pz * pz) - pond.radius \
			+ (_bays.at(x / BAYS + 300, z / BAYS) - 0.5) * UNEVEN_POND + small
		var apart := maxf(0, 1 - absf(far - shore) / MEETS)
		far = minf(far, shore) - (apart * apart * MEETS) / 4
	# Grass down to the water in some places, and sand in others
	var gentle := STEEP + (GENTLE - STEEP) * _gentle.at(x / BANKS_WIDE, z / BANKS_WIDE + 400)
	banks = BANKS_BRIDGE + (gentle - BANKS_BRIDGE) * free
	return far


func _make_noises() -> void:
	var reach := Land.WIDEST
	_ripples = LandNoise.new(_noise_seed, ceili(reach / RIPPLES) + 1, 100)
	_waves = LandNoise.new(_noise_seed, ceili(reach / WAVES) + 1, 200)
	_bays = LandNoise.new(_noise_seed, ceili(reach / BAYS) + 1, 300)
	_gentle = LandNoise.new(_noise_seed, ceili(reach / BANKS_WIDE) + 1, 0, 400)


## Cuts its way through land of some height.
static func carve(height: float, to_water: float, its_banks: float) -> float:
	var bed := -BED * smoothstep(0, 1.5, -to_water)
	return height if height <= bed else bed + (height - bed) * smoothstep(0, its_banks, to_water)


## Follows the river from a spot, in bends, until it's in the sea or as long as it may be. `spots` gets where it goes, and the
## answer is whether it reaches the sea.
static func _follow(
	spots: Array[Point], coast: LandCoast, noise: LandNoise, way: int, curl: float, start: Point, turn: float,
	least: float, most: float
) -> bool:
	var x := start.x
	var z := start.z
	var close := 0.0
	var along := STEP
	while along < most:
		turn += (noise.at(along / 11, way * 9) - 0.5) * 2 * curl * 1.6 * STEP
		# Around the camp, not through it
		var far := Exact.hypot(x, z)
		if far < least + 5:
			var out := Exact.atan2(x, z)
			var side := -1 if Exact.sin(turn - out) < 0 else 1
			var wanted := out + side * (PI / 2 - 0.35)
			turn += Exact.atan2(Exact.sin(wanted - turn), Exact.cos(wanted - turn)) \
				* smoothstep(least + 5, least, far) * 0.6
		# Straight into the sea once it's close, or it would flow along the beach
		var nearly := smoothstep(-COAST_NEAR, -COAST_THERE, coast.at(x, z))
		if nearly > 0:
			var sea := Exact.atan2(coast.at(x + 3, z) - coast.at(x - 3, z), coast.at(x, z + 3) - coast.at(x, z - 3))
			var off := Exact.atan2(Exact.sin(sea - turn), Exact.cos(sea - turn))
			var turns := COAST_TURNS * STEP * nearly
			turn += minf(turns, maxf(-turns, off))
			close += STEP
			if close > COAST_ALONG: return false
		x += Exact.sin(turn) * STEP
		z += Exact.cos(turn) * STEP
		spots.append(Point.new(x, z))
		if coast.at(x, z) > 5: return true
		along += STEP
	return false


## Whether it goes through the same place twice.
static func _is_tangled(spots: Array[Point]) -> bool:
	var xs := PackedFloat64Array()
	var zs := PackedFloat64Array()
	for spot in spots:
		xs.append(spot.x)
		zs.append(spot.z)
	var count := xs.size()
	for i in count:
		var x := xs[i]
		var z := zs[i]
		for j in range(i + 10, count):
			var dx := x - xs[j]
			if dx >= 15 or dx <= -15: continue
			var dz := z - zs[j]
			if dx * dx + dz * dz < 225: return true
	return false


## Lets a river flow past the camp and into the sea at both of its ends, or out of a pond at one of them. Null if there's no
## way for one.
static func make(random: LandRandom, coast: LandCoast, plan: Dictionary) -> River:
	var least: float = plan.river[0]
	var closest: float = plan.river[1]
	var has_pond := random.next() < POND_CHANCE
	var best: River = null
	var best_score := 0.0
	for attempt in TRIES:
		var out := random.next() * PI * 2
		var reach := random.between(least + 2, closest)
		var start := Point.new(Exact.sin(out) * reach, Exact.cos(out) * reach)
		if coast.at(start.x, start.z) > -13: continue
		var noise := LandNoise.new(floori(random.next() * 2147483648.0))
		var curl := random.between(0.05, 0.085)
		var flows := out + PI / 2 + random.between(-0.45, 0.45)
		var down: Array[Point] = []
		var down_reaches := _follow(down, coast, noise, 1, curl, start, flows, least, LONGEST)
		var up: Array[Point] = []
		var longest := random.between(9, 22) if has_pond else LONGEST
		# Nobody needs the other end of it if this one doesn't get anywhere
		if not down_reaches: continue
		var up_reaches := _follow(up, coast, noise, 2, curl, start, flows + PI, least, longest)
		if not has_pond and not up_reaches: continue
		var source: Point = up[-1] if up else start
		if has_pond and (
			up_reaches or coast.at(source.x, source.z) > -15 or Exact.hypot(source.x, source.z) < least + 8
		): continue
		var spots: Array[Point] = up.duplicate()
		spots.reverse()
		spots.append(start)
		spots.append_array(down)
		if _is_tangled(spots): continue
		var on_land := 0
		for spot in spots: if coast.at(spot.x, spot.z) < -6: on_land += 1
		var score := minf(on_land * STEP, 95) + random.next() * 12
		if best and score < best_score: continue
		var wide := LandNoise.new(floori(random.next() * 2147483648.0))
		var found: Array[Bend] = []
		for i in spots.size():
			var a := spots[maxi(0, i - 1)]
			var b := spots[mini(spots.size() - 1, i + 1)]
			var width := NARROW + (WIDE - NARROW) * wide.at(i / 5.0, 0)
			var bend := Bend.new(spots[i].x, spots[i].z)
			bend.along = i * STEP
			bend.width = width + (MOUTH - width) * smoothstep(-12, 2, coast.at(bend.x, bend.z))
			bend.turn = Exact.atan2(b.x - a.x, b.z - a.z)
			found.append(bend)
		var begins: Pond = null
		if has_pond:
			begins = Pond.new(source.x, source.z)
			begins.radius = random.between(5.5, 8)
		best = River.new(found, begins, floori(random.next() * 2147483648.0))
		best_score = score
	return best
