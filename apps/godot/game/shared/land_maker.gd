class_name LandMaker
extends RefCounted
## Grows a `Land` out of its seed: in the same order and with the same random numbers as Pawfire, down to the last tree.

const LEVEL := LandBeach.LEVEL
const STRIDE := Land.STRIDE
## What the uneven edges of bare ground come from, next to the seed of the island.
const BARE_SEED := 2
const TURN := PI * 2

## Where the ground below a log counts, along it and beside it, and how far it lies in there, in metres. It's at `MOST` this
## much on slopes, and only so `LOW` for those who come from further up, or they'd just walk over it.
const BEDDED_HALF := 0.85
const BEDDED_SIDE := 0.12
const BEDDED_SUNK := 0.05
const BEDDED_MOST := 0.14
const BEDDED_BEYOND := 0.55
const BEDDED_LOW := 0.2

## Roofs against the rain: how far the middle of one is at least from the clearing or the spot it belongs to, and how much
## further away it can be, or where there's no room at `ROOF_MOST`, from other ones, from ways, from bridges and from other
## things. The ground below one is at least `ROOF_LOW`, and not more uneven than `ROOF_LEVEL`. All in metres.
##
## By the fire all spots are compared, in so many steps around it: more than a `ROOF_GAP` of so many metres to both sides
## isn't any nicer, and behind the tents is where the cosine of the turn away from the dock is lower than `ROOF_BEHIND`.
const ROOF_NEAR := 3.4
const ROOF_FURTHER := 7.0
const ROOF_MOST := 14.0
const ROOF_APART := 16.0
const ROOF_WAY := 2.7
const ROOF_BRIDGE := 7.0
const ROOF_THINGS := 2.5
const ROOF_LOW := 0.45
const ROOF_LEVEL := 0.17
const ROOF_STEPS := 72
const ROOF_GAP := 5.0
const ROOF_BEHIND := -0.45
## Which ones there are around the fires, and where the ways lead: one of those, or else a hut. By their `shape`.
const HUT := 0
const LONG := 1
const ROUND := 2
const MUSHROOM := 3
const BOAT := 4
const ROOFS_AT_FIRE: Array[int] = [HUT, ROUND, LONG]
const ROOFS_BY := {
	&'dock': [MUSHROOM, HUT, BOAT, ROUND],
	&'beach': [BOAT, ROUND],
	&'cove': [BOAT, HUT],
	&'lookout': [ROUND, HUT],
	&'meadow': [MUSHROOM, LONG],
	&'clearing': [MUSHROOM, ROUND],
}

## Half the width of the ways, in metres.
const WAY_MAIN := 1.4
const WAY_TRAIL := 1.0
## Right around a clearing, up to so many metres from it, walking is so much harder, for ways to lead straight out of it.
const LEAVING_WIDE := 5.0
const LEAVING_HARDER := 2.5
## Ways share where they lead the same way: walking on one that's there already is easier by one of these, but with every other
## that goes along there it's less so, or most of them would leave the camp as one and split up again and again. Up to
## `SHARED_WIDE` metres beside one it's up to so much harder, as nobody needs two next to each other. Closer to the camp that's
## less far, `SHARED_SPREAD` of the way there but `SHARED_LEAST` metres, for them to leave it in all directions.
const SHARED_BY: Array[float] = [0.35, 0.6, 1.6, 2.6]
const SHARED_WIDE := 14
const SHARED_HARDER := 4.0
const SHARED_SPREAD := 0.6
const SHARED_LEAST := 7.0
## Just below the least any square can take, for `Trails`.
const LEAST_EFFORT := 0.99
const LEAST_SHARED := 0.34

## Signs stand where ways leave the camp and where they fork. Ways that begin closer than `SIGN_APART` leave as one, and those
## that are still `SIGN_CLOSE` are a fork right at the camp. They have forked once they are `SIGN_SPLIT`. The sign is between
## them then, or so far `SIGN_ASIDE`, a little before that. There's no other at the camp if this one is closer than
## `SIGN_NEXT`. Nobody needs one if everything it could name is within `SIGN_SIGHT`. All in metres.
const SIGN_ASIDE := 2.5
const SIGN_APART := 4.0
const SIGN_CLOSE := 10.0
const SIGN_SPLIT := 3.2
const SIGN_BETWEEN: Array[int] = [4, 5, 6, 7, 8, 10, 12]
const SIGN_BEFORE: Array[int] = [2, 4, 0, 6]
const SIGN_NEXT := 13
const SIGN_SIGHT := 18.0
## Whoever turns less than this at a fork goes straight ahead, in radians. How far that looks back and ahead, in metres.
const FORK_STRAIGHT := 0.4
const FORK_BACK := 5
const FORK_AHEAD := 7

## How far branches reach, in metres, for a tree that isn't scaled.
const BRANCHES := { &'pine': 1.35, &'oak': 2.1, &'birch': 1.05, &'rock': 0.0 }
## How many grow on 100 square metres of land.
const DENSITY_OAK := 0.3
const DENSITY_PINE := 2.4
const DENSITY_ROCK := 0.26
const DENSITY_YOUNG_PINE := 0.55
const DENSITY_YOUNG_OAK := 0.08
## Young trees: how big they are, and how much more room they have, for everyone to get around them.
const YOUNG := { &'pine': [0.38, 0.66], &'oak': [0.5, 0.75] }
const YOUNG_ROOM := 0.2
const YOUNG_IN_WOODS := 0.12
## How big a tree still gets out at the edge of its wood, next to one in the middle of it.
const PINE_AT_EDGE := 0.55
const BIRCH_AT_EDGE := 0.6
## No trees or rocks stand where this much of a spot belongs to the beach that a way leads to.
const STRAND_BARE := 0.4
## The furthest away anything can be that a tree or a rock needs room from, in metres.
const ROOM_MOST := 2.4 + 0.85 * 1.4 + 1.4
## Two numbers that are closer than this are compared again with all of their digits.
const CLOSE_CALL := 1e-9

## Whatever stands at the camp makes room for the ways, by going around the fire in steps of so many radians. It takes up that
## many metres around its middle, and ropes and branches a little more.
const ASIDE_TURN := 0.05
const ASIDE_TRIES := 100
const TAKES_TENT := 3.0
const TAKES_TREE := 1.6
const TAKES_SMALL := 0.6

## A dock ends where the sea is `PIER_DEEP`, or up to `PIER_BEYOND` metres further out. A big one has nothing in front of it so
## many metres out, or `PIER_CLEAR` metres around there.
const PIER_DEEP := 2.2
const PIER_BEYOND := 2.5
const PIER_OPEN: Array[float] = [18.0, 26.0, 36.0, 48.0, 60.0]
const PIER_CLEAR := 7.0
## Docks are at least this much of a turn around the camp apart, with land between them that goes so many metres inland.
const SIDES := (100.0 / 180.0) * PI
const INLAND := 6.0

## Where smaller camps can be: how far from the big one, and from water, in metres, and how many spots to look at.
const AWAY_LEAST := 38.0
const AWAY_MOST := 125.0
const AWAY_RIVER := 12.0
const AWAY_TRIES := 6000
## How far apart they are, and from wherever else ways lead, and how much the ground there goes up and down, in metres: less
## and less of a good place, until there's one. `like` is how much it has to be one in the woods, or out of them.
const PLACES: Array[Dictionary] = [
	{ apart = 36.0, level = 0.7, like = 0.8 },
	{ apart = 28.0, level = 0.9, like = 0.7 },
	{ apart = 24.0, level = 1.2, like = 0.6 },
	{ apart = 18.0, level = 1.6, like = 0.5 },
]
## Everything at one is closer to its fire than this, and no way leads through there, or that close to one of its tents.
const ROOM_REACH := 7.5
const ROOM_WAY := 5.0
const ROOM_TENT := 5.0
## A fire on the beach is this high above the sea, with nothing around it lower than `SHORE_LEAST`, and there is water this far
## out from it, in metres.
const SHORE_LOW := 0.45
const SHORE_HIGH := 0.95
const SHORE_LEAST := 0.05
const SHORE_SLOPE := 0.5
const SHORE_REACH := 4.0
const SHORE_WATER: Array[float] = [12.0, 18.0, 26.0, 34.0]

## The other places are as far from everything else as they can be, but at least `FINDS_APART` from it, and so far from the
## river, in metres. `FINDS_FAR` is how much each metre from the camp counts next to that.
const FINDS_APART := 17.0
const FINDS_RIVER := 9.0
const FINDS_LEAST := 26.0
const FINDS_TRIES := 2500
const FINDS_FAR := 0.12
## On an isle: how far its fire and the other place are from its middle, and how far it's level and up to where it's as usual,
## in metres.
const APART_FIRE := 4.4
const APART_PLACE := 4.8
const APART_INNER := 8.0
const APART_OUTER := 12.0
const APART_HEIGHT := 1.15
## What is made level gets as high as the ground around it this much further out, in metres.
const LEVELED := 3.5

## How much of the work is done once everything has its place.
const GROWN := 0.7
## How many squares of a row of the ground are painted at once.
const PAINTS := 6
## How often to look for a better island, and how much of its land has to be in one piece.
const ATTEMPTS := 24
const WHOLE := 0.9
const WHOLE_STEP := 6


## Where a way leads: what's there, where it ends, and which way one looks there.
class Goal:
	extends RefCounted
	var to: StringName
	var at: Point
	var after: Array[Point] = []
	var dock: Deck
	var turn: float

	func _init(leads_to: StringName, its_at: Point, its_turn: float) -> void:
		to = leads_to
		at = its_at
		turn = its_turn


## A spot at the shore, which way the sea is, and how long the way there is.
class Shore:
	extends RefCounted
	var at: Point
	var turn: float
	var length: float


## A spot that something needs room at, `radius` metres around it.
class Taken:
	extends Point
	var radius: float

	func _init(at_x: float, at_z: float, its_radius: float) -> void:
		super(at_x, at_z)
		radius = its_radius


