class_name OutOfBranches
extends RefCounted
# Has all of a tree or a bush go that the camera gets into, and comes back once it's out again. The hole for the player (see
# game/island/see_through.gdshaderinc) is enough for what's further away, but the branches right around the camera were all over the
# picture next to it. Shadows stay. `add` everything with branches, and `look` for every picture.

# How close to its branches something goes, in metres, where it's right ahead of the camera and where it's beside or behind it, and how
# much further off it comes back, so that nothing goes and comes all the time
const AHEAD := 1.5
const BESIDE := 0.4
const FURTHER := 0.5
# How far ahead is ahead: the cosine of the angle
const IS_AHEAD := 0.8
# How long that takes, in seconds
const FADES := 0.22
# What isn't all there needs the material that knows about it. The camera may be this much further away by then than from what has
# that anyway, see `GivingWay`, in metres.
const AROUND := 2.0
# Only what's in the same square as the camera is asked about, this wide, in metres
const SQUARE := 6.0

class Plant:
	extends RefCounted
	var at: Vector3
	var size: float
	# How wide its branches are, where they begin and end above the ground, and whether they are a cone (1) or a ball (0), in metres
	# before it's as large as `size`
	var crown: Vector4
	# How wide its trunk is below them
	var trunk := 0.0
	# Nobody is close enough from this far away on, seen from above and squared, to not have to work out more
	var too_far := 0.0
	# How much of it is gone, from 0 to 1, and whether it goes
	var gone := 0.0
	var goes := false
	# One of many copies, which have what's left of them in the alpha of their color, or what else to tell
	var copies: MultiMesh
	var index := 0
	var color := Color.WHITE
	var tell := Callable()

	# How far off its branches a spot is, in metres, or below 0 in them
	func away(spot: Vector3) -> float:
		var from := (spot - at) / size
		var beside := Vector2(from.x, from.z).length()
		var high := crown.z - crown.y
		if crown.w > 0.5: return size * maxf(Vector2(beside, from.y - crown.z).dot(Vector2(high, crown.x).normalized()), crown.y - from.y)
		var around := Vector2(beside / crown.x, (from.y - crown.y - high / 2.0) / (high / 2.0)).length() - 1.0
		return size * around * minf(crown.x, high / 2.0)

	# How far a camera is from where the plant would go, in metres, or below 0 where it does: `ahead` is which way that looks
	func distance_to_go(spot: Vector3, ahead: Vector3) -> float:
		var flat := Vector3(at.x - spot.x, 0, at.z - spot.z)
		var far := flat.length()
		var way := flat / maxf(far, 0.001)
		# Which way the closest of its branches are: those right above are in nobody's way
		var high := clampf(spot.y, at.y + crown.y * size, at.y + crown.z * size)
		var wide := crown.x * size
		if crown.w > 0.5: wide *= (at.y + crown.z * size - high) / ((crown.z - crown.y) * size)
		var to := (way * maxf(far - wide, 0.01) + Vector3(0, high - spot.y, 0)).normalized()
		var least := away(spot) - _reach(to.dot(ahead))
		return minf(least, far - trunk * size - _reach(way.dot(ahead))) if spot.y < high and trunk > 0.0 else least

	static func _reach(towards: float) -> float: return lerpf(BESIDE, AHEAD, smoothstep(0.0, IS_AHEAD, towards))

	func show_it() -> void:
		if copies: copies.set_instance_color(index, Color(color, 1.0 - gone))
		else: tell.call(gone)

var squares: Dictionary[Vector2i, Array] = {}
# Those that go, or aren't all there again yet
var going: Array[Plant] = []

# One of the trees, to ask whether it would go
static func of_tree(prop: Prop) -> Plant:
	var plant := Plant.new()
	plant.at = Vector3(prop.x, prop.y, prop.z)
	plant.size = prop.scale
	plant.crown = Nature.TREES[prop.kind].crown
	plant.trunk = Nature.TREES[prop.kind].trunk
	return plant

func add(at: Vector3, size: float, crown: Vector4, trunk := 0.0, tell := Callable()) -> Plant:
	var plant := Plant.new()
	plant.at = at
	plant.size = size
	plant.crown = crown
	plant.trunk = trunk
	plant.tell = tell
	var reach := crown.x * size + AHEAD
	plant.too_far = reach * reach
	for x in range(floori((at.x - reach) / SQUARE), floori((at.x + reach) / SQUARE) + 1):
		for z in range(floori((at.z - reach) / SQUARE), floori((at.z + reach) / SQUARE) + 1): squares.get_or_add(Vector2i(x, z), []).append(plant)
	return plant

func look(seconds: float, camera: Transform3D) -> void:
	var from := camera.origin
	var ahead := -camera.basis.z
	for plant: Plant in squares.get(Vector2i(floori(from.x / SQUARE), floori(from.z / SQUARE)), []):
		if plant.goes or (plant.at.x - from.x) ** 2 + (plant.at.z - from.z) ** 2 > plant.too_far or plant.distance_to_go(from, ahead) > 0.0: continue
		plant.goes = true
		if plant not in going: going.append(plant)
	for i in range(going.size() - 1, -1, -1):
		var plant := going[i]
		if plant.goes and plant.distance_to_go(from, ahead) > FURTHER: plant.goes = false
		if plant.gone == float(plant.goes): continue
		plant.gone = move_toward(plant.gone, float(plant.goes), seconds / FADES)
		plant.show_it()
		if plant.gone == 0.0: going.remove_at(i)
