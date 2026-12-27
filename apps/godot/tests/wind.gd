extends SceneTree
# The wind: the same formula for scripts and for shaders, and the same gusts for two who came at another time

const SPOTS := 40

func _initialize() -> void:
	var wrong := 0
	var shader := FileAccess.get_file_as_string("res://game/sky/wind.gdshaderinc")
	var script := FileAccess.get_file_as_string("res://game/sky/wind.gd")
	# Every number of the shader's gust is in the script's, in the same order
	var numbers := RegEx.create_from_string("\\d+\\.\\d+")
	var of := func(text: String, name: String) -> Array:
		var from := text.find(name)
		var part := text.substr(from, text.find("0.0, 1.0)", from) - from)
		return numbers.search_all(part).map(func(one: RegExMatch) -> String: return one.get_string())
	var in_shader: Array = of.call(shader, "float gust_at")
	var in_script: Array = of.call(script, "static func gust_at")
	if in_shader != in_script or in_shader.size() < 12:
		wrong += 1
		print("different numbers: ", in_shader, " ", in_script)
	# Someone who has been here for long, with a clock that ran a little fast, and someone who just came
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var weather := WeatherNow.new()
	weather.wind = 1.0
	weather.snow = 1.0
	Wind.follow(weather)
	var worst := 0.0
	var least := 1.0
	var most := 0.0
	for i in SPOTS:
		var now := random.randf_range(1e6, 9e8)
		var place := Vector3(random.randf_range(-80, 80), 0, random.randf_range(-80, 80))
		SharedTime.exact = now / 1000.0 - 5.0 + 0.03
		for frame in 360: SharedTime.follow(now - 5000.0 + (frame + 1) * 1000.0 / 72.0, 1.0 / 72.0 * 1.0003)
		var first := Wind.at(place)
		SharedTime.exact = 0.0
		SharedTime.follow(now, 1.0 / 144.0)
		worst = maxf(worst, first.distance_to(Wind.at(place)))
		least = minf(least, Wind.gust_at(place))
		most = maxf(most, Wind.gust_at(place))
	if worst > 0.01:
		wrong += 1
		print("two see another wind: ", worst)
	if least > 0.3 or most < 0.7:
		wrong += 1
		print("hardly any gusts: ", least, " to ", most)
	# Nothing jumps when the clock of the shaders starts over
	SharedTime.exact = SharedTime.STARTS_OVER * 3 - 0.001
	var before := Wind.gust_at(Vector3(12, 0, 7))
	SharedTime.exact += 0.002
	if absf(before - Wind.gust_at(Vector3(12, 0, 7))) > 0.01:
		wrong += 1
		print("it jumps")
	print("%d right, %d wrong, two screens differ by %.4f at most, gusts from %.2f to %.2f" % [4 - wrong, wrong, worst, least, most])
	quit(1 if wrong else 0)