## A way to somewhere, as a spot for every metre, with those that are behind already.
class Route:
	extends RefCounted
	var to: StringName
	var steps: Array[Point]
	var past: Array[Point]

	func _init(leads_to: StringName, its_steps: Array[Point], its_past: Array[Point]) -> void:
		to = leads_to
		steps = its_steps
		past = its_past

	## The rest of it, after so many metres.
	func onwards(after: int) -> Route:
		var behind: Array[Point] = past.duplicate()
		behind.append_array(steps.slice(0, after))
		return Route.new(to, steps.slice(after), behind)


## Ways that go on from a sign together, and where to.
class Branch:
	extends RefCounted
	var way: StringName
	var group: Array[Route]
	var turned: float


## Gets numbers from 0 to 1.
var progress := Callable()
## How long it may take in one frame, in microseconds, or 0 for all at once.
var most := 0
## How much of the island is there by now, from 0 to 1.
var there := 0.0

var _land: Land
var _seed: int
var _plan: Dictionary
var _half: float
var _coast: LandCoast
var _river: River
var _beach: LandBeach
var _terrain: LandTerrain
## Null if there's no isle.
var _isle: LandCoast.Round
var _goals: Array[Goal] = []
var _tents: Array[Taken] = []
var _tent_turns := PackedFloat64Array()
var _until := 0
## The ways around a spot in twelve steps.
var _ring_x := PackedFloat64Array()
var _ring_z := PackedFloat64Array()


func _init(land: Land) -> void:
	_land = land
	_seed = land.seed
	_plan = land._plan
	_half = land.half
	for i in 12:
		_ring_x.append(Exact.sin((i / 12.0) * TURN))
		_ring_z.append(Exact.cos((i / 12.0) * TURN))


func _random_for(part: int) -> LandRandom:
	return LandRandom.for_part(_seed, part)


## Lets a frame pass if this one has worked long enough. `by_now` is how much of the island is there.
func _breathe(by_now: float) -> void:
	there = by_now * GROWN
	if most == 0 or Time.get_ticks_usec() < _until: return
	if progress.is_valid(): progress.call(there)
	await (Engine.get_main_loop() as SceneTree).process_frame
	_until = Time.get_ticks_usec() + most


func make() -> void:
	_until = Time.get_ticks_usec() + most
	var land := _land
	var shifts := _random_for(1)
	var shift_x := shifts.between(-500, 500)
	land._shift = Point.new(shift_x, shifts.between(-500, 500))
	land.character = _make_character(_random_for(10))
	land._woods_from = Land.WOODED[land.character.woods]
	# Until there's one with a river and a place for a bridge, and without a big piece of it far off
	var bridges: Array[Deck] = await _draw(2, 3, 4)
	for attempt in range(1, ATTEMPTS):
		await _breathe(0.02 * attempt)
		if _river and bridges and _is_whole(): break
		var part := 100 + attempt * 10
		bridges = await _draw(part, part + 1, part + 2)
	land._coast = _coast
	land.river = _river
	await _breathe(0.2)
	_beach = LandBeach.new(_coast, _river, _plan, land._shift, _seed)
	land._beach = _beach
	_terrain = LandTerrain.new(_beach)
	land._terrain = _terrain
	await _terrain.find_sea(_breathe.bind(0.25))
	await _breathe(0.3)
	for bridge in bridges: _beach.crossings.append(bridge.middle())
	_beach.settle_hills(_place_hills(_random_for(5)))

	# How people get around decides where everything goes
	var links: Array[Trails.Link] = []
	for bridge in bridges:
		var link := Trails.Link.new()
		var a := bridge.beside(bridge.rotation, -1.8)
		var b := bridge.beside(bridge.rotation, bridge.length + 1.8)
		link.a = Trails.index_in(_half, a.x, a.z)
		link.b = Trails.index_in(_half, b.x, b.z)
		link.length = a.distance_to(b)
		links.append(link)
	var efforts: PackedFloat64Array = await _measure_efforts()
	var middle := PackedInt32Array([Trails.index_in(_half, 0, 0)])
	var rough := Trails.new(_half, middle, _uneven(efforts, _seed), links, LEAST_EFFORT)
	await _breathe(0.45)
	await _place_goals(_random_for(6), rough)
	await _breathe(0.5)
	await _place_hangouts(_random_for(8), rough)
	await _breathe(0.55)
	var apart: Spot = _settle(_random_for(11)) if _isle else null
	await _place_spots(_random_for(12), rough, apart)
	if apart: land.spots.append(apart)
	land.fires.append(Point.new())
	for one in land.hangouts: land.fires.append(one)
	if _goals:
		for spot in rough.way_to(_goals[0].at):
			if Exact.hypot(spot.x, spot.z) <= _plan.level[0]: continue
			land.heading = Exact.atan2(spot.x, spot.z)
			break
	land.spawn = Point.new().beside(land.heading, _plan.spawn)
	await _breathe(0.6)
	await _find_ways(rough, efforts, links)
	_settle_ground(bridges)
	await _breathe(0.75)
	land._paths = LandPaths.new(_half, land.ways)
	land._bare = LandBare.new(land, land._paths, _seed + BARE_SEED)
	_place_camp()
	_count_squares()
	land._find_planks()
	await _breathe(0.8)
	await _place_things()
	# All of the ground is drawn anyway
	if most:
		for i in land._rows():
			await _paint_row(i)
	if progress.is_valid(): progress.call(1.0)


static func _make_character(random: LandRandom) -> Land.Character:
	var character := Land.Character.new()
	character.shape = [&'arms', &'long', &'bay', &'round'][random.one_of(4)]
	character.woods = [&'few', &'some', &'some', &'many'][random.one_of(4)]
	character.hills = [&'few', &'some', &'some', &'many'][random.one_of(4)]
	return character


## The same as `_paint_row` of the land, a few squares at a time.
func _paint_row(row: int) -> void:
	var blocks := _coast._blocks
	var done := 1 + (1 / GROWN - 1) * row / _land._rows()
	for i in range(0, blocks, PAINTS):
		_terrain.finish_row(row, i, mini(i + PAINTS, blocks))
		await _breathe(done)
	for i in range(0, blocks, PAINTS):
		_land._bare.paint_row(row, _terrain.values, Land.IN_SIGHT, i, mini(i + PAINTS, blocks))
		await _breathe(done)
	_land._painted += 1


func _draw(coasts: int, rivers: int, bridges: int) -> Array[Deck]:
	_coast = LandCoast.new(_random_for(coasts), _plan, _land.character.shape)
	await _breathe(0.0)
	_isle = _coast.isle
	_river = River.make(_random_for(rivers), _coast, _plan)
	await _breathe(0.0)
	if _river: return _place_bridges(_random_for(bridges))
	var none: Array[Deck] = []
	return none


## Where the river can be crossed: close to the camp first, and then far away from the other bridges.
func _place_bridges(random: LandRandom) -> Array[Deck]:
	var bends := _river.bends
	var sites: Array[River.Bend] = []
	var scores := PackedFloat64Array()
	for i in range(2, bends.size() - 2):
		var bend := bends[i]
		var far := Exact.hypot(bend.x, bend.z)
		if far < _plan.river[0] or _coast.at(bend.x, bend.z) > -10: continue
		if _river.pond and _river.pond.distance_to(bend) < _river.pond.radius + 7: continue
		var bent := absf(Exact.sin(bends[i + 2].turn - bends[i - 2].turn))
		if bent > 0.75: continue
		# Land on both sides
		var is_land := true
		for along: float in [-10.0, 10.0]:
			var end := bend.beside(bend.turn + PI / 2, along)
			if _coast.at(end.x, end.z) > -8: is_land = false
		if not is_land: continue
		sites.append(bend)
		scores.append(maxf(0, far - _plan.river[1]) + bent * 12 + random.next() * 6)
	var chosen: Array[River.Bend] = []
	for i in _order(scores):
		if chosen.size() >= _plan.bridges: break
		if chosen.all(func(bend: River.Bend) -> bool: return bend.distance_to(sites[i]) > 34): chosen.append(sites[i])
	var bridges: Array[Deck] = []
	for bend in chosen:
		var rotation := bend.turn + PI / 2
		var length: float = Deck.BRIDGE.length
		bridges.append(Deck.make(&'bridge', bend.beside(rotation, -length / 2), rotation, length))
	return bridges


## The places of some numbers from the lowest to the highest. Those that are the same stay in their order.
static func _order(numbers: PackedFloat64Array) -> PackedInt32Array:
	var pairs := []
	for i in numbers.size(): pairs.append([numbers[i], i])
	pairs.sort()
	var order := PackedInt32Array()
	for pair: Array in pairs: order.append(pair[1])
	return order


## Whether most of the land is in one piece with the camp, rivers and an isle aside.
func _is_whole() -> bool:
	var steps := int(_half / WHOLE_STEP)
	var count := steps * 2 + 1
	var is_land := PackedByteArray()
	is_land.resize(count * count)
	var all := 0
	for row in count:
		for column in count:
			var x := float((column - steps) * WHOLE_STEP)
			var z := float((row - steps) * WHOLE_STEP)
			if _coast.low(_coast.block_at(x, z)) >= -2: continue
			if _coast.at(x, z) >= -2: continue
			if _isle and Exact.hypot(_isle.x - x, _isle.z - z) < _isle.radius + 4: continue
			is_land[row * count + column] = 1
			all += 1
	var seen := 0
	var next := PackedInt32Array([steps * count + steps])
	while next:
		var i := next[-1]
		next.resize(next.size() - 1)
		if is_land[i] == 0: continue
		is_land[i] = 0
		seen += 1
		# There's nothing but sea along the edge
		next.append_array([i + 1, i - 1, i + count, i - count])
	return seen > all * WHOLE


