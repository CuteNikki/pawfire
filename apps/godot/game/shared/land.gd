class_name Land
extends RefCounted
## Islands as plain numbers, made out of a seed: the client builds its models from this and walks on it, and the server
## checks positions against it. One unit is one metre, y is up, and the sea is at y = 0. The campfire is always in the
## middle.
##
## `Land.new(size, seed)` makes one at once. `await Land.grown(size, seed)` does it over many frames, for a loading screen.

## How big an island can be. The one where everyone meets is a huge one.
const ISLAND_SIZES: Array[StringName] = [&'small', &'medium', &'large', &'huge']
## How many different islands there are of each size.
const LAND_SEEDS := 1 << 32
## Everyone's island, the only one with tables to play at.
const HUB_SIZE := &'huge'
const HUB_SEED := 153
## Half the width of the square that holds the largest islands.
const WIDEST := 152.0

## How deep players can wade: up to their chin. Further out it goes down steeply.
const WADE_DEPTH := 0.62
## Fish need water this deep, in metres.
const FISH_DEPTH := 0.4
## Below this nobody sees whether the ground is bare, in metres.
const IN_SIGHT := -0.3
## Above this there's snow on the ground, and further than this above that nobody reaches it, in metres.
const SNOW := { from = 0.23, reach = 0.12 }
## The seabed stops here.
const SEABED := -4.0
## Nobody gets further out from the island than this, in metres, whose bays all count as a part of it.
const SEA_REACH := 40.0
## Whoever goes along the edge of that stays so far within it, in metres: where they are is sent with less precision.
const JUST_WITHIN := 0.01
## How wide the squares are that an island is made of, in metres. The ground is drawn in the same ones.
const CELL := 0.5
## How wide the squares are that ways are looked for in, and land is counted in, in metres.
const STRIDE := 2


## What makes islands of one size different from others.
##
## `area` is how much land there is, in square metres, `core` the round piece of land the camp is on, `arms` how many arms of
## land it has, `level` the level ground around the fire: all of it up to there, and nothing of it from there on. `river` is
## how far from the fire it is at least, and how far where it comes closest. `harbor` is whether one of the docks is a big
## one, if there's a place for that. `clearing` is how far the bare ground around the fire reaches, `wider` how much further
## apart everything stands at the camp than usual, `spawn` how far from the fire players start, `signs` the same for the
## signs, where ways leave the camp. `seats` are more logs around the fire, and how far away. `hangouts` are its smaller
## camps, `spots` how many places there are to find besides those, `fire_roofs` how many roofs there are by the fire at most,
## and `unique_roofs` whether there's only one of each kind on the whole island.
const PLANS := {
	&'small': {
		half = 104.0, area = 7500.0, core = 21.0, arms = [2.0, 3.0], level = [10.0, 18.0], river = [18.5, 25.0],
		hills = [2.0, 4.0], docks = 1, harbor = false, bridges = 1, clearing = 6.6, wider = 1.0, spawn = 5.0, signs = 9.5,
		seats = 0, seats_away = 0.0, hangouts = [], spots = 1, fire_roofs = 1, unique_roofs = false,
	},
	&'medium': {
		half = 120.0, area = 12500.0, core = 23.0, arms = [2.0, 4.0], level = [10.0, 19.0], river = [18.5, 27.0],
		hills = [4.0, 7.0], docks = 1, harbor = false, bridges = 2, clearing = 6.6, wider = 1.0, spawn = 5.0, signs = 9.5,
		seats = 0, seats_away = 0.0, hangouts = [], spots = 2, fire_roofs = 1, unique_roofs = false,
	},
	&'large': {
		half = 136.0, area = 18500.0, core = 28.0, arms = [3.0, 4.0], level = [14.5, 24.5], river = [25.0, 34.5],
		hills = [5.0, 8.0], docks = 2, harbor = true, bridges = 2, clearing = 9.2, wider = 1.35, spawn = 7.0, signs = 12.0,
		seats = 7, seats_away = 6.0, hangouts = [&'lookout', &'cove', &'grove'], spots = 3, fire_roofs = 1,
		unique_roofs = true,
	},
	&'huge': {
		half = 152.0, area = 25000.0, core = 33.0, arms = [3.0, 5.0], level = [19.0, 30.0], river = [32.0, 42.0],
		hills = [6.0, 10.0], docks = 3, harbor = true, bridges = 3, clearing = 12.5, wider = 1.75, spawn = 9.0, signs = 15.0,
		seats = 9, seats_away = 6.6, hangouts = [&'lookout', &'cove', &'grove', &'meadow'], spots = 5, fire_roofs = 2,
		unique_roofs = true,
	},
}

