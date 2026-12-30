extends "res://tests/checks.gd"
# What flies around is never darker than what it came from: godot --headless --path . --script tests/bright_bits.gd

const GROUND := "res://game/island/settled.gdshaderinc"
# The ground is up to this much brighter in places, see terrain.gdshader
const BRIGHTEST := 1.03

# Only writes down their colors
class Written extends Particles:
	var colors: Array[Color] = []
	func flake(_kind: StringName, _at: Vector3, color: Color, _speed: Vector3, _random: Rounds.Chance = null, _later := 0.0, _always := false, _big := 1.0) -> void: colors.append(color)
	func puff(_at: Vector3, color: Color, _size: float, _speed: Vector3, _random: Rounds.Chance = null, _later := 0.0) -> void: colors.append(color)

func run() -> void:
	_snow()

func _snow() -> void:
	var found := RegEx.create_from_string("SNOW = vec3\\((.*?), (.*?), (.*?)\\)").search(FileAccess.get_file_as_string(GROUND))
	var lies := Color(float(found.get_string(1)), float(found.get_string(2)), float(found.get_string(3))) * BRIGHTEST
	var particles := Written.new()
	var ways: Dictionary[String, Callable] = {
		"a step": particles.step.bind(Vector3.ZERO, 0.0, Particles.RUN, &"snow", 1.0, 1.0),
		"a landing": particles.thump.bind(Vector3.ZERO, &"snow", 1.0),
		"a snowball": particles.burst.bind(Vector3.ZERO, 1.0),
	}
	for what in ways:
		particles.colors.clear()
		for i in 20: ways[what].call()
		is_true(particles.colors.size() > 20, "%s throws up snow" % what)
		is_true(particles.colors.all(func(color: Color) -> bool: return color.r > lies.r and color.g > lies.g and color.b > lies.b), "what %s throws up isn't gray in front of the snow" % what)
	particles.free()