func _place_hills(random: LandRandom) -> Array[LandBeach.Hill]:
	var hills: Array[LandBeach.Hill] = []
	var hilly: Dictionary = Land.HILLY[_land.character.hills]
	var count := maxi(1, floori(random.between(_plan.hills[0], _plan.hills[1]) * hilly.times + 0.5))
	for attempt in 400:
		if hills.size() >= count: break
		var x := random.between(-_half, _half)
		var z := random.between(-_half, _half)
		# The first one is the highest
		var high: Array = hilly.height if hills else hilly.first
		var height := random.between(high[0], high[1])
		var spread := random.between(7, 12) if hills else random.between(11.5, 14)
		if _coast.at(x, z) > -spread * 0.95: continue
		if Exact.hypot(x, z) < _plan.level[1] + spread * 0.7: continue
		if _river and _river.away(x, z, _beach.crossings) < spread * 0.85: continue
		var hill := LandBeach.Hill.new(x, z)
		hill.height = height
		hill.spread = spread
		if _beach.crossings.any(func(one: Point) -> bool: return one.distance_to(hill) < spread + 9): continue
		if hills.any(func(one: LandBeach.Hill) -> bool: return one.distance_to(hill) < (one.spread + spread) * 0.75): continue
		hills.append(hill)
	return hills


## How hard it is to walk at a spot, or INF where nobody would.
func _effort(x: float, z: float) -> float:
	var height := _terrain.at(x, z)
	if height < 0.5: return INF
	var slope := Exact.hypot(
		_terrain.at(x + 1, z) - _terrain.at(x - 1, z), _terrain.at(x, z + 1) - _terrain.at(x, z - 1)
	) / 2
	if slope > 0.75: return INF
	# Around the hills and away from the beach
	return 1 + slope * 5 + smoothstep(1.3, 0.6, height) * 2


## The same for all squares of `STRIDE`.
func _measure_efforts() -> PackedFloat64Array:
	var count := Trails.side_of(_half)
	var efforts := PackedFloat64Array()
	efforts.resize(count * count)
	efforts.fill(INF)
	var side := _terrain.side
	for row in range(1, count - 1):
		await _breathe(0.3 + 0.15 * row / count)
		for column in range(1, count - 1):
			# There's nothing to walk on far out, and four squares in a row are in the same one of these
			if _coast.low((row >> 2) * _coast._blocks + (column >> 2)) > LandBeach.ALWAYS_DEEP: continue
			var i := row * 4 * side + column * 4
			var height := _terrain.corner(i)
			if height < 0.5: continue
			var across := _terrain.corner(i + 2) - _terrain.corner(i - 2)
			var along := _terrain.corner(i + 2 * side) - _terrain.corner(i - 2 * side)
			var slope := sqrt(across * across + along * along) / 2
			if slope > 0.75: continue
			efforts[row * count + column] = 1 + slope * 5 + smoothstep(1.3, 0.6, height) * 2
	return efforts


## Two ways are never equally long, so that every computer picks the same one, and none of them is straight.
func _uneven(efforts: PackedFloat64Array, seed: int) -> PackedFloat64Array:
	var noise := LandNoise.new(seed, ceili(_half * Trails.FINE) + 1)
	var count := Trails.side_of(_half)
	var costs := efforts.duplicate()
	for i in costs.size():
		if is_inf(costs[i]): continue
		var x := i % count * STRIDE - _half
		var z := i / count * STRIDE - _half
		costs[i] = costs[i] * (1 + noise.at(x * Trails.UNEVEN, z * Trails.UNEVEN) * 2) \
			+ noise.at(x * Trails.FINE, z * Trails.FINE) * 0.4
	return costs


## Where the ways lead: to the docks, up the highest hill, and to a beach far away from them.
func _place_goals(random: LandRandom, reach: Trails) -> void:
	var shore: Array[Shore] = []
	var scores := PackedFloat64Array()
	var steps := 160
	for i in steps:
		# Along rays from the camp, so also into the bays
		var angle := (i / float(steps)) * TURN
		var ahead := Exact.sin(angle)
		var aside := Exact.cos(angle)
		var distance: float = _plan.level[0]
		await _breathe(0.45 + 0.02 * i / steps)
		while distance < _half - 24:
			var x := ahead * distance
			var z := aside * distance
			distance += 1.5
			var block := _coast.block_at(x, z)
			if _coast.low(block) > -1 or _coast.high(block) < -6: continue
			var to_coast := _coast.at(x, z)
			if to_coast < -4 or to_coast > -2.4: continue
			var turn := _seaward(x, z)
			var at := Point.new(x, z)
			var length := reach.length_to(at.beside(turn, -8))
			if is_inf(length) or (_river and _river.away(x, z) < 10): continue
			var one := Shore.new()
			one.at = at
			one.turn = turn
			one.length = length
			shore.append(one)
			scores.append(absf(length - _plan.core * 2.6) * 0.5 + random.next() * 40)
	var docks: Array[Deck] = []
	for i in _order(scores):
		if docks.size() >= _plan.docks: break
		await _breathe(0.47)
		var at := shore[i].at
		var turn := shore[i].turn
		if docks.any(func(dock: Deck) -> bool: return not _is_elsewhere(dock, at)): continue
		if not _is_open(at, turn): continue
		var back := 0.0
		while back < 12:
			var spot := at.beside(turn, -back)
			if _terrain.at(spot.x, spot.z) >= Deck.DOCK.top - 0.28: break
			back += 0.25
		var start := at.beside(turn, -back)
		var before := start.beside(turn, -5)
		if is_inf(reach.length_to(before)): continue
		var goal := Goal.new(&'dock', before, turn)
		goal.dock = Deck.make(&'dock', start, turn, _dock_length(start, turn))
		goal.after = [start, start.beside(turn, 2)]
		docks.append(goal.dock)
		_goals.append(goal)
	# One big dock for the open sea, on islands that are big enough for it
	if _plan.harbor:
		for dock in docks:
			if not _is_at_open_sea(dock): continue
			dock.length = Deck.DOCK_LENGTHS[-1]
			break
	var highest := _beach.hills[0] if _beach.hills else null
	if highest and not is_inf(reach.length_to(highest)):
		_goals.append(Goal.new(&'lookout', Point.new(highest.x, highest.z), Exact.atan2(highest.x, highest.z)))
	# At least one of the ways goes across the river
	var is_crossed := _is_any_across(reach)
	var beaches: Array[Goal] = []
	var worse := PackedFloat64Array()
	for one in shore:
		await _breathe(0.48)
		var spot := one.at.beside(one.turn, -3.5)
		var gap := INF
		for goal in _goals: gap = minf(gap, goal.at.distance_to(spot))
		if gap <= 38 or _terrain.at(spot.x, spot.z) <= 0.5 or is_inf(reach.length_to(spot)): continue
		beaches.append(Goal.new(&'beach', spot, one.turn))
		worse.append(-(one.length + gap + (0.0 if is_crossed or not _is_across(reach, spot) else 1000.0)))
	var pick := random.one_of(4)
	if beaches: _goals.append(beaches[_order(worse)[pick]] if pick < beaches.size() else beaches[0])
	# Or at least to the other side of it
	if _is_any_across(reach): return
	for crossing in _beach.crossings:
		for i in 24:
			var at := crossing.beside((i / 24.0) * TURN, 16)
			if is_inf(reach.length_to(at)) or not _is_across(reach, at): continue
			_goals.append(Goal.new(&'clearing', at, Exact.atan2(at.x - crossing.x, at.z - crossing.z)))
			return


func _is_any_across(reach: Trails) -> bool:
	return _goals.any(func(goal: Goal) -> bool: return _is_across(reach, goal.at))


## Whether the way to a spot leads over a bridge.
static func _is_across(reach: Trails, spot: Point) -> bool:
	var way := reach.way_to(spot)
	for i in range(1, way.size()): if way[i].distance_to(way[i - 1]) > STRIDE * 2: return true
	return false


## Whether there's open water ahead of a spot at the shore.
func _is_open(at: Point, turn: float) -> bool:
	for out: float in [8.0, 12.0, 16.0, 20.0, 24.0]:
		for side: float in [-7.0, 0.0, 7.0]:
			var spot := at.beside(turn, out, side)
			if _coast.at(spot.x, spot.z) <= out * 0.55 - absf(side) * 0.5: return false
	return true


## Whether a spot at the shore is on another side of the island than a dock, and at other water: one is enough for each.
func _is_elsewhere(dock: Deck, at: Point) -> bool:
	var apart := absf(Exact.atan2(dock.x, dock.z) - Exact.atan2(at.x, at.z))
	if minf(apart, TURN - apart) < SIDES: return false
	var end := dock.beside(dock.rotation, dock.length)
	var steps := ceili(end.distance_to(at) / 3)
	for i in steps:
		var t := i / float(steps)
		if _coast.at(end.x + (at.x - end.x) * t, end.z + (at.z - end.z) * t) < -INLAND: return true
	return false


## Only as long as it takes to get to deep water.
func _dock_length(start: Point, turn: float) -> float:
	for length in Deck.DOCK_LENGTHS:
		var spot := start.beside(turn, length - PIER_BEYOND)
		if _terrain.at(spot.x, spot.z) < -PIER_DEEP: return length
	return Deck.DOCK_LENGTHS[-1]


## Whether there's nothing but the sea in front of it, far out and to both sides.
func _is_at_open_sea(dock: Deck) -> bool:
	for out in PIER_OPEN:
		for aside: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
			var spot := dock.beside(dock.rotation, out, aside * out)
			if maxf(absf(spot.x), absf(spot.z)) <= _half and _coast.at(spot.x, spot.z) <= PIER_CLEAR: return false
	return true


## The spot of twelve around another one where people get to the camp from the easiest, or null.
func _easiest_around(reach: Trails, spot: Point, away: float) -> Point:
	var best: Point = null
	var least := INF
	for i in 12:
		var at := Point.new(spot.x + _ring_x[i] * away, spot.z + _ring_z[i] * away)
		var length := reach.length_to(at)
		if length < least:
			least = length
			best = at
	return best


