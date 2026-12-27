class_name ShaderGallery
extends Node3D
# One small square for every shader that something was made of so far, all in one spot. The graphics driver compiles each shader once
# for every kind of light and picture, and with these nobody has to hold, catch or throw anything at the right moment for that.

# Close enough together for all of them to be in the picture and in the same light, in metres
const ROOM := AABB(Vector3.ONE * -0.5, Vector3.ONE)
const SIZE := Vector2.ONE * 0.01

var _known := {}
var _square := QuadMesh.new()

func _init() -> void: _square.size = SIZE

# Takes in what's new among everything there is, whether it can be seen right now or not
func collect(from: Node) -> void:
	for node: GeometryInstance3D in from.find_children("*", "GeometryInstance3D", true, false):
		if node.get_parent() == self: continue
		var mesh: Mesh = null
		if node is MeshInstance3D: mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh: mesh = node.multimesh.mesh
		elif node is GPUParticles3D: mesh = node.draw_pass_1
		if not mesh: continue
		if node.material_override: _add(node.material_override, node)
		else:
			for surface in mesh.get_surface_count():
				var own: Material = node.get_active_material(surface) if node is MeshInstance3D else mesh.surface_get_material(surface)
				if own: _add(own, node)

func _add(material: Material, from: GeometryInstance3D) -> void:
	var is_many := not from is MeshInstance3D
	var shader: Resource = material.shader if material is ShaderMaterial else material
	var key := [shader, is_many, from.layers, from.cast_shadow]
	if not _known.has(key):
		_known[key] = true
		var node: GeometryInstance3D = _many() if is_many else _one()
		node.material_override = material
		node.layers = from.layers
		node.cast_shadow = from.cast_shadow
		node.custom_aabb = ROOM
		add_child(node)
	if material.next_pass: _add(material.next_pass, from)

func _one() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _square
	return node

func _many() -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = _square
	copies.instance_count = 1
	copies.set_instance_transform(0, Transform3D.IDENTITY)
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	return node
