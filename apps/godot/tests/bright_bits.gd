extends "res://tests/checks.gd"
# What flies around is never darker than what it came from: godot --headless --path . --script tests/bright_bits.gd

const GROUND := "res://game/island/settled.gdshaderinc"
# The ground is up to this much brighter in places, see terrain.gdshader
const BRIGHTEST := 1.03
# Small things in the air that aren't lit like the rest
const UNLIT: Array[String] = ["sky/rain", "sky/snow", "sky/spindrift", "sky/splash", "island/drop", "island/steam"]
const LAMPLIGHT := "res://game/sky/lamplight.gdshaderinc"

# Only writes down their colors
class Written extends Particles:
	var colors: Array[Color] = []
	func flake(_kind: StringName, _at: Vector3, color: Color, _speed: Vector3, _random: Rounds.Chance = null, _later := 0.0, _always := false, _big := 1.0) -> void: colors.append(color)
	func puff(_at: Vector3, color: Color, _size: float, _speed: Vector3, _random: Rounds.Chance = null, _later := 0.0) -> void: colors.append(color)

func run() -> void:
	_snow()
	_by_a_fire()
	_close_to_a_flame()

# At night they'd be dark specks in front of a fire that only the ground knows about. Once for each corner is enough for them, and for
# each pixel would cost too much.
func _by_a_fire() -> void:
	for what in UNLIT:
		var code := FileAccess.get_file_as_string("res://game/%s.gdshader" % what)
		var corners := code.find("void vertex()")
		var pixels := code.find("void fragment()")
		is_true(corners >= 0 and code.substr(corners, pixels - corners).contains("daylight + lamplight"), "%s is lit by a fire as well as by the day" % what)
		is_true(not code.substr(pixels).contains("lamplight"), "%s doesn't look for fires at every pixel" % what)

# The same sum as in the shader, with its own numbers: however close to a flame, a flake is as orange as that, or red and green both go past
# what a screen shows and it looks yellow
func _close_to_a_flame() -> void:
	var code := FileAccess.get_file_as_string(LAMPLIGHT)
	var most := _number(code, "MOST")
	var fire := Color(Lamps.FIRE_COLOR).srgb_to_linear()
	for away: float in [0.0, 0.5, 1.0, 3.0]:
		var gone := maxf(away, _number(code, "CLOSEST"))
		var left := maxf(1.0 - pow(gone / Lamps.FIRE_REACH, 4.0), 0.0)
		var light := fire * (Lamps.FIRE_BRIGHT + 2.0 * Lamps.FIRE_FLICKERS) * left * left * pow(gone, -Lamps.FIRE_FADES) * _number(code, "CATCHES")
		light /= maxf(maxf(light.r, maxf(light.g, light.b)) / most, 1.0)
		is_true(light.r > 0.5 and light.r <= most + 1e-5, "a flake %s m from a flame is lit, and not too much: %s" % [away, light.r])
		is_near(light.g / light.r, fire.g / fire.r, "a flake %s m from a flame has its hue" % away, 1e-5)
		is_true(light.g < 0.9, "a flake %s m from a flame isn't yellow: %s" % [away, light.g])
	is_true(code.contains("return light / max(max(light.r, max(light.g, light.b)) / MOST, 1.0);"), "the shader keeps the hue of what it returns")

func _number(code: String, name: String) -> float: return float(RegEx.create_from_string("const float %s = (.*?);" % name).search(code).get_string(1))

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