## Finds a place for each of the smaller camps, and has a way lead there.
func _place_hangouts(random: LandRandom, reach: Trails) -> void:
	var placed := _land.hangouts
	for goal in _goals:
		if goal.to != &'lookout' or not _plan.hangouts.has(&'lookout'): continue
		placed.append(Hangout.make(&'lookout', goal.at, goal.turn))
		break
	# As many as it takes, as they are the only ones who ask for these numbers
	var spots: Array[Point] = []
	var others := PackedFloat64Array()
	for goal in _goals: others.append_array([goal.at.x, goal.at.z])
	for one in placed: others.append_array([one.x, one.z])
	for kind: StringName in _plan.hangouts:
		if kind == &'lookout': continue
		var spot: Point = null
		for place in PLACES:
			for i in AWAY_TRIES:
				if i % 32 == 0: await _breathe(0.5)
				if i >= spots.size():
					var turn := random.next() * TURN
					spots.append(Point.new().beside(turn, random.between(AWAY_LEAST, AWAY_MOST)))
				if not _is_like(kind, spots[i], place, others): continue
				spot = spots[i]
				break
			if spot: break
		if not spot: continue
		# Open to where people come from
		var at := spot.beside(_seaward(spot.x, spot.z) + PI, ROOM_WAY + 1.5) if kind == &'cove' \
			else _easiest_around(reach, spot, ROOM_WAY + 1.5)
		if not at or is_inf(reach.length_to(at)): continue
		var heading := Exact.atan2(at.x - spot.x, at.z - spot.z)
		var hangout := Hangout.make(kind, spot, heading)
		placed.append(hangout)
		var goal := Goal.new(kind, at, heading)
		goal.after = [spot.beside(heading, hangout.clearing - 0.6)]
		_goals.append(goal)
		others.append_array([at.x, at.z, spot.x, spot.z])


## Whether a spot is a good place for a smaller camp.
func _is_like(kind: StringName, spot: Point, place: Dictionary, others: PackedFloat64Array) -> bool:
	var x := spot.x
	var z := spot.z
	var apart: float = place.apart
	for i in range(0, others.size(), 2):
		var dx := others[i] - x
		var dz := others[i + 1] - z
		if sqrt(dx * dx + dz * dz) < apart: return false
	var is_cove := kind == &'cove'
	if _coast.low(_coast.block_at(x, z)) >= (-4 if is_cove else -15): return false
	var to_coast := _coast.at(x, z)
	if is_cove:
		if to_coast <= -11 or to_coast >= -4 or not _is_shore(spot): return false
	else:
		if to_coast >= -15: return false
		var depth := _land.woods(x, z)
		if depth <= place.like if kind == &'grove' else depth >= 1 - place.like: return false
	if _river and _river.away(x, z) < AWAY_RIVER: return false
	var level: float = place.level + (SHORE_SLOPE if is_cove else 0.0)
	var bottom := SHORE_LEAST if is_cove else 0.45
	var lowest := _terrain.at(x, z)
	var highest := lowest
	var reaches := SHORE_REACH if is_cove else ROOM_REACH
	for away: float in [3.0, reaches]:
		for i in 12:
			var height := _terrain.at(x + _ring_x[i] * away, z + _ring_z[i] * away)
			lowest = minf(lowest, height)
			highest = maxf(highest, height)
			if lowest < bottom or highest - lowest > level: return false
	if is_cove: return lowest > bottom and highest - lowest < level
	for i in 12: if is_inf(_effort(x + _ring_x[i] * reaches, z + _ring_z[i] * reaches)): return false
	return true


## Puts a fire on an isle, and something to find, which is what this returns.
func _settle(random: LandRandom) -> Spot:
	var kind := Spot.APART[random.one_of(Spot.APART.size())]
	# Both of them beside where people get out of the water
	var side := 1 if random.next() < 0.5 else -1
	var turn := Exact.atan2(-_isle.x, -_isle.z) + side * random.between(1.3, 1.8)
	_make_level(_isle, APART_INNER, APART_OUTER, APART_HEIGHT)
	# There's room for a fire in a circle of stones, and a boat only gets as far as the beach
	var fire: Point = _isle if kind == &'stones' else _isle.beside(turn, APART_FIRE)
	var away := 0.0 if kind == &'stones' else APART_PLACE
	if kind == &'wreck':
		while away < _isle.radius:
			var spot := _isle.beside(turn, -away)
			if _coast.at(spot.x, spot.z) >= -4.5: break
			away += 1
	_land.hangouts.append(Hangout.make(&'isle', fire, turn + PI))
	return Spot.make(kind, _isle.beside(turn, -away), turn + 1.2 if kind == &'wreck' else turn, true)


func _make_level(at: Point, inner: float, outer: float, height: float) -> void:
	var one := LandBeach.Leveled.new(at.x, at.z)
	one.inner = inner
	one.outer = outer
	one.height = height
	_beach.leveled.append(one)


## Finds places for something special where there's nothing else yet, and has a way lead there.
func _place_spots(random: LandRandom, reach: Trails, taken: Spot) -> void:
	var placed := _land.spots
	var names: Array[StringName] = []
	var order := PackedFloat64Array()
	for kind in Spot.KINDS:
		if taken and kind == taken.kind: continue
		names.append(kind)
		order.append(random.next())
	var reaches := _half - 30
	var candidates := PackedFloat64Array()
	var from: float = _plan.clearing + FINDS_LEAST
	for i in FINDS_TRIES:
		if i % 64 == 0: await _breathe(0.55)
		var x := random.between(-reaches, reaches)
		var z := random.between(-reaches, reaches)
		if sqrt(x * x + z * z) <= from or _coast.low(_coast.block_at(x, z)) >= -4: continue
		var to_coast := _coast.at(x, z)
		if to_coast < -4: candidates.append_array([x, z, to_coast])
	for number in _order(order):
		if placed.size() >= _plan.spots: break
		var kind := names[number]
		var place: Dictionary = Spot.PLACES[kind]
		var room: float = place.room
		var others := PackedFloat64Array()
		for goal in _goals: others.append_array([goal.at.x, goal.at.z])
		for one in _land.hangouts: others.append_array([one.x, one.z])
		for one in placed: others.append_array([one.x, one.z])
		var free := PackedInt32Array()
		var worse := PackedFloat64Array()
		for k in range(0, candidates.size(), 3):
			var inland := -candidates[k + 2]
			if inland <= place.inland[0] or inland >= place.inland[1]: continue
			var x := candidates[k]
			var z := candidates[k + 1]
			var least := INF
			for i in range(0, others.size(), 2):
				var dx := others[i] - x
				var dz := others[i + 1] - z
				least = minf(least, dx * dx + dz * dz)
			var gap := sqrt(least)
			if gap <= FINDS_APART + room: continue
			free.append(k)
			worse.append(-(gap + sqrt(x * x + z * z) * FINDS_FAR))
		await _breathe(0.58)
		for i in _order(worse):
			var spot := Point.new(candidates[free[i]], candidates[free[i] + 1])
			if _try_spot(reach, kind, place, spot): break


## Puts something special at a spot if that's a good place for it.
func _try_spot(reach: Trails, kind: StringName, place: Dictionary, spot: Point) -> bool:
	var room: float = place.room
	if _river and _river.away(spot.x, spot.z) < FINDS_RIVER + room: return false
	for one in _beach.crossings: if one.distance_to(spot) < LandBeach.CROSSING_OUTER + room: return false
	var lowest := _terrain.at(spot.x, spot.z)
	var highest := lowest
	var sum := lowest
	for away: float in [room / 2, room]:
		for i in 12:
			var height := _terrain.at(spot.x + _ring_x[i] * away, spot.z + _ring_z[i] * away)
			lowest = minf(lowest, height)
			highest = maxf(highest, height)
			sum += height
			if highest - lowest > place.uneven: return false
	if kind == &'wreck':
		if lowest < 0.05 or highest > 0.95 or not _is_shore(spot): return false
	elif lowest < 0.75: return false
	# From where people get there the easiest
	var edge := _easiest_around(reach, spot, place.way + 1.5) if place.way else spot
	if not edge or is_inf(reach.length_to(edge)): return false
	var heading := Exact.atan2(edge.x - spot.x, edge.z - spot.z) if place.way else 0.0
	if place.level: _make_level(spot, room, room + LEVELED, sum / 25)
	var turn := _seaward(spot.x, spot.z) + 0.9 if kind == &'wreck' else heading
	_land.spots.append(Spot.make(kind, spot, turn, false))
	var goal := Goal.new(kind, edge, heading)
	if kind == &'stones': goal.after = [spot]
	_goals.append(goal)
	return true


## Which way the sea is.
func _seaward(x: float, z: float) -> float:
	return Exact.atan2(_coast.at(x + 3, z) - _coast.at(x - 3, z), _coast.at(x, z + 3) - _coast.at(x, z - 3))


## Whether it's on the sand, with nothing but the sea in front of it.
func _is_shore(spot: Point) -> bool:
	var height := _terrain.at(spot.x, spot.z)
	if height < SHORE_LOW or height > SHORE_HIGH: return false
	var turn := _seaward(spot.x, spot.z)
	for out in SHORE_WATER:
		var ahead := spot.beside(turn, out)
		if _terrain.at(ahead.x, ahead.z) >= 0: return false
	return true


