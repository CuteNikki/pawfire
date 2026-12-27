class_name FairyLights
extends MultiMeshInstance3D
# Small lights with a glow, all drawn at once: what hangs on strings, in lanterns, and on top of a lighthouse. They only are
# there to be seen, and what they shine on is up to `Lamps`. Fill `add` before `finish`.

const SHADER := "res://game/island/lights.gdshader"
# How big a glow is if nothing else is said, in metres
const GLOW := 0.55
const ALL_WAYS := -10.0
const EACH := 20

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


# `size` is how big the bulb itself is, or 0 to leave it out, `faces` the only way it shines, as a turn around y,
# `makes_way` whether it's left out where it's between the camera and the player, and `loose` how far the wind may take it, as in
# game/sky/wind.gdshaderinc: 0 where it's tied
func add(at: Vector3, color: Color, size := 0.05, glow := GLOW, faces := ALL_WAYS, makes_way := true, loose := 0.0) -> void:
	numbers.append_array([1.0, loose, 0.0, at.x, 0.0, 1.0, 0.0, at.y, 0.0, 0.0, 1.0, at.z, color.r, color.g, color.b, 1.0, size, glow if makes_way else -glow, randf() * 100, faces])


func finish() -> void:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = _quad
	copies.instance_count = numbers.size() / EACH
	if numbers: copies.buffer = numbers
	multimesh = copies
	visible = not numbers.is_empty()
	numbers.clear()
