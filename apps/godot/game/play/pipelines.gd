class_name Pipelines
# With Vulkan, what the graphics card needs to draw something is made when that comes into the world for the first time, and a frame waits
# for it, for a third of a second at the first start. It's made on all other cores for what isn't in the picture yet, though: so there's one
# tiny thing of every kind that the game has (`ShaderKinds`), somewhere nobody ever looks. OpenGL can't, that's what `ShaderTour` is for.

# How long they stay, in seconds: Godot has looked at them by then
const STAYS := 1.0
# What each corner may have besides its place
const PARTS: Array[int] = [
	Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2,
	Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3,
	Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS,
]
const CORNERS := 3
# How many bytes the kinds of numbers of our own take, or how many whole numbers from `ARRAY_CUSTOM_R_FLOAT` on
const CUSTOM: Array[int] = [4, 4, 4, 8, 1, 2, 3, 4]

# What's made for a shader goes with it, so they have to stay
static var _kept: Array[Shader] = []

static func are_needed() -> bool: return ScreenColors.are_needed() and DisplayServer.get_name() != "headless"

static func prepare(on: Node) -> void:
	if not are_needed(): return
	var room := SubViewport.new()
	room.own_world_3d = true
	room.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for kind in ShaderKinds.read().all: for make in kind.makes: room.add_child(_one(kind, make))
	on.add_child(room)
	on.get_tree().create_timer(STAYS).timeout.connect(room.queue_free)

static func _one(kind: ShaderKinds.Kind, make: Array) -> Node3D:
	var mesh := mesh_of(make[0], make[1])
	var node: GeometryInstance3D
	if kind.is_many:
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.use_colors = true
		copies.use_custom_data = true
		copies.mesh = mesh
		copies.instance_count = 1
		node = MultiMeshInstance3D.new()
		node.multimesh = copies
	else:
		node = MeshInstance3D.new()
		node.mesh = mesh
	if kind.shader != ShaderKinds.NONE:
		var paint := ShaderMaterial.new()
		paint.shader = load(kind.shader)
		_kept.append(paint.shader)
		node.material_override = paint
	node.layers = kind.layers
	if not make[1] & Mesh.ARRAY_FORMAT_BONES or kind.is_many: return node
	# What has bones is only drawn as such with them
	var bones := Skeleton3D.new()
	bones.add_bone("one")
	bones.add_child(node)
	(node as MeshInstance3D).skeleton = ^".."
	return bones

# The smallest one that's made of the same
static func mesh_of(primitive: Mesh.PrimitiveType, format: int) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for part: int in [Mesh.ARRAY_VERTEX] + PARTS: if format & 1 << part: arrays[part] = _corners(part, format)
	var mesh := ArrayMesh.new()
	# Everything else in there says how it's kept
	mesh.add_surface_from_arrays(primitive, arrays, [], {}, format & ~((1 << Mesh.ARRAY_MAX) - 1))
	return mesh

static func _corners(part: int, format: int) -> Variant:
	match part:
		Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL: return PackedVector3Array([Vector3.UP, Vector3.LEFT, Vector3.RIGHT])
		Mesh.ARRAY_TANGENT: return PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
		Mesh.ARRAY_COLOR: return PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2: return PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		Mesh.ARRAY_BONES: return PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
		Mesh.ARRAY_WEIGHTS: return PackedFloat32Array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0])
	var kind := format >> (Mesh.ARRAY_FORMAT_CUSTOM_BASE + (part - Mesh.ARRAY_CUSTOM0) * Mesh.ARRAY_FORMAT_CUSTOM_BITS) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
	var all: Variant = PackedFloat32Array()
	if kind < Mesh.ARRAY_CUSTOM_R_FLOAT: all = PackedByteArray()
	all.resize(CORNERS * CUSTOM[kind])
	return all
