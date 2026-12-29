class_name Grass
extends Node3D
# Grass, around the camera: `makeGrass` of plants.ts. The same pattern of tufts lies on every square of the island, and the shader
# puts them on the ground and leaves out those that don't grow there. So nothing has to be worked out for each of them.

# How wide a square is, in metres
const SQUARE := 28.0
# How far away it can be seen, and at which share of that the first of it is gone
const FAR := 46.0
const THINS := 0.42
# How many tufts there are on an island with this much land, in square metres
const MANY := 26000.0
const LAND := 5000.0
# How far into a camp it grows where the ground isn't bare, in metres
const GRASS_FROM := -2.0
# How many different numbers of tufts squares can have, by how far away they are. Those that aren't needed cost the graphics card
# as much as the others until it finds that out.
const LEVELS := 10
# How far the camera goes before it's worked out again which have how many, in metres
const MOVES := 1.5
const RANDOM := 77
# The ground is only looked at in one out of so many places, to know how thick it grows
const EVERY := 5

class Square:
	extends RefCounted
	var node: MultiMeshInstance3D
	var middle: Vector3
	var reach: float
	var level := -1

var material := ShaderMaterial.new()
var squares: Array[Square] = []
var levels: Array[MultiMesh] = []
# Up to which share each tuft is there, from the first that's always there to the last one
var needs := PackedFloat32Array()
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
	var tufts := PackedFloat32Array()
	var numbers := PackedFloat32Array()
	for i in count: numbers.append(random.next())
	# The last ones are gone first in the distance
	numbers.sort()
	needs = numbers
	for i in count:
		var c := cos(random.next() * TAU)
		var s := sqrt(1 - c * c) * (1 if random.next() < 0.5 else -1)
		var x := (random.next() - 0.5) * SQUARE
		var z := (random.next() - 0.5) * SQUARE
		tufts.append_array([c, 0, s, x, 0, 1, 0, 0, -s, 0, c, z, random.next(), random.between(0.65, 0.95), random.between(0.9, 1.12), numbers[i]])
		if i % 128 == 0 and pause.is_due(): await pause.over()
	if pause.is_due(): await pause.over()
	for level in LEVELS:
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.use_custom_data = true
		copies.mesh = shapes.meshes[&"grass"]
		copies.instance_count = needs.bsearch((level + 1.0) / LEVELS)
		copies.buffer = tufts.slice(0, copies.instance_count * 16)
		copies.custom_aabb = AABB(Vector3(-SQUARE / 2, -100, -SQUARE / 2), Vector3(SQUARE, 200, SQUARE))
		levels.append(copies)
	_share_out()
	_lay(maps)
	# Even if the camera stays where it is
	looked_from = Vector3.INF
	if pause.is_due(): await pause.over()

# How likely it is that a tuft grows at a spot
func _grows(land: Land, x: float, z: float) -> float:
	if land.bare_distance(x, z) < 0.2 or land.camp_distance(x, z) < GRASS_FROM: return 0.0
	var y := land.terrain_height(x, z)
	if y < 0.39 or (y < 1.05 and y < Footing.sand_line(land, x, z) + 0.13): return 0.0
	return 0.25 + 0.75 * smoothstep(0.35, 0.8, Beds.patches(x * 2.3 + 9, z * 2.3))

func _lay(maps: GroundMaps) -> void:
	var half := maps.land.half
	var steps := roundi(SQUARE / Land.CELL)
	var turn := 0
	for first_row in range(0, maps.side - 1, steps):
		for first in range(0, maps.side - 1, steps):
			var low := INF
			var high := -INF
			for row in range(first_row, first_row + steps + 1, 4):
				for column in range(first, first + steps + 1, 4):
					low = minf(low, maps.height(column, row))
					high = maxf(high, maps.height(column, row))
			if high < 0.35: continue
			low = maxf(low, 0) - 0.5
			high += 1.2
			var square := Square.new()
			square.middle = Vector3((first + steps / 2.0) * Land.CELL - half, (low + high) / 2, (first_row + steps / 2.0) * Land.CELL - half)
			square.reach = Vector2(SQUARE, SQUARE).length() / 2
			var node := MultiMeshInstance3D.new()
			# Turned another way in each, for nobody to see that it's the same everywhere
			turn += 1
			node.transform = Transform3D(Basis(Vector3.UP, turn * 3 % 4 * PI / 2), Vector3(square.middle.x, 0, square.middle.z))
			node.custom_aabb = AABB(Vector3(-SQUARE / 2 - 0.5, low, -SQUARE / 2 - 0.5), Vector3(SQUARE + 1, high - low, SQUARE + 1))
			node.material_override = material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible = false
			add_child(node)
			square.node = node
			squares.append(square)

func set_amount(share: float) -> void:
	amount = share
	material.set_shader_parameter("share", share)
	_share_out()
	looked_from = Vector3.INF

# The shader leaves out all past `amount`, so the last level ends there
func _share_out() -> void: for level in levels.size(): levels[level].visible_instance_count = needs.bsearch(amount * (level + 1) / LEVELS)

func look(camera: Vector3) -> void:
	if looked_from.distance_to(camera) < MOVES: return
	looked_from = camera
	for square in squares:
		var away := square.middle.distance_to(camera) - square.reach - MOVES
		var share := minf(amount, (1 - away / FAR) / (1 - THINS))
		var level := mini(ceili(share / amount * LEVELS), LEVELS) - 1
		if level == square.level: continue
		square.level = level
		square.node.visible = level >= 0
		if level >= 0: square.node.multimesh = levels[level]
