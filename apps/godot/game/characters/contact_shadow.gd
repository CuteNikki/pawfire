class_name ContactShadow
extends MeshInstance3D
## The darkness right under a cat that sits or lies on the ground, where no light gets, wherever the sun is. Without moving
## shadows it's also under those who stand, walk and jump, or they would seem to float.

const DARKEST := 0.5
## For whoever stands: how dark, long and wide next to someone lying, and up to which height.
const STANDING := 0.75
const LONG := 0.42
const WIDE := 0.72
const HIGHEST := 1.6
## Before the sea, see `Sea`.
const BELOW_WATER := -11

## Whether there's one under everyone, all the time.
static var under_everyone := false
static var _plane: PlaneMesh

var _strength := -1.0


func _init() -> void:
	if not _plane:
		_plane = PlaneMesh.new()
		# As long and wide as the cat, from its feet to its ears
		_plane.size = Vector2(0.8, 1.3)
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://game/characters/contact_shadow.gdshader")
		# It's on the ground, so whatever water is above that comes over it
		paint.render_priority = BELOW_WATER
		_plane.material = paint
	mesh = _plane
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## `rest` is how much of it lies or sits there, from 0 to 1, and leaning ahead makes the cat longer. `above` is how high it is
## over the ground, in metres, or below 0 where there's none.
func show_for(rest: float, lean: float, ground: Vector3, above: float) -> void:
	var near := 0.0 if above < 0.0 else 1.0 - clampf(above / HIGHEST, 0.0, 1.0)
	var strength := maxf(rest, STANDING * near if under_everyone else 0.0)
	visible = strength > 0.01
	if not visible: return
	if absf(strength - _strength) > 0.004:
		_strength = strength
		set_instance_shader_parameter(&"strength", strength * DARKEST)
	var long := smoothstep(0.2, 1.3, lean)
	var slope := Basis(Quaternion(Vector3.UP, ground))
	basis = slope * Basis.from_scale(Vector3(lerpf(WIDE, 1.0, rest), 1.0, lerpf(LONG, 0.6 + long * 0.4, rest)))
	position = slope * Vector3(0.0, 0.008, (0.1 + long * 0.26) * rest) - Vector3(0.0, maxf(above, 0.0), 0.0)
