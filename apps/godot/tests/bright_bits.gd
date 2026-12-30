extends "res://tests/checks.gd"
# What flies around is never darker than what it came from: godot --headless --path . --script tests/bright_bits.gd

const GROUND := "res://game/island/settled.gdshaderinc"
# The ground is up to this much brighter in places, see terrain.gdshader
const BRIGHTEST := 1.03
# Small things in the air that aren't lit like the rest
const UNLIT: Array[String] = ["sky/rain", "sky/snow", "sky/spindrift", "sky/splash", "island/drop", "island/steam"]
# Of these, the ones that are snow
const SNOW: Array[String] = ["sky/snow", "sky/spindrift"]
const LAMPLIGHT := "res://game/sky/lamplight.gdshaderinc"
const LIGHT := "res://game/light.gdshaderinc"
# Small things in the air that are lit like the rest
const LIT: Array[String] = ["sky/puff", "sky/flake"]

# Only writes down their colors
class Written extends Particles:
	var colors: Array[Color] = []
	func flake(_kind: StringName, _at: Vector3, color: Color, _speed: Vector3, _random: Rounds.Chance = null, _later := 0.0, _always := false, _big := 1.0) -> void: colors.append(color)
	func puff(_at: Vector3, color: Color, _size: float, _speed: Vector3, _random: Rounds.Chance = null, _later := 0.0) -> void: colors.append(color)

func run() -> void:
	_snow()
	_by_a_fire()
	_close_to_a_flame()
	_snow_stays_white()
	_from_all_sides()
	_grass_stays_green()
	_on_a_string()
	await _through_fog()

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
		var light := _firelight(code, away)
		light /= maxf(maxf(light.r, maxf(light.g, light.b)) / most, 1.0)
		is_true(light.r > 0.5 and light.r <= most + 1e-5, "a flake %s m from a flame is lit, and not too much: %s" % [away, light.r])
		is_near(light.g / light.r, fire.g / fire.r, "a flake %s m from a flame has its hue" % away, 1e-5)
		is_true(light.g < 0.9, "a flake %s m from a flame isn't yellow: %s" % [away, light.g])
	is_true(code.contains("vec3 at_most(vec3 light) { return light / max(max(light.r, max(light.g, light.b)) / MOST, 1.0); }"), "the shader keeps the hue of what it returns")

func _firelight(code: String, away: float) -> Color:
	var gone := maxf(away, _number(code, "CLOSEST"))
	var left := maxf(1.0 - pow(gone / Lamps.FIRE_REACH, 4.0), 0.0)
	var light := Color(Lamps.FIRE_COLOR).srgb_to_linear() * (Lamps.FIRE_BRIGHT + 2.0 * Lamps.FIRE_FLICKERS) * left * left * pow(gone, -Lamps.FIRE_FADES) * _number(code, "CATCHES")
	return light

# A blizzard was beige all over the picture, even far from the fire. The same sum as in the shader again.
func _snow_stays_white() -> void:
	for what in SNOW:
		is_true(FileAccess.get_file_as_string("res://game/%s.gdshader" % what).contains("daylight + lamplight_in_snow(at)"), "%s gets less of the color of a fire" % what)
	var code := FileAccess.get_file_as_string(LAMPLIGHT)
	is_true(code.contains("mix(SNOW_TINT, 1.0, smoothstep(SNOW_GLOWS.x, SNOW_GLOWS.y, all.r))"), "the shader gives snow more color the closer it is to a flame")
	var glows := RegEx.create_from_string("SNOW_GLOWS = vec2\\((.*?), (.*?)\\)").search(code)
	var shares: Array[float] = []
	for away: float in [0.5, 1.0, 3.0, 8.0]: shares.append(lerpf(_number(code, "SNOW_TINT"), 1.0, smoothstep(float(glows.get_string(1)), float(glows.get_string(2)), _firelight(code, away).r)))
	is_near(shares[0], 1.0, "snow at a flame has all of its color", 0.05)
	is_true(shares[1] < shares[0], "a metre away it has less: %s" % shares[1])
	for i: int in [2, 3]: is_near(shares[i], 0.5, "further away it has half of it", 0.05)

# Snow thrown up next to a lantern was dark, as the light came from behind it or from the side
func _from_all_sides() -> void:
	var light := FileAccess.get_file_as_string(LIGHT)
	is_true(light.contains("towards = max(towards, CATCHES * in_air);"), "what's in the air is lit from all sides")
	is_near(_number(light, "CATCHES"), _number(FileAccess.get_file_as_string(LAMPLIGHT), "CATCHES"), "as much as what isn't lit like the rest", 1e-5)
	for what in LIT:
		var code := FileAccess.get_file_as_string("res://game/%s.gdshader" % what)
		var corners := code.find("void vertex()")
		is_true(code.contains("#define LAMBERT\n") and code.contains("#define IN_THE_AIR\n"), "%s is in the air" % what)
		is_true(corners >= 0 and code.substr(corners, code.find("void fragment()") - corners).contains("in_air = 1.0"), "%s says so for each corner" % what)