## Where things stand at a camp, as seen from the fire when looking along the path to the dock, which is +z.
const TENTS: Array[Dictionary] = [
	{ x = -6.8, z = -5.4, rotation = 0.9 },
	{ x = 6.6, z = -5.8, rotation = -0.85 },
]
const LOGS: Array[Dictionary] = [
	{ x = -3.1, z = 0.35, radius = 0.75, rotation = PI / 2 + 0.16, scale = 1.0 },
	{ x = 3.0, z = 0.75, radius = 0.7, rotation = PI / 2 - 0.24, scale = 0.92 },
	{ x = 0.2, z = -3.2, radius = 0.82, rotation = 0.08, scale = 1.1 },
]
const SNOWMAN: Array[float] = [-4.9, 2.7]
const TREE: Array[float] = [0.15, -7.0]
const CANES: Array[Array] = [[-6.7, -0.3], [-4.7, 5.0], [4.7, 5.0], [6.7, -0.2]]
## Where people play games around the fire of everyone's island: how far around it, how far away, and which of `BoardGames.GAMES`
## is on it at first. The same as `TableRules.TABLES`.
const TABLES: Array[Dictionary] = [
	{ turn = -0.66, away = 9.6, game = 3 },
	{ turn = 0.7, away = 9.6, game = 2 },
	{ turn = 2.45, away = 9.6, game = 1 },
	{ turn = -2.05, away = 9.6, game = 0 },
]
## How much room one needs all around, in metres.
const TABLE_ROOM := 1.4

## How many more hills there are than usual, how high all but the first one are, and how high that one is, in metres.
const HILLY := {
	&'few': { times = 0.2, height = [1.0, 2.2], first = [5.2, 6.4] },
	&'some': { times = 1.0, height = [1.4, 4.6], first = [5.2, 7.6] },
	&'many': { times = 1.7, height = [2.4, 5.6], first = [7.0, 8.6] },
}
## Moves where the woods begin: more of the island is one, or less of it.
const WOODED := { &'few': 0.6, &'some': 0.0, &'many': -0.55 }

## How far outside of `SEA_REACH` the buoys float, in metres.
const BUOYS := 0.7
## How wide the squares are that things are sorted into, to find those close to a spot.
const NEARBY := 4

## How many milliseconds of a frame go into growing one.
const WORKS := 8.0

## What the island looks like as a whole.
class Character:
	extends RefCounted
	## 'arms', 'long', 'bay' or 'round'
	var shape: StringName
	## 'few', 'some' or 'many'
	var woods: StringName
	var hills: StringName


## Where the snowman, the tree and the candy canes stand when it's time for them.
class Winter:
	extends RefCounted
	var snowman: Point
	var tree: Point
	var canes: Array[Point] = []


var size: StringName
var seed: int
## Half the width of the square that holds the whole island and its shallows.
var half: float
var spawn: Point
## Which way the camp looks: along the path to the dock.
var heading: float
## Null on the few islands without one.
var river: River
var decks: Array[Deck] = []
var ways: Array[Way] = []
## Where the floaties hang, one by each dock, and one on the isle.
var racks: Array[Prop] = []
## Smaller places to be, each with a fire.
var hangouts: Array[Hangout] = []
## Places that are something special.
var spots: Array[Spot] = []
## The hot springs among them, and how high their water is.
var springs: Array[Spring] = []
var character: Character
## All campfires there are, the one in the middle first.
var fires: Array[Point] = []
## Everything that always stands there.
var props: Array[Prop] = []
var winter: Winter
## How far around the fire in the middle nothing grows, in metres.
var clearing: float
## How much land there is, in square metres.
var area: float