## Has ways lead to all goals, the closest ones first, for others to go on from there.
func _find_ways(rough: Trails, efforts: PackedFloat64Array, links: Array[Trails.Link]) -> void:
	var land := _land
	var edge: float = _plan.clearing
	var count := Trails.side_of(_half)
	# What doesn't change from one way to the next: INF where none of them goes
	var alone := efforts.duplicate()
	for i in alone.size():
		if is_inf(alone[i]): continue
		var x := i % count * STRIDE - _half
		var z := i / count * STRIDE - _half
		if sqrt(x * x + z * z) < edge - 1: alone[i] = INF
	for one in land.hangouts: if one.kind != &'lookout': _keep_free(alone, one, ROOM_WAY)
	for one in land.spots: _keep_free(alone, one, Spot.PLACES[one.kind].way)
	for camp in land.hangouts:
		for tent: Dictionary in Hangout.furniture_of(camp.kind):
			if tent.kind == &'tent': _keep_free(alone, camp.beside(camp.heading, tent.z, tent.x), ROOM_TENT)
	var ones := PackedFloat64Array()
	ones.resize(alone.size())
	ones.fill(INF)
	var leaving := PackedFloat64Array()
	leaving.resize(alone.size())
	var noise := LandNoise.new(_seed + 1, ceili(_half * Trails.FINE) + 1)
	var uneven := leaving.duplicate()
	var fine := leaving.duplicate()
	var wides := leaving.duplicate()
	var costs := ones.duplicate()
	for i in alone.size():
		if is_inf(alone[i]): continue
		var x := i % count * STRIDE - _half
		var z := i / count * STRIDE - _half
		var away := sqrt(x * x + z * z)
		leaving[i] = LEAVING_HARDER if away < edge + LEAVING_WIDE else 1.0
		uneven[i] = 1 + noise.at(x * Trails.UNEVEN, z * Trails.UNEVEN) * 2
		fine[i] = noise.at(x * Trails.FINE, z * Trails.FINE) * 0.4
		wides[i] = minf(SHARED_WIDE, maxf(SHARED_LEAST, (away - edge) * SHARED_SPREAD))
		costs[i] = alone[i] * leaving[i] * uneven[i] + fine[i]
	# How far squares are from the ways there are so far, in metres, and how many of them go through each
	var beaten := ones
	var used := PackedInt32Array()
	used.resize(alone.size())
	var reach := SHARED_WIDE / STRIDE
	var starts := PackedInt32Array()
	for i in 24:
		var start := Point.new().beside((i / 24.0) * TURN, edge)
		starts.append(Trails.index_in(_half, start.x, start.z))
	var lengths := PackedFloat64Array()
	for goal in _goals: lengths.append(rough.length_to(goal.at))
	var found: Array[PackedInt32Array] = []
	var way_of := {}
	for number in _order(lengths):
		await _breathe(0.6 + 0.15 * found.size() / _goals.size())
		var goal := _goals[number]
		var to := Trails.index_in(_half, goal.at.x, goal.at.z)
		var trails := Trails.new(_half, starts, costs, links, LEAST_SHARED, to)
		var way := PackedInt32Array()
		while to >= 0:
			way.append(to)
			to = trails.from[to]
		way.reverse()
		way = _joined(way, found)
		if way.size() < 2: continue
		way_of[number] = way
		found.append(way)
		# Everything around it is harder or easier to walk through now
		for i in way:
			used[i] += 1
			var column := i % count
			var row := i / count
			for other_row in range(maxi(0, row - reach), mini(count - 1, row + reach) + 1):
				var dz := other_row - row
				for other in range(other_row * count + maxi(0, column - reach), other_row * count + mini(count - 1, column + reach) + 1):
					if is_inf(alone[other]): continue
					var dx := other - other_row * count - column
					var away := sqrt(float(dx * dx + dz * dz)) * STRIDE
					if away < beaten[other]: beaten[other] = away
		for i in way:
			var column := i % count
			var row := i / count
			for other_row in range(maxi(0, row - reach), mini(count - 1, row + reach) + 1):
				for other in range(other_row * count + maxi(0, column - reach), other_row * count + mini(count - 1, column + reach) + 1):
					if is_inf(alone[other]): continue
					var others := used[other]
					var beside := SHARED_BY[mini(others, SHARED_BY.size()) - 1] if others else \
						1 + maxf(0, 1 - beaten[other] / wides[other]) * (SHARED_HARDER - 1)
					costs[other] = alone[other] * beside * leaving[other] * uneven[other] + fine[other]
	for number in _goals.size():
		if not way_of.has(number): continue
		var goal := _goals[number]
		var spots: Array[Point] = []
		var way: PackedInt32Array = way_of[number]
		for i in way.size() - 1: spots.append(Point.new(way[i] % count * STRIDE - _half, way[i] / count * STRIDE - _half))
		spots.append(goal.at)
		spots.append_array(goal.after)
		land.ways.append(Way.new(goal.to, Trails.smoothed(spots), WAY_MAIN if goal.to == &'dock' else WAY_TRAIL))


## No way goes that close to a spot.
func _keep_free(costs: PackedFloat64Array, spot: Point, reach: float) -> void:
	var count := Trails.side_of(_half)
	for row in range(maxi(0, floori((spot.z - reach + _half) / STRIDE)), mini(count - 1, ceili((spot.z + reach + _half) / STRIDE)) + 1):
		for column in range(maxi(0, floori((spot.x - reach + _half) / STRIDE)), mini(count - 1, ceili((spot.x + reach + _half) / STRIDE)) + 1):
			if Exact.hypot(spot.x - (column * STRIDE - _half), spot.z - (row * STRIDE - _half)) < reach:
				costs[row * count + column] = INF


## A way that comes to another one is that one up to there, or the two would only go around something and meet again.
static func _joined(way: PackedInt32Array, others: Array[PackedInt32Array]) -> PackedInt32Array:
	for i in range(way.size() - 1, -1, -1):
		for other in others:
			var at := other.find(way[i])
			if at < 0: continue
			var both := other.slice(0, at)
			both.append_array(way.slice(i))
			return both
	return way


## How far a spot is from a way.
static func _distance_to(spots: Array[Point], x: float, z: float) -> float:
	var least := INF
	for i in range(1, spots.size()):
		var a := spots[i - 1]
		var dx := spots[i].x - a.x
		var dz := spots[i].z - a.z
		var length := dx * dx + dz * dz
		var part := clampf(((x - a.x) * dx + (z - a.z) * dz) / length, 0, 1) if length else 0.0
		var px := x - a.x - dx * part
		var pz := z - a.z - dz * part
		least = minf(least, px * px + pz * pz)
	return sqrt(least)


## Makes the ground around everything as it should be, now that it's known where that is.
func _settle_ground(bridges: Array[Deck]) -> void:
	var land := _land
	for goal in _goals: if goal.dock: land.decks.append(goal.dock)
	# Only bridges that a way leads across, or people would wonder about the others
	var crossings: Array[Point] = []
	var changed := PackedFloat64Array()
	for i in bridges.size():
		var middle := _beach.crossings[i]
		if land.ways.any(func(way: Way) -> bool: return _distance_to(way.spots, middle.x, middle.z) < 1.2):
			land.decks.append(bridges[i])
			crossings.append(middle)
		else: changed.append_array([middle.x, middle.z, LandBeach.CROSSING_OUTER])
	for goal in _goals:
		if goal.to != &'beach': continue
		_beach.strand = goal.at
		changed.append_array([goal.at.x, goal.at.z, LandBeach.STRAND_REACH])
		break
	for one in land.spots:
		if one.kind == &'spring': land.springs.append(Spring.new(one.x, one.z, _level_of(one) - Spot.SPRING.below))
	for one in _beach.leveled: changed.append_array([one.x, one.z, one.outer])
	_beach.crossings = crossings
	_beach.springs = land.springs
	if changed.is_empty(): return
	_beach.renew(changed)
	for one in crossings: changed.append_array([one.x, one.z, LandBeach.CROSSING_OUTER])
	_terrain.find_sea_again(changed)


## How high a spot was made that is level now.
func _level_of(spot: Point) -> float:
	for one in _beach.leveled: if one.distance_to(spot) < one.inner: return one.height
	return _terrain.at(spot.x, spot.z)


## The ways are where they lead somewhere, and what stands around the fire goes between them.
func _place_camp() -> void:
	var placed: Array[Taken] = []
	for tent in Land.TENTS:
		var turned := _find_room(placed, tent.x, tent.z, TAKES_TENT)
		_tents.append(Taken.new(placed[-1].x, placed[-1].z, 2.4))
		_tent_turns.append(_land.heading + tent.rotation + turned)
	var winter := Land.Winter.new()
	_find_room(placed, Land.TREE[0], Land.TREE[1], TAKES_TREE)
	winter.tree = Point.new(placed[-1].x, placed[-1].z)
	_find_room(placed, Land.SNOWMAN[0], Land.SNOWMAN[1], TAKES_SMALL)
	winter.snowman = Point.new(placed[-1].x, placed[-1].z)
	for cane in Land.CANES:
		_find_room(placed, cane[0], cane[1], TAKES_SMALL)
		winter.canes.append(Point.new(placed[-1].x, placed[-1].z))
	_land.winter = winter


## Adds the closest spot that is as far from the fire, but beside the ways and what is there already, and returns how far it
## turned.
func _find_room(placed: Array[Taken], x: float, z: float, radius: float) -> float:
	var spot := _land.at_camp(x, z)
	var turn := Exact.atan2(spot.x, spot.z)
	var away := Exact.hypot(spot.x, spot.z)
	for i in ASIDE_TRIES:
		var turned := ceilf(i / 2.0) * (1 if i % 2 else -1) * ASIDE_TURN
		var at := Point.new().beside(turn + turned, away)
		if _land.is_on_path(at.x, at.z, radius): continue
		if placed.any(func(other: Taken) -> bool: return other.distance_to(at) <= other.radius + radius): continue
		placed.append(Taken.new(at.x, at.z, radius))
		return turned
	placed.append(Taken.new(spot.x, spot.z, radius))
	return 0.0


## Finds all squares with land in them, and what the island looks like from far away.
func _count_squares() -> void:
	var count := Trails.side_of(_half) - 1
	var squares := PackedInt32Array()
	# Only the first and the last in a row can be on the outside
	var ends: Array[Point] = []
	var side := _terrain.side
	var from := int(_half)
	for column in count:
		var begin := squares.size()
		for row in count:
			if _coast.low((row >> 2) * _coast._blocks + (column >> 2)) > LandBeach.ALWAYS_DEEP: continue
			if _terrain.corner(row * 4 * side + column * 4) > -0.1:
				squares.append(column * STRIDE - from)
				squares.append(row * STRIDE - from)
		if squares.size() == begin: continue
		ends.append(Point.new(squares[begin], squares[begin + 1]))
		if squares.size() > begin + 2: ends.append(Point.new(squares[-2], squares[-1]))
	_land._squares = squares
	_land.area = squares.size() / 2 * STRIDE * STRIDE
	_land._outline = LandOutline.new(ends)


