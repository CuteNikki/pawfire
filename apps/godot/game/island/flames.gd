class_name Flames
extends MeshInstance3D
# Flames that burn at the spot they are put on, about a metre high at a scale of 1, for a lantern, a torch or a tail. Turn it for
# them to lean another way. What they shine on is up to `Lamps`.

const SHADER := "res://game/island/flames.gdshader"
# How wide and how high the sheet they are drawn on is, in metres, with some room for them to flicker
const SIZE := 1.3
const EMBERS := 18
const PUFFS := 5
# Of the smoke that always goes up from a campfire
const WAFTS := 12
# Those of a lantern or a torch
const HASTE := 1.4

static var _material: ShaderMaterial
static var _mesh: ArrayMesh


func _init() -> void:
	if not _mesh: _mesh = sheets(0, 0)
	mesh = _mesh
	if not _material: _material = material(HASTE)
	material_override = _material
	cast_shadow = SHADOW_CASTING_SETTING_OFF


static func material(haste: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load(SHADER)
	made.set_shader_parameter("haste", haste)
	# After the sea
	made.render_priority = 1
	return made


# The sheet of the flames, and smaller ones for embers and smoke, with room around it for wherever the shader puts them
static func sheets(embers: int, puffs: int, wafts := 0) -> ArrayMesh:
	var places := PackedVector3Array()
	var spots := PackedVector2Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for i in 1 + embers + puffs + wafts:
		var first := places.size()
		var kind := Color(0, 0, 0)
		if i > embers + puffs: kind = Color(1, float(i - 1 - embers - puffs) / wafts, 1)
		elif i > embers: kind = Color(1, float(i - 1 - embers) / puffs, 0)
		elif i > 0: kind = Color(0.5, float(i - 1) / embers, 0)
		for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			places.append(Vector3(corner.x * SIZE / 2, corner.y * SIZE, 0) if i == 0 else Vector3(corner.x / 2, corner.y - 0.5, 0))
			spots.append(corner if i == 0 else Vector2(corner.x, corner.y * 2 - 1))
			colors.append(kind)
		index.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_TEX_UV] = spots
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Embers, steam and smoke drift off in the wind
	made.custom_aabb = AABB(Vector3(-14, -0.2, -14), Vector3(28, 7.5, 28)) if embers else AABB(Vector3(-1, -0.2, -1), Vector3(2, 1.8, 2))
	return made
