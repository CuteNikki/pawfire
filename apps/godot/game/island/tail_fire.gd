class_name TailFire
extends Flames
# What a cat gets from sitting down in a campfire: a little fire on the tip of its tail, which it wags out, and then smoke. Put it
# below whatever moves, at the spot where that ends, and call `light()`. It goes up whichever way that points.
#
#   var fire := TailFire.new()
#   tail_bone.add_child(fire)
#   fire.position = tip
#   fire.light()              # burns for `BURNS` seconds, smokes for `SMOKES` more, and is hidden after that
#   if fire.is_burning: ...   # for the wagging, and for its light

# How long it burns, how much of that it takes to go out, and how long it smokes after that, in seconds
const BURNS := 3.4
const GOES_OUT := 1.3
const SMOKES := 1.3
const LARGE := 0.42
# How much a flame points up, rather than along the tail
const UPRIGHT := 0.85

static var _with_smoke: ArrayMesh

var age := INF
var is_burning: bool:
	get: return age < BURNS


func _init() -> void:
	if not _with_smoke: _with_smoke = sheets(0, PUFFS)
	mesh = _with_smoke
	material_override = material(1.7)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	visible = false
	set_process(false)


func light() -> void:
	age = 0
	visible = true
	set_process(true)


func _process(seconds: float) -> void:
	age += seconds
	var smoking := age - BURNS
	if smoking > SMOKES:
		visible = false
		set_process(false)
		return
	# Smaller bit by bit, flaring up again in between
	var fading := smoothstep(0.0, GOES_OUT, -smoking)
	material_override.set_shader_parameter("flames", maxf(0.0001, fading * (1 - sin(age * 11) * 0.3 * (1 - fading)) * LARGE))
	material_override.set_shader_parameter("smokes", smoking)
	var parent := get_parent() as Node3D
	if not parent: return
	var points := parent.global_basis.get_rotation_quaternion()
	global_basis = Basis(points.slerp(Quaternion.IDENTITY, UPRIGHT))
