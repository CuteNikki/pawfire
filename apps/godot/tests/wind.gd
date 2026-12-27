extends SceneTree
# The wind: the same for scripts and for shaders, for two who came at another time, and as hard as it should be. And what else the
# weather does to a camp: how high the fires burn, when they hiss and steam, and what's left of all that with less motion.

const WIND_SHADER := "res://game/sky/wind.gdshaderinc"
const FLAMES_SHADER := "res://game/island/flames.gdshader"
const SPOTS := 40
# The same for shaders and scripts up to this
const CLOSE := 1e-4
# How hard it blows: hardly at all on a clear day and in a storm, on average and at most
const CLEAR_MOST := 0.3
const STORM_AVERAGE := Vector2(0.7, 1.1)
const STORM_MOST := 1.6
# How much brighter than at its darkest the light of a fire may get, calm and in a storm
const CALM_FLICKERS := 1.55
const STORM_FLICKERS := 1.7
const ROUNDS := 3000

var right := 0
var wrong := 0
var random := RandomNumberGenerator.new()


func _initialize() -> void:
	random.seed = 5
	_compare_with_shader()
	_compare_two()
	_check_strength()
	_check_fires()
	_check_less_motion()
	print("%d right, %d wrong" % [right, wrong])
	quit(1 if wrong else 0)


func check(what: String, is_right: bool, found: Variant = "") -> void:
	if is_right: right += 1
	else:
		wrong += 1
		print("wrong: ", what, " ", found)


func _place() -> Vector3: return Vector3(random.randf_range(-80, 80), 0, random.randf_range(-80, 80))


func _weather(kind: String) -> WeatherNow:
	var weather := WeatherNow.new()
	weather.update(kind, 0.0)
	Wind.follow(weather)
	return weather


# Runs the shader's own lines as a script, so that every number, sign and way in there counts
func _shader_as_script() -> Object:
	var shader := FileAccess.get_file_as_string(WIND_SHADER)
	var lines := PackedStringArray(["extends RefCounted", "var wind := 0.0",
		"func dot(one: Vector2, other: Vector2) -> float: return one.dot(other)"])
	for found in RegEx.create_from_string("(?m)^const \\w+ (\\w+) = (.+);").search_all(shader):
		lines.append("const %s := %s" % [found.get_string(1), found.get_string(2)])
	for name: String in ["gust_at", "blows_at"]:
		var body := RegEx.create_from_string("float %s\\(vec2 at, float clock\\) \\{([^}]*)\\}" % name).search(shader)
		if not body: return null
		lines.append("func %s(at: Vector2, clock: float) -> float:" % name)
		for line in body.get_string(1).split(";", false):
			if line.strip_edges(): lines.append("\t" + line.strip_edges().replace("float ", "var "))
	var script := GDScript.new()
	script.source_code = "\n".join(lines).replace("vec2(", "Vector2(").replace("clamp(", "clampf(") + "\n"
	return script.new() if script.reload() == OK else null


func _compare_with_shader() -> void:
	var shader := _shader_as_script()
	check("the shader's wind can be read", shader != null)
	if not shader: return
	check("the shader's wind blows the same way", (shader.WIND_WAY as Vector2).is_equal_approx(Wind.WAY), shader.WIND_WAY)
	_weather("storm")
	shader.wind = Wind.strength
	var worst := 0.0
	var worst_blows := 0.0
	for i in SPOTS:
		var place := _place()
		var at := Vector2(place.x, place.z)
		# Whatever the computer's own clock says
		SharedTime.exact = random.randf_range(0.0, 1e6)
		worst = maxf(worst, absf(Wind.gust_at(place) - shader.gust_at(at, SharedTime.short())))
		worst_blows = maxf(worst_blows, (Wind.at(place) - shader.WIND_WAY * shader.blows_at(at, SharedTime.short())).length())
	check("shaders have the same gusts", worst < CLOSE, worst)
	check("it blows as hard in shaders", worst_blows < CLOSE, worst_blows)
	# Nothing jumps when their clock starts over
	check("gusts go on when the clock starts over", absf(shader.gust_at(Vector2(12, 7), 0.0) - shader.gust_at(Vector2(12, 7), SharedTime.STARTS_OVER)) < CLOSE)
	# What shaders are told
	var heaven := Heaven.new()
	heaven.weather = "storm"
	heaven.change_weather(0.0)
	check("shaders are told how hard it blows", heaven.values.get("wind", 0.0) == Wind.strength and Wind.strength > 0.0, heaven.values.get("wind"))
	check("shaders are told the server's time", heaven.values.get("air_time") == SharedTime.short(), heaven.values.get("air_time"))
	heaven.free()


# Someone who has been here for long, with a clock that ran a little fast, and someone who just came
func _compare_two() -> void:
	_weather("storm")
	var worst := 0.0
	for i in SPOTS:
		var now := random.randf_range(1e6, 9e8)
		var place := _place()
		SharedTime.exact = now / 1000.0 - 5.0 + 0.03
		for frame in 360: SharedTime.follow(now - 5000.0 + (frame + 1) * 1000.0 / 72.0, 1.0 / 72.0 * 1.0003)
		var first := Wind.at(place)
		SharedTime.exact = 0.0
		SharedTime.follow(now, 1.0 / 144.0)
		worst = maxf(worst, first.distance_to(Wind.at(place)))
	check("two feel the same wind", worst < 0.01, worst)


