class_name SpotLights
extends Node3D
# What shines or moves by itself at an island's special places, all year: the lanterns of the old tree and of the tables, the
# lighthouse, hot springs with their steam, and the buoys (spots.ts, boards.ts and floatie.ts of Pawfire)

# How big the lanterns in the old tree are, and what each hangs on, seen from its foot, with how long its string is, in metres
const LANTERN_HIGH := 0.4
const LANTERN_WIDE := 0.25
const LANTERNS: Array[Vector4] = [
	Vector4(1.84, 5.38, 0.56, 2.0), Vector4(-1.87, 5.68, 0.935, 1.9), Vector4(0.54, 5.46, 2.25, 2.1), Vector4(-0.34, 5.595, -2.04, 2.3),
	Vector4(1.9, 5.58, -1.805, 1.6), Vector4(-2.43, 5.28, -0.99, 1.9), Vector4(2.975, 4.745, -0.34, 1.3), Vector4(-1.615, 4.915, 2.565, 1.5),
]
const TOWER_LAMP := 7.05
# From how far away its glow can still be seen in fog, in metres: that's what it's there for
const TOWER_IN_FOG := 160.0
# The little lantern on a table: where its glass is, and where its light comes from, seen from its middle, and how bright that is
const TABLE_GLASS := Vector3(0.42, 0.552, 0)
const TABLE_LIGHT := Vector3(0.2, 1.0, 0)
const TABLE_BRIGHT := 0.62
# How far around its middle the water of a hot spring is drawn, which the ground hides the rest of, in metres, and how finely
const WATER_REACH := 2.95
const WATER_AROUND := 24
# In how many places a hot spring bubbles, with how many bubbles in all of them and elsewhere, and how far from its middle. How big they
# are, in metres, and how long each takes, in seconds.
const BUBBLING := { places = 5, count = 45, others = 16, reach = 1.95, small = 0.022, big = 0.095, quick = 1.3, slow = 3.6 }
const PUFFS := 26
# How far the wind may take them, in metres
const STEAM_DRIFTS := 5.0
# One every so many metres, further out than anyone gets
const BUOYS_APART := 8.5
# From how many metres away on they're all simpler ones, and after how many the camera is somewhere else
const SIMPLE_FROM := 25.0
const MOVES := 1.0

var lights := FairyLights.new()
var tables: Array[Lamps.Glow] = []
var _buoys: MultiMesh
var _buoys_at: Array[Point] = []
var _near_buoy: Mesh
var _far_buoy: Mesh
var _looked_from := Vector3.INF


func make(land: Land, lamps: Lamps, pause: Pause) -> void:
	var shelf := ThingShelf.open("moving")
	for prop in land.props:
		var at := Things.place_of(prop)
		if prop.kind == &"oldTree":
			for lantern in LANTERNS:
				var below := Vector3.DOWN * (lantern.w + LANTERN_HIGH / 2)
				lights.add(at * (Vector3(lantern.x, lantern.y, lantern.z) + below), _paint("#ffd68a"), 0.0, 1.7, FairyLights.ALL_WAYS, true, 0.0, at.basis * below, ThingShape.HANGS)
		elif prop.kind == &"lighthouse":
			lights.add(at * Vector3(0, TOWER_LAMP, 0), _paint("#ffe6a3"), 0.24, 5, FairyLights.ALL_WAYS, true, 0.0, Vector3.ZERO, 0.0, TOWER_IN_FOG)
			_make_tower(shelf, at)
		elif prop.kind == &"table":
			lights.add(at * TABLE_GLASS, _paint("#ffc163"), 0.019, 0.26, FairyLights.ALL_WAYS, false)
			var light := Lamps.Glow.new()
			light.at = at * TABLE_LIGHT
			light.table = Vector2(cos(prop.rotation), sin(prop.rotation))
			tables.append(light)
			lamps.add(light)
	lights.finish()
	add_child(lights)
	if land.springs:
		for spring in land.springs: _make_water(spring)
		_make_bubbles(land.springs)
		_make_steam(land.springs)
	if pause.is_due(): await pause.over()
	_make_buoys(shelf, land.buoys(BUOYS_APART))
	if pause.is_due(): await pause.over()


func update(_seconds: float, eyes: Vector3, dark: float) -> void:
	for light in tables: light.glow = dark * TABLE_BRIGHT
	if not _buoys or _looked_from.distance_to(eyes) < MOVES: return
	_looked_from = eyes
	var shape := _near_buoy if _buoys_at.any(func(at: Point) -> bool: return eyes.distance_to(Vector3(at.x, 0, at.z)) < SIMPLE_FROM) else _far_buoy
	if _buoys.mesh != shape: _buoys.mesh = shape


# The wind swings the lanterns of the old tree
static func loosen(tree: ThingShape) -> ThingShape:
	if not tree.more:
		var longest := 0.0
		for lantern in LANTERNS: longest = maxf(longest, lantern.w)
		# The bench below them is lower than that
		tree.hang(LANTERNS.map(func(one: Vector4) -> Vector3: return Vector3(one.x, one.y, one.z)), LANTERN_WIDE, longest + LANTERN_HIGH * 2)
	return tree


static func _paint(color: String) -> Color: return Color(color).srgb_to_linear()


