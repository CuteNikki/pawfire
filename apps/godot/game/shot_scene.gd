class_name ShotScene
extends Node3D
# What a scene for a picture needs, whichever part it's of: a camera where the picture is taken from, and the sun of Pawfire's noon
# until there's `game/sky`. Extend it, call `super()`, and add what is to be seen.

var camera := Camera3D.new()
var sun := DirectionalLight3D.new()

func _ready() -> void:
	add_child(camera)
	camera.near = 0.1
	camera.far = 600
	if Shot.is_taken(): Shot.aim(camera)
	else: camera.look_at_from_position(Vector3(2, 3, 8), Vector3.ZERO)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45
	sun.look_at_from_position(Vector3(0.3884, 0.7612, 0.5193) * 60.0, Vector3.ZERO)
	add_child(sun)
	add_child(Shot.new())