# The same sum as in the shader: next to a lantern, the light bits of grass were beige above the dark green
func _grass_stays_green() -> void:
	var light := FileAccess.get_file_as_string(LIGHT)
	is_true(light.contains("falls = mix(falls, GREEN_LIGHT * dot(falls, vec3(0.3, 0.6, 0.1)), stays_green);"), "a lamp has another color for what's green")
	var found := RegEx.create_from_string("GREEN_LIGHT = vec3\\((.*?), (.*?), (.*?)\\)").search(light)
	var warm := Color(float(found.get_string(1)), float(found.get_string(2)), float(found.get_string(3)))
	is_true(warm.r > warm.b, "still a warm one")
	for what in LIT: is_true(FileAccess.get_file_as_string("res://game/%s.gdshader" % what).contains("green_of(COLOR.rgb)"), "%s is asked whether it's green" % what)
	var lamp := Color(Lamps.LAMP_COLOR).srgb_to_linear()
	var gray := lamp.r * 0.3 + lamp.g * 0.6 + lamp.b * 0.1
	for one: Array in [[Color(Particles.BLADE), true, "a blade"], [Color(Particles.DUST[&"grass"]), true, "the dust of grass"], [Particles.SNOW, false, "snow"], [Color(Particles.DUST[&"dirt"]), false, "dirt"], [Color(Particles.DUST[&"sand"]), false, "sand"]]:
		var color: Color = one[0] if one[0] == Particles.SNOW else one[0].srgb_to_linear()
		var green := clampf((1.0 - maxf(color.r, color.b) / color.g) / _number(light, "GREEN"), 0.0, 1.0)
		is_equal(green, float(one[1]), "%s is %sgreen" % [one[2], "" if one[1] else "not "])
		var lit := color * lamp.lerp(warm * gray, green)
		is_equal(lit.g > lit.r, one[1], "%s by a lantern" % one[2])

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

# Lights on a string that's seen along its way are all in one place, and were one white spot. The same sum as in the shader again, with
# the brightest that a glow is.
func _on_a_string() -> void:
	var code := FileAccess.get_file_as_string("res://game/island/lights.gdshader")
	var covers := _number(code, "COVERS") if "const float COVERS" in code else 0.0
	is_true(code.contains("max(around.r, max(around.g, around.b)) * COVERS"), "a glow covers some of what's behind it")
	for name in ["#ff8a2b", "#a865ff", "#5ad1ff"]:
		var glow := (Color(name).srgb_to_linear() * 0.5).linear_to_srgb()
		var seen := Color(0.05, 0.07, 0.2)
		var most := maxf(glow.r, maxf(glow.g, glow.b)) * covers
		for i in 20:
			seen = Color(glow.r + seen.r * (1.0 - most), glow.g + seen.g * (1.0 - most), glow.b + seen.b * (1.0 - most)).clamp(Color.BLACK, Color.WHITE)
			if i == 0: is_true(seen.s > 0.35, "one light of %s has its color" % name)
		is_true(seen.s > 0.2, "20 of them in one place still do, and aren't white: %s" % seen)

# Fog swallows what's as far away as the lighthouse from the dock, but not its glow. All other lights are lost in there.
func _through_fog() -> void:
	var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
	var lamps := Lamps.new()
	var spots := SpotLights.new()
	for node: Node in [lamps, spots]: root.add_child(node)
	await spots.make(land, lamps, Pause.new(INF))
	var tower: Prop = land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"lighthouse")[0]
	var dock := INF
	for deck in land.decks: if deck.kind == &"dock": dock = minf(dock, Vector2(deck.x - tower.x, deck.z - tower.z).length())
	is_true(dock > Heaven.FOG_FAR, "the closest dock is too far from the lighthouse to see it in fog: %.0f m" % dock)
	var numbers := spots.lights.multimesh.buffer
	var through := 0
	for i in range(0, numbers.size(), FairyLights.EACH):
		var until := numbers[i + 2]
		if until == 0.0: continue
		through += 1
		is_true(Vector2(numbers[i + 3] - tower.x, numbers[i + 11] - tower.z).length() < 1.0, "it's the lighthouse that shines through")
		is_true(1.0 - smoothstep(Heaven.FOG_NEAR, maxf(Heaven.FOG_FAR, until), dock) > 0.4, "a good part of its glow gets to the dock")
		is_true(until < Heaven.CLEAR_FAR, "on a clear night it's like before")
	is_equal(through, 1, "and nothing else")
	is_true(FileAccess.get_file_as_string("res://game/island/lights.gdshader").contains("max(haze_far, MODEL_MATRIX[2].x)"), "the shader goes by that")
	for node: Node in [lamps, spots]: node.queue_free()