## Whether it's dry enough at a spot to put something there by hand.
func _is_solid(spot: Point) -> bool:
	return _terrain.at(spot.x, spot.z) > 0.4 and not _land.deck_at(spot.x, spot.z)


func _place_things() -> void:
	var land := _land
	for deck in land.decks:
		if deck.kind != &'dock': continue
		land.racks.append(land.place(&'rack', deck.beside(deck.rotation, -0.6, 3.2), 0.4, deck.rotation - 0.75))
	# Whoever swam to the isle needs one to get back
	if _isle:
		var home := Exact.atan2(-_isle.x, -_isle.z)
		var out := _isle.radius
		while out > APART_INNER and not _is_solid(_isle.beside(home, out)): out -= 0.5
		land.racks.append(land.place(&'rack', _isle.beside(home, out), 0.4, home + 0.4))
	var props := land.props
	_add_camp(props)
	props.append_array(land.racks)
	_add_signs(props)
	_add_seats(props)
	_add_rails(props)
	_add_posts(props)
	for hangout in land.hangouts: _furnish(props, hangout)
	for spot in land.spots: _add_stands(props, spot)
	await _breathe(0.82)
	var shelters := await _place_shelters(_random_for(9), props)
	await _breathe(0.83)
	_level_around(shelters, props)
	props.append_array(shelters)
	if land.size == Land.HUB_SIZE and land.seed == Land.HUB_SEED:
		for table in Land.TABLES:
			props.append(land.place(
				&'table', Point.new().beside(table.turn, table.away), Land.TABLE_ROOM, table.turn + PI / 2, 1, table.game
			))
	await _breathe(0.85)
	await _scatter(_random_for(7), props)
	land._sort_props()


## Logs lie in the ground a little, or they'd roll away: by the lowest spot below them, for no end to be in the air.
func _place_log(at: Point, radius: float, rotation: float, scale: float) -> Prop:
	var log := _land.place(&'log', at, radius, rotation, scale)
	var below := log.y
	for along: float in [BEDDED_HALF, -BEDDED_HALF]:
		for aside: float in [BEDDED_SIDE, -BEDDED_SIDE]:
			# Their length is along x
			var spot := at.beside(rotation, aside * scale, along * scale)
			below = minf(below, _terrain.at(spot.x, spot.z))
	# From further up on a slope it still has to be too high to walk over
	var uphill := -INF
	for spot: Point in [
		at.beside(rotation, BEDDED_BEYOND), at.beside(rotation, -BEDDED_BEYOND),
		at.beside(rotation, 0, BEDDED_HALF + BEDDED_BEYOND), at.beside(rotation, 0, -BEDDED_HALF - BEDDED_BEYOND),
	]: uphill = maxf(uphill, _terrain.at(spot.x, spot.z))
	log.y = minf(log.y, maxf(maxf(log.y - BEDDED_MOST, uphill - BEDDED_LOW), below - BEDDED_SUNK))
	return log


func _add_camp(props: Array[Prop]) -> void:
	var land := _land
	var fire := Point.new()
	props.append(land.place(&'campfire', fire, 0.95, land.heading))
	for log in Land.LOGS:
		props.append(_place_log(
			fire.beside(land.heading, log.z, log.x), log.radius, land.heading + log.rotation, log.scale
		))
	for i in _tents.size(): props.append(land.place(&'tent', _tents[i], 2.4, _tent_turns[i]))
	# More logs around the fire, open towards the ways
	var seats: int = _plan.seats
	for i in seats:
		var turn := land.heading + ((i + 0.5) / seats) * TURN
		var at := fire.beside(turn, _plan.seats_away)
		if land.is_on_path(at.x, at.z, 1.2) or at.distance_to(land.spawn) < 3: continue
		props.append(_place_log(at, 0.75, turn + (0.1 if i % 2 else -0.08), 1.05))


## Logs to sit on where the ways end, with something to look at.
func _add_seats(props: Array[Prop]) -> void:
	for goal in _goals:
		var to := goal.to
		if to == &'dock' or _land.hangouts.any(func(one: Hangout) -> bool: return one.kind == to): continue
		# There's enough to see at the others
		var is_spot := _land.spots.any(func(one: Spot) -> bool: return one.kind == to)
		if is_spot and to != &'flowers' and to != &'birches': continue
		for side: float in [-1.0, 1.0]:
			var spot := goal.at.beside(goal.turn, 1.0 if to == &'beach' else 1.4, side * 1.5)
			if _is_solid(spot): props.append(_place_log(spot, 0.75, goal.turn + side * 0.22, 0.95))


func _add_rails(props: Array[Prop]) -> void:
	for deck in _land.decks:
		if deck.kind != &'bridge': continue
		for side: float in [-1.0, 1.0]:
			var at := deck.beside(deck.rotation, deck.length / 2, side * (deck.half - Deck.BRIDGE.thick))
			# Turned to have its length along x, as logs do
			props.append(Prop.make(&'rail', at.x, deck.top, at.z, deck.length / 2, deck.rotation - PI / 2))


## What docks stand on, on both sides.
func _add_posts(props: Array[Prop]) -> void:
	for dock in _land.decks:
		if dock.kind != &'dock': continue
		for along in dock.posts():
			for side: float in [-1.0, 1.0]:
				props.append(_land.place(
					&'post', dock.beside(dock.rotation, along, side * (dock.half + Deck.POSTS.aside)), Deck.POSTS.radius
				))


## The fire of a smaller camp, and what is around it.
func _furnish(props: Array[Prop], camp: Hangout) -> void:
	props.append(_land.place(&'campfire', camp, 0.95, camp.heading))
	for one: Dictionary in Hangout.furniture_of(camp.kind):
		var spot := camp.beside(camp.heading, one.z, one.x)
		var turn: float = camp.heading + one.rotation
		props.append(
			_place_log(spot, 0.75, turn, one.scale) if one.kind == &'log'
			else _land.place(one.kind, spot, 2.4, turn, one.scale)
		)


## What makes a place special, apart from what grows there.
func _add_stands(props: Array[Prop], spot: Spot) -> void:
	if Spot.STANDS.has(spot.kind):
		var stands: Dictionary = Spot.STANDS[spot.kind]
		props.append(_land.place(stands.kind, spot, stands.radius, spot.heading))
		return
	if spot.kind != &'stones' and spot.kind != &'spring': return
	# Open to where people come from
	var ring := Spot.STONES if spot.kind == &'stones' else Spot.SPRING_ROCKS
	for i: int in ring.count:
		var turn: float = spot.heading + ((i + 1) / float(ring.count + 1)) * TURN
		var at := spot.beside(turn, ring.away)
		if spot.kind == &'stones':
			props.append(_land.place(&'stone', at, ring.radius, turn, 1, i))
			continue
		var size: float = ring.sizes[i % ring.sizes.size()]
		props.append(_land.place(&'rock', at, 0.85 * size, turn * 3, size, i % RockShapes.COUNT))


## The same way with a spot for every metre.
static func _evenly(spots: Array[Point]) -> Array[Point]:
	var steps: Array[Point] = []
	var owed := 0.0
	for i in range(1, spots.size()):
		var from := spots[i - 1]
		var to := spots[i]
		var long := from.distance_to(to)
		while owed < long:
			steps.append(Point.new(from.x + ((to.x - from.x) * owed) / long, from.z + ((to.z - from.z) * owed) / long))
			owed += 1
		owed -= long
	return steps


## Those that are no more than `apart` from each other after so many metres.
static func _grouped(routes: Array[Route], after: int, apart: float) -> Array[Array]:
	var groups: Array[Array] = []
	for route in routes:
		if after >= route.steps.size(): continue
		var at := route.steps[after]
		var is_found := false
		for group in groups:
			for other: Route in group:
				if other.steps[after].distance_to(at) >= apart: continue
				is_found = true
				break
			if not is_found: continue
			group.append(route)
			break
		if is_found: continue
		var alone: Array[Route] = [route]
		groups.append(alone)
	return groups


## After how many metres the first one of some ways isn't where all the others are anymore, or where it ends.
static func _fork_of(group: Array[Route]) -> int:
	var steps := group[0].steps
	for i in steps.size():
		for k in range(1, group.size()):
			var other := group[k].steps
			var least := INF
			for j in range(maxi(0, i - 6), mini(other.size(), i + 7)): least = minf(least, other[j].distance_to(steps[i]))
			if least > SIGN_SPLIT: return i
	return steps.size()


## Where ways leave the camp, and where they fork.
func _add_signs(props: Array[Prop]) -> void:
	# Each way as a spot for every metre, from where it leaves the camp
	var routes: Array[Route] = []
	for way in _land.ways:
		var steps := _evenly(way.spots)
		for i in steps.size():
			if Exact.hypot(steps[i].x, steps[i].z) <= _plan.signs: continue
			routes.append(Route.new(way.to, steps.slice(i), steps.slice(0, i)))
			break
	var signs: Array[Prop] = []
	for near: Array[Route] in _grouped(routes, 0, SIGN_CLOSE):
		var groups := _grouped(near, 0, SIGN_APART)
		if groups.size() > 1:
			var x := 0.0
			var z := 0.0
			for group in groups:
				x += group[0].steps[0].x
				z += group[0].steps[0].z
			var middle := Point.new(x / groups.size(), z / groups.size())
			_fork(signs, groups, Point.new(), Exact.atan2(middle.x, middle.z), [middle])
			continue
		var steps := near[0].steps
		if steps.size() < 4: continue
		var turn := Exact.atan2(steps[3].x - steps[0].x, steps[3].z - steps[0].z)
		if _fork_of(near) > SIGN_NEXT:
			var branch := Branch.new()
			branch.way = &'ahead'
			branch.group = near
			_put_sign(signs, _beside_way([steps[0], steps[3]], turn), turn, [branch])
		if near.size() > 1: _follow(signs, near)
	props.append_array(signs)


