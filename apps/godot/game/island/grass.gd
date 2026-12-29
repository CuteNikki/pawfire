class_name Grass
extends Node3D
# Grass, around the camera: `makeGrass` of plants.ts. The same pattern of tufts lies on every square of the island, and the shader
# puts them on the ground and leaves out those that don't grow there. So nothing has to be worked out for each of them.

# How wide a square is, in metres
const SQUARE := 28.0
# Each is drawn in so many parts along one side, as only those are drawn that are in the picture, and again only those close to a light
# with shadows
const PARTS := 2
const PART := SQUARE / PARTS
# How far away it can be seen, and at which share of that the first of it is gone
const FAR := 46.0
const THINS := 0.42
# How many tufts there are on an island with this much land, in square metres
const MANY := 26000.0
const LAND := 5000.0
# How far into a camp it grows where the ground isn't bare, in metres
const GRASS_FROM := -2.0
# How many different numbers of tufts parts can have, by how far away they are. Those that aren't needed cost the graphics card
# as much as the others until it finds that out.
const LEVELS := 10
# How far the camera goes before it's worked out again which have how many, in metres
const MOVES := 1.5
const RANDOM := 77
# The ground is only looked at in one out of so many places, to know how thick it grows
const EVERY := 5

# The tufts in one part of every square
class Pattern:
	extends RefCounted
	# Where that is in the square, from its middle
	var at: Vector2
	var tufts := PackedFloat32Array()
	# Up to which share each of them is there, from the first that's always there to the last one
	var needs := PackedFloat32Array()
	var levels: Array[MultiMesh] = []

	func _init(its_at: Vector2) -> void: at = its_at

# A part of one of the squares
class Patch:
	extends RefCounted
	var pattern: Pattern
	var node: MultiMeshInstance3D
	var middle: Vector3
	var level := -1

var material := ShaderMaterial.new()
var patterns: Array[Pattern] = []
var patches: Array[Patch] = []
var looked_from := Vector3.INF
var amount := 1.0

func make(maps: GroundMaps, shapes: NatureShapes, pause: Pause) -> void:
	var land := maps.land
	material.shader = preload("res://game/island/grass.gdshader")
	var values := { far = FAR, thins = THINS, sways = 0.9, gives = 0.24, size = 0.35, frost = 0.72 }
	for name: String in values: material.set_shader_parameter(name, values[name])
	SeasonLook.tint(material, SeasonLook.GRASS)
	maps.tell(material)
	material.set_shader_parameter("clear", maps.clear)
	# All of it stands where it grows, so how thick it gets there depends on how much of the island that is
	var grows := 0.0
	var asked := 0
	var random := Lots.new(RANDOM)
	var tries := roundi(land.area / EVERY)
	for i in tries:
		var spot := land.anywhere(random.next)
		asked += 1
		grows += _grows(land, spot.x, spot.z)
		if i % 32 == 0 and pause.is_due(): await pause.over()
	var density := MANY / LAND * asked / maxf(grows, 1)
	var count := roundi(density * SQUARE * SQUARE)
	for row in PARTS: for column in PARTS: patterns.append(Pattern.new((Vector2(column, row) + Vector2(0.5, 0.5)) * PART - Vector2(SQUARE, SQUARE) / 2))
	var numbers := PackedFloat32Array()
	for i in count: numbers.append(random.next())
	# The last ones are gone first in the distance
	numbers.sort()
	for i in count:
		var c := cos(random.next() * TAU)
		var s := sqrt(1 - c * c) * (1 if random.next() < 0.5 else -1)
		var x := (random.next() - 0.5) * SQUARE
		var z := (random.next() - 0.5) * SQUARE
		var pattern := patterns[mini(int((z + SQUARE / 2) / PART), PARTS - 1) * PARTS + mini(int((x + SQUARE / 2) / PART), PARTS - 1)]
		pattern.needs.append(numbers[i])
		pattern.tufts.append_array([c, 0, s, x, 0, 1, 0, 0, -s, 0, c, z, random.next(), random.between(0.65, 0.95), random.between(0.9, 1.12), numbers[i]])
		if i % 128 == 0 and pause.is_due(): await pause.over()
	if pause.is_due(): await pause.over()
	for pattern in patterns:
		if pause.is_due(): await pause.over()
		for level in LEVELS:
			var copies := MultiMesh.new()
			copies.transform_format = MultiMesh.TRANSFORM_3D
			copies.use_custom_data = true
			copies.mesh = shapes.meshes[&"grass"]
			copies.instance_count = pattern.needs.bsearch((level + 1.0) / LEVELS)
			copies.buffer = pattern.tufts.slice(0, copies.instance_count * 16)
			copies.custom_aabb = _box(pattern, -100, 100)
			pattern.levels.append(copies)
	_share_out()
	await _lay(maps, pause)
	# Even if the camera stays where it is
	looked_from = Vector3.INF
	if pause.is_due(): await pause.over()

