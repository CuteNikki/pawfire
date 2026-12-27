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
## The seabed stops here.
const SEABED := -4.0
## Nobody gets further out from the island than this, in metres, whose bays all count as a part of it.
const SEA_REACH := 40.0
## How wide the squares are that an island is made of, in metres. The ground is drawn in the same ones.
const CELL := 0.5
## How wide the squares are that ways are looked for in, and land is counted in, in metres.
const STRIDE := 2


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


func _init(its_size: StringName, its_seed: int) -> void:
	size = its_size
	seed = its_seed


## The same as `Land.new`, but takes a break whenever a frame has worked on it for `most` milliseconds. `progress` gets
## numbers from 0 to 1.
static func grown(its_size: StringName, its_seed: int, _progress := Callable(), _most := 8.0) -> Land:
	return Land.new(its_size, its_seed)


static func is_land_seed(value: Variant) -> bool:
	return (value is int or (value is float and value == floorf(value))) and value >= 0 and value < LAND_SEEDS


## How many metres a spot is from the coast, below 0 on land. It's only about right far away from it.
func coast_distance(_x: float, _z: float) -> float:
	return 0.0


## Height of the ground as if the beach went on evenly into the sea.
func beach_height(_x: float, _z: float) -> float:
	return 0.0


## Height of the ground, without docks and bridges.
func terrain_height(_x: float, _z: float) -> float:
	return 0.0


## Heights of all corners of the squares the ground is made of, row by row from -half, -half, `side()` in each. Each square
## is two triangles, cut from its corner at +x to the one at +z.
func terrain_corners() -> PackedFloat32Array:
	return PackedFloat32Array()


## The same for `bare_distance`. Only right where the ground is higher than `above`, for not all of the sea to take time.
func bare_corners(_above := -0.3) -> PackedFloat32Array:
	return PackedFloat32Array()


## How many corners there are in a row.
func side() -> int:
	return roundi(half * 2 / CELL) + 1


## The dock or bridge at a spot, or null.
func deck_at(_x: float, _z: float) -> Deck:
	return null


## Height a player stands at whose feet can get up to `y`: on a dock or a bridge that isn't higher up, or the ground.
func floor_height(_x: float, _z: float, _y := INF) -> float:
	return 0.0


## Whether the sea is too deep to stand in at a spot, for someone whose feet can get up to `y`.
func is_deep(_x: float, _z: float, _y := INF) -> bool:
	return false


## How many metres a spot is out at sea, with every bay being a part of the island.
func out_at_sea(_x: float, _z: float) -> float:
	return 0.0


## Whether a spot is further out than anyone gets.
func is_too_far(_x: float, _z: float) -> bool:
	return false


## Metres to the edge of the closest way, below 0 on it.
func path_distance(_x: float, _z: float) -> float:
	return 0.0


## Whether a spot is on a way, which is kept free.
func is_on_path(_x: float, _z: float, _margin := 0.0) -> bool:
	return false


## Metres to the bare ground of the ways and the camps, below 0 on it. It has uneven edges, unlike what is kept free.
func bare_distance(_x: float, _z: float) -> float:
	return 0.0


## How much a spot belongs to the beach that a way leads to, from 0 to 1.
func on_strand(_x: float, _z: float) -> float:
	return 0.0


## Metres to where nothing grows around the closest fire, below 0 there.
func camp_distance(_x: float, _z: float) -> float:
	return 0.0


## How far below the water of a hot spring something is, in metres, or 0 if it isn't in one.
func in_spring(_x: float, _y: float, _z: float) -> float:
	return 0.0


## The closest campfire: one of `fires`.
func fire_near(_x: float, _z: float) -> Point:
	return Point.new()


## How deep in the woods a spot is: 1 among the trees, 0 out in a clearing.
func woods(_x: float, _z: float) -> float:
	return 0.0


## Any spot on land, or just beside it. `random` returns a number from 0 to 1, as `LandRandom.next` does.
func anywhere(_random: Callable) -> Point:
	return Point.new()


## What stands so close to a spot that players could touch it.
func near(_x: float, _z: float) -> Array[Prop]:
	return []


## Whether something stands, or the sea is too deep, at a spot.
func is_blocked(_x: float, _z: float) -> bool:
	return false


## The closest dry and free spot on the beach for someone out at sea, from where they get to the camp.
func shore_near(_x: float, _z: float) -> Point:
	return spawn


## Whether someone gets from there to the camp without swimming.
func is_home(_spot: Point) -> bool:
	return false


## Where buoys float, `every` so many metres, a little further out than anyone gets.
func buoys(_every: float) -> Array[Point]:
	return []


## A prop that stands on the ground.
func place(kind: StringName, at: Point, radius: float, rotation := 0.0, scale := 1.0, shape := 0) -> Prop:
	return Prop.make(kind, at.x, terrain_height(at.x, at.z), at.z, radius, rotation, scale, shape)


## A spot at the camp, by where it is when the path to the dock is ahead.
func at_camp(_x: float, _z: float) -> Point:
	return Point.new()
