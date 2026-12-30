class_name FairyLights
extends MultiMeshInstance3D
# Small lights with a glow, all drawn at once: what hangs on strings, in lanterns, and on top of a lighthouse. They only are
# there to be seen, and what they shine on is up to `Lamps`. Fill `add` before `finish`.

const SHADER := "res://game/island/lights.gdshader"
# How big a glow is if nothing else is said, in metres
const GLOW := 0.55
const ALL_WAYS := -10.0
const EACH := 20
# How large they are at most, along with how far the wind takes them, in metres
const ROOM := 3.0
# The other way to move along with something, next to `ThingShape.HANGS`: with a tree that bends
const BENDS := 4.0

static var _material: ShaderMaterial
static var _quad: QuadMesh

var numbers := PackedFloat32Array()


func _init() -> void:
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = load(SHADER)
		_material.render_priority = 1
		_quad = QuadMesh.new()
		_quad.size = Vector2(2, 2)
	material_override = _material
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	# Godot doesn't know how large they are: where a copy is turned to, there are other numbers
	extra_cull_margin = ROOM


# `size` is how big the bulb itself is, or 0 to leave it out, `faces` the only way it shines, as a turn around y,
# `makes_way` whether it's left out where it's between the camera and the player, and `loose` how far the wind may take it, as in
# game/sky/wind.gdshaderinc: 0 where it's tied. What moves along with something else says how, as `ThingShape.HANGS` or `BENDS`,
# and is `from` what that hangs on, or from the foot of that tree. `in_haze` is from how many metres away its glow can still be seen in any fog.
func add(at: Vector3, color: Color, size := 0.05, glow := GLOW, faces := ALL_WAYS, makes_way := true, loose := 0.0, from := Vector3.ZERO, how := 0.0, in_haze := 0.0) -> void:
	numbers.append_array([from.x, loose, in_haze, at.x, from.y, how, 0.0, at.y, from.z, 0.0, 1.0, at.z, color.r, color.g, color.b, 1.0, size, glow if makes_way else -glow, randf() * 100, faces])


func count() -> int: return numbers.size() / EACH


# Leaves so much of some of them, from 0 to 1: so many from the first one on
func fade(first: int, count: int, left: float) -> void:
	for i in range(first, first + count): multimesh.set_instance_color(i, Color(multimesh.get_instance_color(i), left))


func finish() -> void:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = _quad
	copies.instance_count = numbers.size() / EACH
	# As in `Crowd`, for `fade`
	if copies.instance_count: copies.set_instance_color(0, Color.WHITE)
	if numbers: copies.buffer = numbers
	multimesh = copies
	visible = not numbers.is_empty()
	numbers.clear()