# How likely it is that a tuft grows at a spot
func _grows(land: Land, x: float, z: float) -> float:
	if land.bare_distance(x, z) < 0.2 or land.camp_distance(x, z) < GRASS_FROM: return 0.0
	var y := land.terrain_height(x, z)
	if y < 0.39 or (y < 1.05 and y < Footing.sand_line(land, x, z) + 0.13): return 0.0
	return 0.25 + 0.75 * smoothstep(0.35, 0.8, Beds.patches(x * 2.3 + 9, z * 2.3))

func _lay(maps: GroundMaps, pause: Pause) -> void:
	var half := maps.land.half
	var steps := roundi(SQUARE / Land.CELL)
	var around := roundi(PART / 2 / Land.CELL)
	var turn := 0
	for first_row in range(0, maps.side - 1, steps):
		for first in range(0, maps.side - 1, steps):
			if pause.is_due(): await pause.over()
			if _heights(maps, first, first_row, steps).y < 0.35: continue
			# Turned another way in each, for nobody to see that it's the same everywhere
			turn += 1
			var at := Transform3D(Basis(Vector3.UP, turn * 3 % 4 * PI / 2), Vector3((first + steps / 2.0) * Land.CELL - half, 0, (first_row + steps / 2.0) * Land.CELL - half))
			for pattern in patterns:
				var patch := Patch.new()
				patch.pattern = pattern
				patch.middle = at * Vector3(pattern.at.x, 0, pattern.at.y)
				var heights := _heights(maps, roundi((patch.middle.x + half) / Land.CELL) - around, roundi((patch.middle.z + half) / Land.CELL) - around, around * 2)
				if heights.y < 0.35: continue
				var low := maxf(heights.x, 0) - 0.5
				var high := heights.y + 1.2
				patch.middle.y = (low + high) / 2
				var node := MultiMeshInstance3D.new()
				node.transform = at
				node.custom_aabb = _box(pattern, low, high)
				node.material_override = material
				node.layers = Crowd.PLANTS
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.visible = false
				add_child(node)
				patch.node = node
				patches.append(patch)

# How low and how high the ground is within so many steps of the map
static func _heights(maps: GroundMaps, first: int, first_row: int, steps: int) -> Vector2:
	var found := Vector2(INF, -INF)
	for row in range(first_row, first_row + steps + 1, 4):
		for column in range(first, first + steps + 1, 4):
			var height := maps.height(column, row)
			found = Vector2(minf(found.x, height), maxf(found.y, height))
	return found

static func _box(pattern: Pattern, low: float, high: float) -> AABB:
	return AABB(Vector3(pattern.at.x - PART / 2 - 0.5, low, pattern.at.y - PART / 2 - 0.5), Vector3(PART + 1, high - low, PART + 1))

func set_amount(share: float) -> void:
	amount = share
	material.set_shader_parameter("share", share)
	_share_out()
	looked_from = Vector3.INF

# The shader leaves out all past `amount`, so the last level ends there
func _share_out() -> void:
	for pattern in patterns:
		# There are none yet while it's still made
		for level in pattern.levels.size(): pattern.levels[level].visible_instance_count = pattern.needs.bsearch(amount * (level + 1) / LEVELS)

func look(camera: Vector3) -> void:
	if looked_from.distance_to(camera) < MOVES: return
	looked_from = camera
	var reach := Vector2(PART, PART).length() / 2 + MOVES
	for patch in patches:
		var share := minf(amount, (1 - (patch.middle.distance_to(camera) - reach) / FAR) / (1 - THINS))
		var level := mini(ceili(share / amount * LEVELS), LEVELS) - 1
		if level == patch.level: continue
		patch.level = level
		patch.node.visible = level >= 0
		if level >= 0: patch.node.multimesh = patch.pattern.levels[level]
