class_name Footprints
extends MultiMeshInstance3D
# The paw prints everyone leaves behind on soft ground, for a while: footprints.ts of Pawfire

# How many there are at most. After that, the oldest ones go.
const PRINTS := 700
# How well they show on each kind of ground, up to 1, and for how many seconds. The sea takes them sooner.
const KINDS := {
	&"snow": { color = "#a9bbdc", strength = 0.8, lasts = 45.0 },
	&"sand": { color = "#a9854b", strength = 0.55, lasts = 16.0 },
	&"wetSand": { color = "#7d5f35", strength = 0.55, lasts = 8.0 },
	&"dirt": { color = "#7c5230", strength = 0.42, lasts = 12.0 },
}
# How far to the side of the middle feet come down that do so together, in metres
const ASIDE := 0.095
# Just above the ground, for them to lie on it
const LYING := 0.012
# A pad and three toes, as how far to the side and ahead they are, and half their width and length, in metres
const PAW := [[0.0, -0.012, 0.05, 0.041], [-0.046, 0.05, 0.018, 0.022], [0.0, 0.066, 0.019, 0.024], [0.046, 0.05, 0.018, 0.022]]
const CORNERS := 14

var land: Land
var next := 0

func make(its_land: Land) -> void:
	land = its_land
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/island/footprint.gdshader")
	# Under the dust, and everything else that can be seen through but the sea
	material.render_priority = -9
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Lamps.ONE_ROUND
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _paw()
	multimesh.instance_count = PRINTS
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-land.half, -2, -land.half), Vector3(land.half * 2, 30, land.half * 2))

# How late it is, in seconds, for those who leave them
func tell(time: float) -> void: (material_override as ShaderMaterial).set_shader_parameter("time", time)

func _paw() -> ArrayMesh:
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	for pad: Array in PAW:
		for i in CORNERS:
			for turn: float in [-1.0, i + 1.0, float(i)]:
				var at := Vector2.ZERO if turn < 0 else Vector2.from_angle(turn / CORNERS * TAU)
				places.append(Vector3(pad[0] + at.x * pad[2], 0, pad[1] - at.y * pad[3]))
				normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# Two next to each other
func leave_both(at: Vector3, yaw: float, ground: StringName, time: float) -> void:
	for side: int in [1, -1]: leave(at + Vector3(cos(yaw), 0, -sin(yaw)) * ASIDE * side, yaw, ground, side, time)

# One print where a foot came down on this kind of ground, `side` being 1 for the left one and -1 for the right one
func leave(at: Vector3, yaw: float, ground: StringName, side: int, time: float) -> void:
	# They'd be below what someone stands on, such as a log
	if at.y > land.terrain_height(at.x, at.z) + Footing.ABOVE or not KINDS.has(ground): return
	var kind: Dictionary = KINDS[ground]
	var x := at.x
	var z := at.z
	# Flat on the slope, with its toes ahead
	var ahead := _slope(x, z, sin(yaw), cos(yaw))
	var across := _slope(x, z, cos(yaw), -sin(yaw))
	var turned := Basis.from_euler(Vector3(-atan(ahead), yaw - side * 0.1, atan(across)), EULER_ORDER_YXZ)
	var i := next % PRINTS
	next += 1
	multimesh.set_instance_transform(i, Transform3D(turned, Vector3(x, land.terrain_height(x, z) + LYING, z)))
	multimesh.set_instance_color(i, SeasonLook.linear(kind.color))
	multimesh.set_instance_custom_data(i, Color(time, kind.lasts, kind.strength))
	multimesh.visible_instance_count = mini(next, PRINTS)

# How steeply the ground goes up in a direction
func _slope(x: float, z: float, dx: float, dz: float) -> float:
	const REACH := 0.1
	return (land.terrain_height(x + dx * REACH, z + dz * REACH) - land.terrain_height(x - dx * REACH, z - dz * REACH)) / (2 * REACH)
