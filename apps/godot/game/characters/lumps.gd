class_name Lumps
extends RefCounted
## Things that aren't quite round, such as a snowball and the snow on someone's head.

const SNOW := Color("f6faff")

static var _snow: ShaderMaterial


## A ball of this radius with bumps, `much` times as high.
static func ball(radius: Vector3, corners: Vector2i, much: float) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = corners.x
	sphere.rings = corners.y
	var arrays := sphere.get_mesh_arrays()
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in positions.size():
		var at := positions[i]
		positions[i] = at * (1.0 + much * (sin(at.x * 5.1 + at.z * 2.3) + sin(at.y * 6.3 - at.x * 3.7) + sin(at.z * 5.7 + at.y * 2.9))) * radius
		normals[i] = (at / radius).normalized()
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Snow with a drawn line around it.
static func snow() -> ShaderMaterial:
	if not _snow: _snow = drawn(SNOW)
	return _snow


static func drawn(color: Color) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/toon.gdshader")
	paint.set_shader_parameter(&"color", Paints.plain(color))
	paint.next_pass = Figure.line()
	return paint