## Puts up a sign at the first of some spots where it can stand, for those who walk in the direction of `turn`.
func _put_sign(signs: Array[Prop], spots: Array[Point], turn: float, branches: Array[Branch]) -> void:
	var at: Point = null
	for spot in spots:
		if not _is_solid(spot) or _land.is_on_path(spot.x, spot.z, 0.6): continue
		if _land.hangouts.any(func(one: Hangout) -> bool: return one.distance_to(spot) <= ROOM_WAY): continue
		if signs.any(func(one: Prop) -> bool: return one.distance_to(spot) <= SIGN_NEXT / 2.0): continue
		at = spot
		break
	if not at: return
	var is_near := true
	for branch in branches:
		for route in branch.group:
			if route.steps and at.distance_to(route.steps[-1]) >= SIGN_SIGHT: is_near = false
	if is_near: return
	var sign := _land.place(&'sign', at, 0.35, turn)
	for branch in branches:
		var lengths := PackedFloat64Array()
		for route in branch.group: lengths.append(route.steps.size())
		var names: Array[String] = []
		for i in _order(lengths):
			var name: String = Way.GOAL_NAMES[branch.group[i].to]
			if names.has(name): continue
			names.append(name)
			sign.boards.append(Prop.Board.new(name, branch.way))
	signs.append(sign)


func _beside_way(spots: Array[Point], turn: float) -> Array[Point]:
	var found: Array[Point] = []
	for spot in spots:
		# Away from others, or it would seem to be about those
		var left := spot.beside(turn, 0, SIGN_ASIDE)
		var right := spot.beside(turn, 0, -SIGN_ASIDE)
		var sides: Array[Point] = [left, right]
		if _room_beside(spot, right) > _room_beside(spot, left): sides.reverse()
		found.append_array(sides)
	return found


func _room_beside(spot: Point, at: Point) -> float:
	var further := at.beside(Exact.atan2(at.x - spot.x, at.z - spot.z), SIGN_ASIDE)
	return _land.path_distance(further.x, further.z)


## Tells ways apart that go on from a spot, for those who get there in the direction of `turn`.
func _fork(signs: Array[Prop], groups: Array[Array], from: Point, turn: float, beforehand: Array[Point]) -> void:
	var unsorted: Array[Branch] = []
	var order := PackedFloat64Array()
	for group: Array[Route] in groups:
		var steps := group[0].steps
		var ahead := steps[FORK_AHEAD] if steps.size() > FORK_AHEAD else from
		var away := Exact.atan2(ahead.x - from.x, ahead.z - from.z) - turn
		var branch := Branch.new()
		branch.group = group
		branch.turned = Exact.atan2(Exact.sin(away), Exact.cos(away))
		unsorted.append(branch)
		order.append(-branch.turned)
	var branches: Array[Branch] = []
	for i in _order(order): branches.append(unsorted[i])
	if branches.size() == 2:
		var left := branches[0].group[0].steps
		var right := branches[1].group[0].steps
		var spots: Array[Point] = []
		for after in SIGN_BETWEEN:
			if after >= left.size() or after >= right.size(): continue
			spots.append(Point.new((left[after].x + right[after].x) / 2, (left[after].z + right[after].z) / 2))
		spots.append_array(_beside_way(beforehand, turn))
		branches[0].way = &'left'
		branches[1].way = &'right'
		_put_sign(signs, spots, turn, branches)
	elif branches.size() > 2:
		for branch in branches:
			branch.way = &'ahead' if absf(branch.turned) < FORK_STRAIGHT else (&'left' if branch.turned > 0 else &'right')
		_put_sign(signs, _beside_way(beforehand, turn), turn, branches)
	for branch in branches:
		if branch.group.size() < 2: continue
		# From where they were told apart
		var onwards: Array[Route] = []
		for route in branch.group: onwards.append(route.onwards(FORK_AHEAD))
		_follow(signs, onwards)


## Along ways that begin as one, to where they fork.
func _follow(signs: Array[Prop], group: Array[Route]) -> void:
	var first := group[0]
	var at := _fork_of(group)
	if at >= first.steps.size(): return
	var spot := first.steps[at]
	var past := first.onwards(at).past
	var from := past[-FORK_BACK] if past.size() >= FORK_BACK else Point.new()
	# Those that end here have nothing more to be told about
	var rest: Array[Route] = []
	for route in group: rest.append(route.onwards(at))
	var turn := Exact.atan2(spot.x - from.x, spot.z - from.z)
	var beforehand: Array[Point] = []
	for back in SIGN_BEFORE: if past.size() >= back + 1: beforehand.append(past[-1 - back])
	_fork(signs, _grouped(rest, FORK_AHEAD, SIGN_APART), spot, turn, beforehand)


## Roofs to wait under until the rain is over: by the fire, and where the ways lead.
func _place_shelters(random: LandRandom, taken: Array[Prop]) -> Array[Prop]:
	var land := _land
	var placed: Array[Prop] = []
	# What stands around the fire, with all that is only there in winter, and how much room it needs
	var kept: Array[Taken] = _tents.duplicate()
	kept.append(Taken.new(land.winter.tree.x, land.winter.tree.z, 1.2))
	kept.append(Taken.new(land.winter.snowman.x, land.winter.snowman.z, TAKES_SMALL))
	for cane in land.winter.canes: kept.append(Taken.new(cane.x, cane.z, TAKES_SMALL))
	for prop in taken: kept.append(Taken.new(prop.x, prop.z, minf(2.4, prop.radius)))
	var fire := land.fires[0]
	var edge := land.clearing + 0.6
	# Beside the fire rather than in front of the tents
	_put_shelter(random, placed, kept, fire, edge, land.heading + PI / 2, ROOFS_AT_FIRE)
	await _breathe(0.82)
	if _plan.fire_roofs > 1: _put_shelter(random, placed, kept, fire, edge, land.heading - PI / 2, ROOFS_AT_FIRE)
	for goal in _goals:
		if not ROOFS_BY.has(goal.to): continue
		var roofs: Array[int] = []
		roofs.assign(ROOFS_BY[goal.to])
		var camp: Hangout = null
		for one in land.hangouts:
			if one.kind != goal.to: continue
			camp = one
			break
		await _breathe(0.82)
		if camp: _put_shelter(random, placed, kept, camp, camp.clearing + 0.4, camp.heading + PI / 2, roofs)
		else: _put_shelter(random, placed, kept, goal.at, ROOF_NEAR, goal.turn + PI / 2, roofs)
	return placed


func _put_shelter(
	random: LandRandom, placed: Array[Prop], kept: Array[Taken], at: Point, near: float, turn: float, kinds: Array[int]
) -> void:
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	for one in placed: counts[one.shape] += 1
	# There are enough of them on a big island with one of each
	var is_unique: bool = _plan.unique_roofs
	var wanted: Array[int] = []
	for kind in kinds: if not is_unique or counts[kind] == 0: wanted.append(kind)
	if wanted.is_empty(): return
	# Those that aren't there yet come first
	var mixed := PackedFloat64Array()
	for kind in wanted: mixed.append(random.next())
	var pick := -1
	for i in _order(mixed): if pick < 0 or counts[wanted[i]] < counts[pick]: pick = wanted[i]
	# The small one fits in more places
	if _try_shelter(placed, kept, at, near, turn, pick, ROOF_FURTHER): return
	if not (is_unique and counts[HUT] > 0): _try_shelter(placed, kept, at, near, turn, HUT, ROOF_MOST)


func _try_shelter(
	placed: Array[Prop], kept: Array[Taken], at: Point, near: float, turn: float, kind: int, further: float
) -> bool:
	var land := _land
	var is_fire := at == land.fires[0]
	var ground: Dictionary = Shelters.KINDS[kind].ground
	var size := maxf(ground.x, ground.z) + 0.6
	var wider := size - 2.4
	var steps := ROOF_STEPS if is_fire else 24
	var best: Prop = null
	var nicest := -INF
	var away := near + wider
	while away <= near + further:
		for i in steps:
			# To both sides of where it's best to look first
			var spot := at.beside(turn + (ceilf(i / 2.0) * (1 if i % 2 else -1) * TURN) / steps, away)
			if land.path_distance(spot.x, spot.z) < ROOF_WAY + wider: continue
			if placed.any(func(other: Prop) -> bool: return other.distance_to(spot) < ROOF_APART): continue
			if _beach.crossings.any(func(one: Point) -> bool: return one.distance_to(spot) < ROOF_BRIDGE): continue
			if land.spawn.distance_to(spot) < size + 0.5: continue
			var is_free := true
			for one in kept:
				if one.distance_to(spot) < one.radius + ROOF_THINGS + wider:
					is_free = false
					break
			if not is_free: continue
			# Anywhere else the first one will do
			var nice := _look_of(placed, spot) if is_fire else INF
			if nice <= nicest: continue
			# Open to where everyone is
			var rotation := Exact.atan2(at.x - spot.x, at.z - spot.z)
			var y := _level_at(spot, rotation, ground)
			if is_inf(y): continue
			best = Prop.make(&'shelter', spot.x, y, spot.z, size, rotation, 1, kind)
			nicest = nice
			if not is_fire: break
		if best and not is_fire: break
		away += 0.5
	if best: placed.append(best)
	return best != null