var _plan: Dictionary
var _coast: LandCoast
var _beach: LandBeach
var _terrain: LandTerrain
var _paths: LandPaths
var _bare: LandBare
var _outline: LandOutline
## Moves the pattern of woods and meadows.
var _shift: Point
var _woods_from: float
## Squares of `STRIDE` with land in them, for finding spots on it: their corners as x and z.
var _squares := PackedInt32Array()
## What's close to each square of `NEARBY`, and a 1 for those with a dock or a bridge.
var _nearby: Array[Array] = []
var _is_planked: PackedByteArray
var _cells: int
var _cells_from: int
## How many rows of squares of `LandCoast.BLOCK` have all of their corners.
var _painted := 0
## A 1 for each square of `STRIDE` on land that people get to the camp from. Empty until someone asks.
var _home := PackedByteArray()


func _init(its_size: StringName, its_seed: int, now := true) -> void:
	size = its_size
	seed = its_seed
	_plan = PLANS[size]
	half = _plan.half
	clearing = _plan.clearing
	_cells_from = int(half) / NEARBY + 4
	_cells = _cells_from * 2 + 1
	if now: LandMaker.new(self).make()


## The same as `Land.new`, but in another thread, or, where there are none, with a break whenever a frame has worked on it for
## `most` milliseconds. `progress` gets numbers from 0 to 1.
static func grown(its_size: StringName, its_seed: int, progress := Callable(), most := WORKS) -> Land:
	var land := Land.new(its_size, its_seed, false)
	var maker := LandMaker.new(land)
	if Aside.is_there():
		await Aside.run(maker.make, func() -> void: if progress.is_valid(): progress.call(maker.there))
		return land
	maker.progress = progress
	maker.most = int(most * 1000)
	await maker.make()
	return land


## The same for one that's in a file already, as everyone's camp is. Those take no time at all.
static func found(its_size: StringName, its_seed: int, progress := Callable(), most := WORKS) -> Land:
	var land := LandFile.read(its_size, its_seed)
	return land if land else await grown(its_size, its_seed, progress, most)


static func is_land_seed(value: Variant) -> bool:
	return (value is int or (value is float and value == floorf(value))) and value >= 0 and value < LAND_SEEDS


## How many metres a spot is from the coast, below 0 on land. It's only about right far away from it.
func coast_distance(x: float, z: float) -> float:
	return _coast.at(x, z)


## Height of the ground as if the beach went on evenly into the sea.
func beach_height(x: float, z: float) -> float:
	return _beach.at(x, z)


## Height of the ground, without docks and bridges.
func terrain_height(x: float, z: float) -> float:
	return _terrain.at(x, z)


## Adds how high the ground is on a straight way of so many steps, after those from one to another.
func add_heights(heights: PackedFloat32Array, from: Vector3, to: Vector3, steps: int, first: int, last: int) -> void:
	_terrain.add_along(heights, from, to, steps, first, last)


## Whether a straight way of so many steps, without its two ends, stays above the ground and the water: `least` metres at its ends,
## and up to `most` further from those, by `grows` for all of the way.
func is_way_above(from: Vector3, to: Vector3, steps: int, least: float, grows: float, most: float) -> bool:
	return _terrain.is_below(from, to, steps, least, grows, most)


## Heights of all corners of the squares the ground is made of, row by row from -half, -half, `side()` in each. Each square
## is two triangles, cut from its corner at +x to the one at +z.
func terrain_corners() -> PackedFloat32Array:
	while _painted < _rows(): _paint_row()
	return _terrain.values


## A picture of `bare_distance`, with every other corner in both directions. It's only for looking at: 3 wherever it's more than
## that, and in the sea.
func bare_corners() -> PackedFloat32Array:
	while _painted < _rows(): _paint_row()
	return _bare.picture


## Works out the corners in some more rows of squares.
func _paint_row() -> void:
	_terrain.finish_row(_painted)
	_bare.paint_row(_painted, _terrain.values, IN_SIGHT)
	_painted += 1


func _rows() -> int:
	return _coast._blocks


## How many corners there are in a row.
func side() -> int:
	return _terrain.side


## Whether there may be planks at a spot.
func is_by_planks(x: float, z: float) -> bool:
	var column := floori(x / NEARBY) + _cells_from
	var row := floori(z / NEARBY) + _cells_from
	return column >= 0 and row >= 0 and column < _cells and row < _cells and _is_planked[row * _cells + column] == 1


## The dock or bridge at a spot, or null.
func deck_at(x: float, z: float) -> Deck:
	if not is_by_planks(x, z): return null
	for deck in decks: if deck.top_at(x, z) > -INF: return deck
	return null