func _draw(mesh: Mesh, shader: String, priority: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(shader, priority)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


static func _material(shader: String, priority: int) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://game/island/%s.gdshader" % shader)
	made.render_priority = priority
	return made


# The glass around its lamp, and its beams
func _make_tower(shelf: ThingShelf, at: Transform3D) -> void:
	_draw(shelf.shape("glass").mesh(), "glass", 1).transform = at
	var beams := _draw(shelf.shape("beams").mesh(), "beams", 2)
	beams.position = at * Vector3(0, TOWER_LAMP, 0)
	# They turn, wherever they were made
	beams.custom_aabb = AABB(Vector3(-34, -4, -34), Vector3(68, 8, 68))


func _make_water(spring: Spring) -> void:
	var places := PackedVector3Array([Vector3.ZERO])
	var index := PackedInt32Array()
	for i in WATER_AROUND:
		var way := Vector2.from_angle(TAU * i / WATER_AROUND) * WATER_REACH
		places.append(Vector3(way.x, 0, way.y))
		index.append_array([0, i + 1, (i + 1) % WATER_AROUND + 1])
	# Below the rings and trails on it
	var node := _draw(_mesh_of(places, index), "spring", -6)
	node.position = Vector3(spring.x, spring.water, spring.z)
	var info := Spot.SPRING
	(node.material_override as ShaderMaterial).set_shader_parameter(&"bowl", Vector4(info.radius - info.shore, info.radius + info.shore / 2, info.below + info.deep, info.below))


static func _mesh_of(places: PackedVector3Array, index: PackedInt32Array, about := PackedVector2Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	if about: arrays[Mesh.ARRAY_TEX_UV] = about
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# A square for the bubble, and one for the ring that's left of it: bubbles.gdshader
static func _bubble() -> ArrayMesh:
	var places := PackedVector3Array()
	var about := PackedVector2Array()
	var index := PackedInt32Array()
	for which in 2:
		index.append_array([0, 1, 2, 0, 2, 3].map(func(i: int) -> int: return i + which * 4))
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			places.append(Vector3(corner.x, 0, corner.y))
			about.append(Vector2(which, 0))
	return _mesh_of(places, index, about)


# Most of them come up in a few places, and some anywhere
func _make_bubbles(springs: Array[Spring]) -> void:
	var random := PawRandom.new(5)
	var numbers := PackedFloat32Array()
	for spring in springs:
		var bubbling: Array[Vector2] = []
		for i in BUBBLING.places: bubbling.append(Vector2.from_angle((i + random.next() * 0.7) * TAU / BUBBLING.places) * lerpf(0.4, 1.0, random.next()) * BUBBLING.reach)
		for i in BUBBLING.count + BUBBLING.others:
			var at := bubbling[i % bubbling.size()] if i < BUBBLING.count else Vector2.from_angle(random.next() * TAU) * sqrt(random.next()) * BUBBLING.reach
			# Only few of them are big, and those take longer
			var big := random.next() ** 2
			numbers.append_array([1.0, 0.0, 0.0, spring.x + at.x, 0.0, 1.0, 0.0, spring.water, 0.0, 0.0, 1.0, spring.z + at.y])
			numbers.append_array([random.next(), lerpf(BUBBLING.small, BUBBLING.big, big), lerpf(BUBBLING.quick, BUBBLING.slow, (big + random.next()) / 2), 0.0])
	# Between the water and the rings around everyone
	var node := _copies(_bubble(), numbers, _material("bubbles", -3))
	node.extra_cull_margin = 0.5


func _make_steam(springs: Array[Spring]) -> void:
	var random := PawRandom.new(3)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var numbers := PackedFloat32Array()
	for spring in springs:
		for i in PUFFS:
			var way := Vector2.from_angle(random.next() * TAU) * sqrt(random.next()) * Spot.SPRING.radius * 0.9
			numbers.append_array([1.0, 0.0, 0.0, spring.x + way.x, 0.0, 1.0, 0.0, spring.water, 0.0, 0.0, 1.0, spring.z + way.y, (i + random.next()) / PUFFS, 0.0, 0.0, 0.0])
	var node := _copies(quad, numbers, _material("steam", 2))
	node.extra_cull_margin = STEAM_DRIFTS


func _make_buoys(shelf: ThingShelf, spots: Array[Point]) -> void:
	if not spots: return
	var numbers := PackedFloat32Array()
	for i in spots.size():
		var turn := i * 1.7
		numbers.append_array([cos(turn), 0.0, sin(turn), spots[i].x, 0.0, 1.0, 0.0, 0.0, -sin(turn), 0.0, cos(turn), spots[i].z, turn, 0.0, 0.0, 0.0])
	_buoys_at = spots
	_near_buoy = shelf.shape("buoy near").mesh()
	_far_buoy = shelf.shape("buoy far").mesh()
	var node := _copies(_far_buoy, numbers, _material("buoy", 0))
	# All around the island, so they'd be drawn again for each fire and lamp, wherever that is
	node.layers = Lamps.ONE_ROUND
	_buoys = node.multimesh


# Many of the same, with four numbers of their own for each
func _copies(mesh: Mesh, numbers: PackedFloat32Array, paint: Material) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = numbers.size() / 16
	copies.buffer = numbers
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
