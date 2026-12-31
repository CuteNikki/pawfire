class_name FestiveSpots
extends RefCounted
# What's spread over the ground in a season: little hearts that rise from it, hidden eggs, and the light that falls out of pumpkins

const HEARTS := 26
const HEARTS_AWAY := Vector2(2.2, 13)
const HEART_COLORS: Array[String] = ["#f2607f", "#ff9dbb", "#d8364f"]
# How many eggs are hidden on an island, how many of them around the camp, how far away those are, and how big one is, in metres
const EGGS := 110
const EGGS_NEAR := 26
const EGGS_AWAY := Vector2(6, 22)
const EGG := 0.15
const DESIGNS := 5
# How far the light of a pumpkin gets, for how big it is. Those of a pile: where they are, how big, and how far they're turned.
const SPILLS := 4.2
const PILE: Array[Vector4] = [Vector4(0, -0.08, 0.46, 0), Vector4(0.56, 0.26, 0.27, 0.35), Vector4(-0.44, 0.4, 0.19, -0.4)]
const TREE_SPILLS := 3.0
const TRIES := 20


static func hearts(land: Land, props: Array[Prop], shelf: ThingShelf, pause: Pause) -> MultiMeshInstance3D:
	var random := PawRandom.new(1402)
	var close := Flyways.close_to(land, props, HEARTS_AWAY.y + 5)
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = shelf.shape("small heart").mesh()
	copies.instance_count = HEARTS
	for i in HEARTS:
		var at := Vector3.ZERO
		for k in TRIES:
			var way := Vector2.from_angle(random.next() * TAU) * random.between(HEARTS_AWAY.x, HEARTS_AWAY.y)
			at = Vector3(way.x, land.terrain_height(way.x, way.y), way.y)
			if Flyways.is_open(close, at.x, at.z, 0.5): break
		copies.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		copies.set_instance_color(i, Color(HEART_COLORS[i % 3]).srgb_to_linear())
		copies.set_instance_custom_data(i, Color(random.between(9, 15), random.next(), random.between(0.07, 0.14)))
		if pause.is_due(): await pause.over()
	var node := _many(copies, _material("hearts"))
	node.custom_aabb = AABB(Vector3(-18, 0, -18), Vector3(36, 14, 36))
	return node


# In the grass all over the island, the same for everyone
static func hidden_eggs(land: Land, shelf: ThingShelf, paint: Material, pause: Pause) -> MultiMeshInstance3D:
	var random := PawRandom.new(2104)
	var numbers := PackedFloat32Array()
	var found := 0
	for tries in EGGS * 40:
		if found == EGGS: break
		var x: float
		var z: float
		if found < EGGS_NEAR:
			var way := Vector2.from_angle(random.next() * TAU) * random.between(EGGS_AWAY.x, EGGS_AWAY.y)
			x = way.x
			z = way.y
		else:
			var spot := land.anywhere(random.next)
			x = spot.x
			z = spot.z
		var y := land.terrain_height(x, z)
		if pause.is_due(): await pause.over()
		# Not on the beach, where the waves would get them
		if y < 0.6 or land.is_blocked(x, z) or land.is_on_path(x, z, 0.3): continue
		var basis := Basis.from_euler(Vector3(random.between(-0.35, 0.35), random.next() * TAU, random.between(-0.35, 0.35))) * random.between(0.85, 1.15)
		numbers.append_array([basis.x.x, basis.y.x, basis.z.x, x, basis.x.y, basis.y.y, basis.z.y, y + EGG * 0.95, basis.x.z, basis.y.z, basis.z.z, z, found % DESIGNS, 0.0, 0.0, 0.0])
		found += 1
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = few(shelf.shape("hidden egg"), 0.015)
	copies.instance_count = found
	if found: copies.buffer = numbers
	return _many(copies, paint)


# Only one of the simpler shapes of something, for many copies far and near
static func few(shape: ThingShape, error: float) -> ArrayMesh:
	var simple := ThingShape.new()
	simple.places = shape.places
	simple.normals = shape.normals
	simple.paints = shape.paints
	simple.uvs = shape.uvs
	simple.index = shape.lods.get(error, shape.index)
	return simple.mesh()


static func grin(made: Node3D, props: Array[Prop], shelf: ThingShelf) -> MeshInstance3D:
	for prop in props:
		if prop.kind != &"grinningTree": continue
		var paint := _material("grin")
		paint.set_shader_parameter(&"face", shelf.picture)
		var node := MeshInstance3D.new()
		node.mesh = shelf.shape("grin").mesh()
		node.material_override = paint
		node.transform = Things.place_of(prop)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.add_child(node)
		return node
	return null


# Light on the ground ahead of everything of a kind: pumpkins, or the grinning tree
static func spill(land: Land, props: Array[Prop], kind: StringName) -> MeshInstance3D:
	var places := PackedVector3Array()
	var ways := PackedVector2Array()
	var index := PackedInt32Array()
	for prop in props:
		if prop.kind != kind: continue
		var spots: Array[Vector4] = []
		if kind == &"pumpkins":
			for one in PILE: spots.append(Vector4(one.x, one.y, one.z * SPILLS, one.w))
		else: spots = [Vector4(0, 0, TREE_SPILLS, 0)]
		var at := Things.place_of(prop)
		for one in spots:
			for row in 7:
				for i in 13:
					var way := Vector2(i / 6.0 - 1, row / 6.0)
					var spot := at * (Vector3(one.x, 0, one.y) + Basis(Vector3.UP, one.w) * Vector3(way.x, 0, way.y) * one.z)
					places.append(Vector3(spot.x, land.terrain_height(spot.x, spot.z) + 0.02, spot.z))
					ways.append(way)
					if row == 0 or i == 0: continue
					var last := places.size() - 1
					index.append_array([last - 14, last - 13, last - 1, last - 13, last, last - 1])
	if not places: return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_TEX_UV] = ways
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material("spill")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _material(kind: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = ThingPaints.shader(kind)
	return made


static func _many(copies: MultiMesh, paint: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