## Height a player stands at whose feet can get up to `y`: on a dock or a bridge that isn't higher up, or the ground.
func floor_height(x: float, z: float, y := INF) -> float:
	var height := _terrain.at(x, z)
	if not is_by_planks(x, z): return height
	for deck in decks:
		var top := deck.top_at(x, z)
		if top <= y and top > height: height = top
	return height


## Whether the sea is too deep to stand in at a spot, for someone whose feet can get up to `y`.
func is_deep(x: float, z: float, y := INF) -> bool:
	return floor_height(x, z, y) < -WADE_DEPTH


## How many metres a spot is out at sea, with every bay being a part of the island.
func out_at_sea(x: float, z: float) -> float:
	return _outline.distance_to(x, z)


## Whether a spot is further out than anyone gets.
func is_too_far(x: float, z: float) -> bool:
	return _outline.is_beyond(x, z, SEA_REACH)


## Where someone goes on who would get right to that edge or beyond it: the closest spot just within it. Everyone else goes where they want.
func within_reach(x: float, z: float) -> Point:
	return _outline.brought_in(x, z, SEA_REACH - JUST_WITHIN) if _outline.is_beyond(x, z, SEA_REACH - JUST_WITHIN) else null


## Metres to the edge of the closest way, below 0 on it.
func path_distance(x: float, z: float) -> float:
	return _paths.at(x, z)


## Whether a spot is on a way, which is kept free.
func is_on_path(x: float, z: float, margin := 0.0) -> bool:
	return _paths.is_within(x, z, margin)


## Metres to the bare ground of the ways and the camps, below 0 on it. It has uneven edges, unlike what is kept free.
func bare_distance(x: float, z: float) -> float:
	return _bare.at(x, z)


## How much a spot belongs to the beach that a way leads to, from 0 to 1.
func on_strand(x: float, z: float) -> float:
	return _beach.on_strand(x, z)


## Metres to where nothing grows around the closest fire, below 0 there.
func camp_distance(x: float, z: float) -> float:
	var least := sqrt(x * x + z * z) - clearing
	for one in hangouts: least = minf(least, Exact.hypot(x - one.x, z - one.z) - one.clearing)
	return least


## How far below the water of a hot spring something is, in metres, or 0 if it isn't in one.
func in_spring(x: float, y: float, z: float) -> float:
	for spring in springs:
		if Exact.hypot(x - spring.x, z - spring.z) < Spot.SPRING.radius + Spot.SPRING.shore: return maxf(0, spring.water - y)
	return 0.0


## Whether there's snow at someone's feet. It lies above the wet part of the beach.
func has_snow(season: String, at: Vector3) -> bool:
	if Season.nature_of(season) != 'winter': return false
	var ground := _terrain.at(at.x, at.z)
	return ground > SNOW.from and absf(at.y - ground) < SNOW.reach and in_spring(at.x, at.y, at.z) == 0


## Whether there are fish where a line lands in the water.
func has_fish(x: float, z: float) -> bool:
	return _terrain.at(x, z) < -FISH_DEPTH and not deck_at(x, z)


## The closest campfire: one of `fires`.
func fire_near(x: float, z: float) -> Point:
	var closest: Point = null
	var least := INF
	for fire in fires:
		var dx := x - fire.x
		var dz := z - fire.z
		var away := dx * dx + dz * dz
		if away < least:
			least = away
			closest = fire
	return closest


## How deep in the woods a spot is: 1 among the trees, 0 out in a clearing.
func woods(x: float, z: float) -> float:
	x += _shift.x
	z += _shift.z
	var wave := Exact.sin(x * 0.19 + Exact.sin(z * 0.11 + 1) * 1.6) + Exact.sin(z * 0.17 + Exact.sin(x * 0.14) * 1.5 + 2)
	return smoothstep(_woods_from - 0.35, _woods_from + 0.45, wave)


## Any spot on land, or just beside it. `random` returns a number from 0 to 1, as `randf` and `LandRandom.next` do.
func anywhere(random: Callable) -> Point:
	var i := int(random.call() * (_squares.size() / 2)) * 2
	var x: float = _squares[i] + random.call() * STRIDE
	return Point.new(x, _squares[i + 1] + random.call() * STRIDE)


