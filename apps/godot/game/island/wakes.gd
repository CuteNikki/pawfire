class_name Wakes
extends MeshInstance3D
# Everyone's trails through the water in one shape, so all of them are sent and drawn at once

# How often what's behind someone is drawn again, in seconds, and that from so far away on, in metres
const EVERY := 1.0 / 32
const FAR_EVERY := 1.0 / 12
const FAR := 14.0
# How far behind the camera they can begin and still get into the picture, in metres
const BEHIND := 12.0

var _shape := ArrayMesh.new()

func _init(material: Material) -> void:
	material_override = material
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func draw(wakes: Array[Wake], view: Transform3D) -> void:
	var spots := PackedVector3Array()
	var numbers := PackedFloat32Array()
	var far := PackedVector2Array()
	for wake in wakes:
		if not wake.is_seen(): continue
		var at := wake.places[-1]
		var to := Vector3(at.x, wake.height, at.y) - view.origin
		if to.dot(view.basis.z) > BEHIND: continue
		wake.draw(spots, numbers, far, EVERY if to.length_squared() < FAR * FAR else FAR_EVERY)
	if spots.is_empty() and not visible: return
	visible = not spots.is_empty()
	_shape.clear_surfaces()
	if not visible: return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_CUSTOM0] = numbers
	arrays[Mesh.ARRAY_TEX_UV] = far
	_shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