## By the fire it's in the middle of a gap between ways and tents, close to everyone, and not behind the tents.
func _look_of(placed: Array[Prop], spot: Point) -> float:
	var gap := _land.path_distance(spot.x, spot.z)
	for tent in _tents: gap = minf(gap, tent.distance_to(spot) - tent.radius)
	for other in placed: gap = minf(gap, other.distance_to(spot) - other.radius)
	var far := Exact.hypot(spot.x, spot.z)
	var heading := _land.heading
	var is_behind := (spot.x * Exact.sin(heading) + spot.z * Exact.cos(heading)) / far < ROOF_BEHIND
	return minf(gap, ROOF_GAP) - far - (ROOF_MOST if is_behind else 0.0)


## How high the ground is for a roof, or INF where it's too uneven or too wet for one.
func _level_at(spot: Point, rotation: float, ground: Dictionary) -> float:
	var lowest := INF
	var highest := -INF
	for along: float in [-1.0, 0.0, 1.0]:
		for across: float in [-1.0, 0.0, 1.0]:
			var at := spot.beside(rotation, along * ground.z, across * ground.x)
			var height := _terrain.at(at.x, at.z)
			lowest = minf(lowest, height)
			highest = maxf(highest, height)
			if lowest < ROOF_LOW or highest - lowest > ROOF_LEVEL or _land.deck_at(at.x, at.z): return INF
	return highest


## Evens out the ground around shelters. What stands close by goes up or down along with it.
func _level_around(shelters: Array[Prop], others: Array[Prop]) -> void:
	var close: Array[Prop] = []
	var before := PackedFloat64Array()
	for other in others:
		for shelter in shelters:
			if other.distance_to(shelter) > ROOF_APART / 2: continue
			close.append(other)
			before.append(_terrain.at(other.x, other.z))
			break
	_terrain.level_around(shelters)
	for i in close.size(): close[i].y += _terrain.at(close[i].x, close[i].z) - before[i]


## Trees and rocks, for which everything that's in their way is sorted into squares.
class Growing:
	extends RefCounted
	const NEARBY := Land.NEARBY
	var props: Array[Prop]
	var random: LandRandom
	var rocks := 0
	var from: int
	var count: int
	## What's in each square: x, z, how far its branches reach, how wide its trunk is, and whether it's a rock.
	var placed: Array[PackedFloat64Array] = []
	## What's close to each square: x, z and how much room it needs.
	var taken: Array[PackedFloat64Array] = []

	func _init(half: float, its_props: Array[Prop], its_random: LandRandom) -> void:
		props = its_props
		random = its_random
		from = int(half) / NEARBY + 4
		count = from * 2 + 1
		placed.resize(count * count)
		taken.resize(count * count)
		for prop in props:
			for row in range(floori((prop.z - ROOM_MOST) / NEARBY), floori((prop.z + ROOM_MOST) / NEARBY) + 1):
				for column in range(floori((prop.x - ROOM_MOST) / NEARBY), floori((prop.x + ROOM_MOST) / NEARBY) + 1):
					taken[(row + from) * count + column + from].append_array([prop.x, prop.z, minf(2.4, prop.radius)])


var _growing: Growing
var _level_from: float


func _scatter(random: LandRandom, props: Array[Prop]) -> void:
	var land := _land
	_growing = Growing.new(_half, props, random)
	_level_from = _plan.level[0] + 1.5
	for wood in land.spots:
		if wood.kind != &'birches': continue
		var left := floori(Spot.BIRCHES.per * (Spot.BIRCHES.reach * Spot.BIRCHES.reach) * PI + 0.5)
		for attempt in left * 40:
			if left <= 0: break
			# Fewer and smaller ones further out
			var turn := random.next() * TURN
			var out := random.next()
			var at := wood.beside(turn, out * Spot.BIRCHES.reach)
			if _grow(&'birch', at.x, at.z, random.between(0.8, 1.25), 1, 1 - (1 - BIRCH_AT_EDGE) * out * out): left -= 1
	# Oaks out in the open, pines close together and lower towards the edge of the woods
	var squares := land._squares
	var count := squares.size() / 2
	var left := floori(DENSITY_OAK * land.area / 100 + 0.5)
	for attempt in left * 60:
		if left <= 0: break
		var i := int(random.next() * count) * 2
		var x := squares[i] + random.next() * STRIDE
		var z := squares[i + 1] + random.next() * STRIDE
		if land.woods(x, z) < 0.4 and _grow(&'oak', x, z, random.between(0.85, 1.4), 1.2): left -= 1
	left = floori(DENSITY_PINE * land.area / 100 + 0.5)
	var all := left
	var shift_x := land._shift.x
	var shift_z := land._shift.z
	var least := land._woods_from - 0.35
	var full := land._woods_from + 0.45
	for attempt in left * 60:
		if left <= 0: break
		if attempt & 255 == 0: await _breathe(1 - 0.13 * left / all)
		var i := int(random.next() * count) * 2
		var x := squares[i] + random.next() * STRIDE
		var z := squares[i + 1] + random.next() * STRIDE
		# Godot's own sine is quicker, and only for those that it could be wrong about it has to be exact
		var px := x + shift_x
		var pz := z + shift_z
		var depth := smoothstep(
			least, full, sin(px * 0.19 + sin(pz * 0.11 + 1) * 1.6) + sin(pz * 0.17 + sin(px * 0.14) * 1.5 + 2)
		)
		var luck := random.next()
		if luck > depth * depth + CLOSE_CALL: continue
		depth = land.woods(x, z)
		if luck > depth * depth: continue
		var grown := PINE_AT_EDGE + (1 - PINE_AT_EDGE) * smoothstep(0.2, 0.95, depth)
		if _grow(&'pine', x, z, random.between(0.6, 0.95) + depth * 0.4, 1, grown): left -= 1
	# Rocks lie together, a big one with smaller ones around it
	left = floori(DENSITY_ROCK * land.area / 100 + 0.5)
	for attempt in left * 60:
		if left <= 0: break
		var i := int(random.next() * count) * 2
		var x := squares[i] + random.next() * STRIDE
		var z := squares[i + 1] + random.next() * STRIDE
		if not _grow(&'rock', x, z, random.between(0.95, 1.4), 0.1): continue
		for more in int(random.between(0, 3)):
			var at := Point.new(x, z).beside(random.next() * TURN, 2.1)
			_grow(&'rock', at.x, at.z, random.between(0.45, 0.75), 0.1)
		left -= 1
	# Young trees come up last, wherever there's still room: pines around the woods and a few of them inside, oaks in the open
	for kind: StringName in YOUNG:
		left = floori((DENSITY_YOUNG_PINE if kind == &'pine' else DENSITY_YOUNG_OAK) * land.area / 100 + 0.5)
		for attempt in left * 60:
			if left <= 0: break
			if attempt & 255 == 0: await _breathe(1)
			var i := int(random.next() * count) * 2
			var x := squares[i] + random.next() * STRIDE
			var z := squares[i + 1] + random.next() * STRIDE
			var depth := land.woods(x, z)
			if kind == &'pine':
				if random.next() >= maxf(4 * depth * (1 - depth), depth * YOUNG_IN_WOODS): continue
			elif depth >= 0.4:
				continue
			var size := random.between(YOUNG[kind][0], YOUNG[kind][1])
			if _grow(kind, x, z, size + YOUNG_ROOM, 1, size / (size + YOUNG_ROOM)): left -= 1


## How wide a trunk is, in metres. The branches of a small pine are too low to walk below.
func _trunk_of(kind: StringName, size: float) -> float:
	return size * (0.9 - 0.45 * smoothstep(0.6, 0.95, size) if kind == &'pine' else 0.45)


## Has a tree or a rock grow at a spot, if there's room for its `size` and the ground is at least `lowest`. It got as big as
## `grown` of that.
func _grow(kind: StringName, x: float, z: float, size: float, lowest: float, grown := 1.0) -> bool:
	var land := _land
	var is_rock := kind == &'rock'
	var radius := (0.85 if is_rock else 0.45) * size
	if sqrt(x * x + z * z) < _level_from: return false
	# Branches may touch, but not grow through each other
	var growing := _growing
	var column := floori(x / Land.NEARBY) + growing.from
	var row := floori(z / Land.NEARBY) + growing.from
	var count := growing.count
	var branches: float = BRANCHES[kind] * size
	for other_row in range(row - 2, row + 3):
		for other in range(other_row * count + column - 2, other_row * count + column + 3):
			var close := growing.placed[other]
			for k in range(0, close.size(), 5):
				var dx := close[k] - x
				var dz := close[k + 1] - z
				var room := radius + close[k + 3] + 0.2 if is_rock or close[k + 4] else branches + close[k + 2]
				if sqrt(dx * dx + dz * dz) < room: return false
	var taken := growing.taken[row * count + column]
	for k in range(0, taken.size(), 3):
		var dx := taken[k] - x
		var dz := taken[k + 1] - z
		if sqrt(dx * dx + dz * dz) < taken[k + 2] + radius + 1.4: return false
	if land.hangouts and land.camp_distance(x, z) < 1.8: return false
	for spot in land.spots:
		var away := Exact.hypot(spot.x - x, spot.z - z)
		if away < Spot.PLACES[spot.kind].keep + radius: return false
		# Birches keep to themselves
		if spot.kind == &'birches' and kind != &'birch' and not is_rock and away < Spot.BIRCHES.apart: return false
	for crossing in _beach.crossings: if Exact.hypot(crossing.x - x, crossing.z - z) < 7: return false
	if land._paths.is_within(x, z, 1.8): return false
	if _beach.on_strand(x, z) > STRAND_BARE: return false
	var y := _terrain.at(x, z)
	if y < lowest: return false
	var prop := Prop.new(x, z)
	prop.kind = kind
	prop.y = y
	prop.rotation = growing.random.next() * TURN
	prop.scale = size * grown
	prop.radius = radius if is_rock else _trunk_of(kind, prop.scale)
	if is_rock:
		# One after the other, for no two next to each other to be the same
		prop.shape = growing.rocks % RockShapes.COUNT
		growing.rocks += 1
	growing.props.append(prop)
	growing.placed[row * count + column].append_array([x, z, branches, radius, 1.0 if is_rock else 0.0])
	return true