## What stands so close to a spot that players could touch it.
func near(x: float, z: float) -> Array[Prop]:
	var column := floori(x / NEARBY) + _cells_from
	var row := floori(z / NEARBY) + _cells_from
	if column < 0 or row < 0 or column >= _cells or row >= _cells: return NOTHING
	return _nearby[row * _cells + column]


const NOTHING: Array[Prop] = []


## Whether something stands, or the sea is too deep, at a spot.
func is_blocked(x: float, z: float) -> bool:
	if is_deep(x, z): return true
	for prop in near(x, z):
		if prop.kind != &'rail' and Exact.hypot(x - prop.x, z - prop.z) < prop.radius: return true
	return false


## The closest dry and free spot on the beach for someone out at sea, from where they get to the camp.
func shore_near(x: float, z: float) -> Point:
	var from := Point.new(x, z)
	var distance := 0.0
	while distance < half * 2:
		var count := maxi(1, ceili(distance * 5))
		for i in count:
			var spot := from.beside((i / float(count)) * PI * 2, distance)
			if _terrain.at(spot.x, spot.z) < 0.35 or deck_at(spot.x, spot.z): continue
			if not is_blocked(spot.x, spot.z) and is_home(spot): return spot
		distance += 0.5
	return spawn


## Whether someone gets from there to the camp without swimming.
func is_home(spot: Point) -> bool:
	if _home.is_empty(): _find_home()
	return _home[Trails.index_in(half, spot.x, spot.z)] == 1


func _find_home() -> void:
	var count := Trails.side_of(half)
	_home.resize(count * count)
	var known := PackedByteArray()
	known.resize(count * count)
	var middle := Trails.index_in(half, 0, 0)
	_home[middle] = 1
	known[middle] = 1
	var left := PackedInt32Array([middle])
	while left:
		var i := left[-1]
		left.resize(left.size() - 1)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var column := i % count + dx
				var row := i / count + dz
				if column < 0 or row < 0 or column >= count or row >= count: continue
				var next := row * count + column
				if known[next]: continue
				known[next] = 1
				if is_deep(column * STRIDE - half, row * STRIDE - half): continue
				_home[next] = 1
				left.append(next)


## Where buoys float, `every` so many metres, a little further out than anyone gets.
func buoys(every: float) -> Array[Point]:
	return _outline.around(SEA_REACH + BUOYS, every)


## A prop that stands on the ground.
func place(kind: StringName, at: Point, radius: float, rotation := 0.0, scale := 1.0, shape := 0) -> Prop:
	return Prop.make(kind, at.x, _terrain.at(at.x, at.z), at.z, radius, rotation, scale, shape)


## A spot at the camp, by where it is when the path to the dock is ahead.
func at_camp(x: float, z: float) -> Point:
	return Point.new().beside(heading, z * _plan.wider, x * _plan.wider)


## Puts everything where `near` finds it.
func _sort_props() -> void:
	_nearby.resize(_cells * _cells)
	_nearby.fill(NOTHING)
	for prop in props:
		# Its size, and that of a player who walks into it
		var reach := maxf(prop.radius, 2.5 * prop.scale) + 0.5
		for column in range(floori((prop.x - reach) / NEARBY), floori((prop.x + reach) / NEARBY) + 1):
			for row in range(floori((prop.z - reach) / NEARBY), floori((prop.z + reach) / NEARBY) + 1):
				var i := (row + _cells_from) * _cells + column + _cells_from
				if _nearby[i].is_empty():
					var close: Array[Prop] = [prop]
					_nearby[i] = close
				else: _nearby[i].append(prop)


## Finds out where there are planks.
func _find_planks() -> void:
	_is_planked.resize(_cells * _cells)
	_is_planked.fill(0)
	for deck in decks:
		# Everything within reach of any spot along its middle
		var reach := deck.half + NEARBY * 0.70711
		for row in _cells:
			for column in _cells:
				var x := (column - _cells_from + 0.5) * NEARBY - deck.x
				var z := (row - _cells_from + 0.5) * NEARBY - deck.z
				var along := x * deck.ahead + z * deck.aside
				if along < -reach or along > deck.length + reach: continue
				if absf(x * deck.aside - z * deck.ahead) <= reach: _is_planked[row * _cells + column] = 1
