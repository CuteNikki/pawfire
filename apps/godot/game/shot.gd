class_name Shot
extends Node
# Holds the camera still for a picture that tools/shot/godot.ts takes, and says when it's time

static var spec: Dictionary = read()

static func read() -> Dictionary:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shot="): return JSON.parse_string(argument.trim_prefix("--shot="))
	return {}

static func is_taken() -> bool: return not spec.is_empty()

static func point(numbers: Array) -> Vector3: return Vector3(numbers[0], numbers[1], numbers[2])

# Puts a camera where the picture is taken from
static func aim(camera: Camera3D) -> void:
	camera.fov = spec.fov
	camera.look_at_from_position(point(spec.camera), point(spec.at))

func _ready() -> void:
	if not is_taken(): return
	await get_tree().create_timer(spec.wait).timeout
	print("SHOT")