# How hard it blows on average and at most
func _blows() -> Vector2:
	var sum := 0.0
	var most := 0.0
	for i in ROUNDS:
		SharedTime.exact = random.randf_range(0.0, SharedTime.STARTS_OVER)
		var blows := Wind.at(_place()).length()
		sum += blows
		most = maxf(most, blows)
	return Vector2(sum / ROUNDS, most)


func _check_strength() -> void:
	_weather("clear")
	var clear := _blows()
	check("it's calm on a clear day, but not still", clear.y < CLEAR_MOST and clear.x > 0.0, clear)
	_weather("storm")
	var storm := _blows()
	check("a storm is one", storm.x > STORM_AVERAGE.x and storm.x < STORM_AVERAGE.y and storm.y < STORM_MOST, storm)
	var least := 1.0
	var most := 0.0
	for i in ROUNDS:
		SharedTime.exact = i * 0.5
		least = minf(least, Wind.gust_at(Vector3.ZERO))
		most = maxf(most, Wind.gust_at(Vector3.ZERO))
	check("there are gusts and lulls", least < 0.2 and most > 0.8, [least, most])


func _check_fires() -> void:
	var dry := Things.flames_height(0.0, 0.0)
	var wet := Things.flames_height(1.0, 0.0)
	var snowy := Things.flames_height(0.0, 1.0)
	check("fires burn lower in rain and in snow, but still burn", dry == 1.0 and wet > 0.5 and wet < 0.8 and snowy > 0.5 and snowy < 0.9, [dry, wet, snowy])

	var hissed := { rain = 0, snow = 0, clear = 0 }
	var is_same := true
	for turn in ROUNDS:
		var one := Hisses.at(3.0, -4.0, turn, 1.0, 0.0)
		var other := Hisses.at(3.0, -4.0, turn, 1.0, 0.0)
		is_same = is_same and [one.from, one.strength, one.turn, one.take, one.higher] == [other.from, other.strength, other.turn, other.take, other.higher]
		if one.strength > 0.0: hissed.rain += 1
		if Hisses.at(3.0, -4.0, turn, 0.0, 1.0).strength > 0.0: hissed.snow += 1
		if Hisses.at(3.0, -4.0, turn, 0.0, 0.0).strength > 0.0: hissed.clear += 1
	check("two hear and see the same hisses", is_same)
	check("fires hiss now and then", absf(float(hissed.rain) / ROUNDS - Hisses.IN_RAIN) < 0.05 and absf(float(hissed.snow) / ROUNDS - Hisses.IN_SNOW) < 0.05 and hissed.clear == 0, hissed)

	# The next round takes the place of the last one's steam
	var shader := FileAccess.get_file_as_string(FLAMES_SHADER)
	var number := func(name: String) -> float:
		var found := RegEx.create_from_string("const float %s = ([\\d.]+);" % name).search(shader)
		return found.get_string(1).to_float() if found else INF
	var steams: float = number.call("STEAMS") + number.call("STEAM_AFTER") * (Flames.PUFFS - 1)
	check("steam is gone before there can be more", Hisses.LATEST * Hisses.EVERY + steams < Hisses.EVERY, steams)


# How much brighter than at its darkest a fire gets
func _flickers(blow: float) -> float:
	var least := INF
	var most := 0.0
	for i in ROUNDS:
		var bright := Lamps.fire_flickers(i * 0.013, blow)
		least = minf(least, bright)
		most = maxf(most, bright)
	return most / least


# How fast rain falls sideways, at its slowest and at its fastest
func _rain_goes(weather: WeatherNow) -> Vector2:
	var precipitation := Precipitation.new()
	var least := INF
	var most := 0.0
	for i in 100:
		SharedTime.exact = i * 0.7
		precipitation.update(0.0, weather, Vector3.ZERO)
		var way: Vector3 = (precipitation.rain.material_override as ShaderMaterial).get_shader_parameter("velocity")
		var goes := Vector2(way.x, way.z).length()
		least = minf(least, goes)
		most = maxf(most, goes)
	precipitation.free()
	return Vector2(least, most)


func _check_less_motion() -> void:
	check("the light of a fire is calm", _flickers(0.0) < CALM_FLICKERS, _flickers(0.0))
	check("it's hardly less calm in a storm", _flickers(INF) < STORM_FLICKERS, _flickers(INF))
	var usual := _rain_goes(_weather("storm"))
	check("rain goes along with the gusts", usual.y > usual.x * 1.5, usual)
	var strength := Wind.strength
	WeatherNow.less_motion = true
	var even := _rain_goes(_weather("storm"))
	check("with less motion it falls evenly", even.x > 0.0 and is_equal_approx(even.x, even.y), even)
	check("with less motion there's less wind", is_equal_approx(Wind.strength, strength * Wind.CALMER) and Wind.CALMER < 0.5, Wind.strength)
	check("but what has to be the same for everyone stays", is_equal_approx(Wind.whole, strength), Wind.whole)
	WeatherNow.less_motion = false
