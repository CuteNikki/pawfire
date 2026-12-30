extends SceneTree
# Compares the sky with what the first Pawfire's own code made of it: godot --headless --path . --script tests/heaven.gd

const EXPECTED := "res://tests/expected/heaven.json"
# How far off a number may be, as a share of 1 or of itself if it's larger
const CLOSE := 2e-5
const STEP := 0.1

var worst := {}
var wrong := 0

func check(where: String, name: String, mine: Variant, theirs: Variant) -> void:
	var values: Array = [mine]
	if mine is Color: values = [mine.r, mine.g, mine.b]
	elif mine is Vector3: values = [mine.x, mine.y, mine.z]
	elif mine is Array: values = mine
	var wanted: Array = theirs if theirs is Array else [theirs]
	for i in wanted.size():
		var off := absf(values[i] - wanted[i]) / maxf(1.0, absf(wanted[i]))
		worst[name] = maxf(worst.get(name, 0.0), off)
		if off <= CLOSE: continue
		wrong += 1
		if wrong < 20: print("%s: %s is %s instead of %s" % [where, name, values, wanted])

func look(where: String, heaven: Heaven, eye: Vector3, wanted: Dictionary) -> void:
	var day := heaven.daylight
	var light := day.light
	# As they are set for the shaders
	heaven.set_light()
	heaven.set_haze(eye.y)
	heaven.place_islands(eye)
	var mine := {
		sun = heaven.values.sun_light, way = day.source, above = heaven.values.air_above, below = heaven.values.air_below, fog = heaven.values.haze_color,
		near = heaven.values.haze_near, far = heaven.values.haze_far, dark = heaven.dark,
		top = light.colors[Daylight.TOP], middle = light.colors[Daylight.MIDDLE], horizon = light.colors[Daylight.HORIZON], glow = light.colors[Daylight.SUN],
		to_sun = day.sun, to_moon = day.moon, tint = day.tint, mirror = day.mirror,
		islands = heaven.islands_material.get_shader_parameter("color"),
	}
	for name: String in mine: check(where, name, mine[name], wanted[name])

func _initialize() -> void:
	await process_frame
	_begins_in_winter()
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXPECTED))
	for moment: Dictionary in expected.moments:
		var heaven := Heaven.new()
		var now := heaven.weather_now
		now.update(moment.weather, 0, moment.ago, 0.5)
		heaven.daylight.update(moment.hour, 0, now.overcast, now.gloom, now.flash)
		look("%s at %s" % [moment.weather, moment.hour], heaven, Vector3(0, moment.height, 0), moment)
		heaven.free()
	var heaven := Heaven.new()
	var i := 0
	for step: Dictionary in expected.steps:
		var now := heaven.weather_now
		if step.i < i: i = 0
		while i <= step.i:
			now.update(step.weather, STEP, i * 50, 0.3, false, 0.92 if step.lies else 0.0, step.lies and i < 10)
			var clear := 1.0 - now.overcast
			# Pawfire looks at how dark it was before for the aurora
			heaven.daylight.update(step.hour, STEP, now.overcast, now.gloom, now.flash)
			heaven.curtains.update(smoothstep(0.7, 1.0, heaven.dark) * clear, STEP)
			i += 1
		var where := "%s after %s steps" % [step.weather, step.i]
		look(where, heaven, Vector3(0, 3, 0), step)
		check(where, "aurora", heaven.curtains.strength, step.aurora)
		check(where, "now", [now.overcast, now.gloom, now.haze, now.rain, now.snow, now.wind], step.now)
		check(where, "settled", [now.snow_cover, now.wetness, now.puddles], step.settled)
		check(where, "bolt", now.bolt, step.bolt)
		check(where, "flash", now.flash, step.flash)
	heaven.free()
	live_through_days()
	_burn_out()
	print("Furthest off, as a share: ", worst)
	print("%d numbers are wrong" % wrong if wrong else "All as in Pawfire")
	quit(1 if wrong else 0)

# Everything goes on by the camp's clock, in all weathers and seasons, and only what has its time is there
func live_through_days() -> void:
	var random := PawRandom.new(5)
	var sky := CampSky.open_sky(0, 0, random.next)
	var camera := Camera3D.new()
	var heaven := Heaven.new()
	root.add_child(camera)
	root.add_child(heaven)
	heaven.settle(Land.new(&"small", 1))
	var frames := 0
	var spent := 0
	for season in Season.SEASONS:
		for weather in Weather.WEATHERS + ["go"]:
			sky = CampSky.change_sky(sky, { type = "season", change = season }, frames * 1000.0, 0)
			sky = CampSky.change_sky(sky, { type = "weather", change = weather }, frames * 1000.0, 0)
			for i in 40:
				frames += 1
				var now := frames * 1000.0
				heaven.follow(sky, now)
				var start := Time.get_ticks_usec()
				SharedTime.exact += STEP; heaven.update(STEP, Vector3(i * 0.1, 1, 0), camera)
				spent += Time.get_ticks_usec() - start
				if weather != "go": expect(heaven.weather == weather, "%s is %s" % [weather, heaven.weather])
				expect(absf(heaven.hour - CampTime.hour_at(sky.time, now)) < CLOSE, "the hour in " + season)
			expect((heaven.fireworks != null) == (season == "newyear") and (heaven.hearts != null) == (season == "valentines"), "what there is in " + season)
			if weather in ["snow", "blizzard"]: expect(heaven.precipitation.snow.visible, "snow in %s, %s" % [season, weather])
			if weather in ["rain", "storm"]: expect(heaven.precipitation.rain.visible, "rain in %s, %s" % [season, weather])
	var other := Heaven.new()
	for heaven_there: Heaven in [heaven, other]: heaven_there.follow(sky, 12345678.0)
	expect(heaven.lightning == other.lightning and heaven.aurora == other.aurora, "everyone sees the same")
	other.free()
	print("%d updates, %.2f ms each" % [frames, spent / 1000.0 / frames])
	heaven.free()
	camera.free()

func expect(is_right: bool, what: String) -> void:
	if is_right: return
	wrong += 1
	if wrong < 20: print("Wrong: ", what)

# Whoever starts the game in winter finds the snow that's always there then, rather than seeing it come
func _begins_in_winter() -> void:
	var heaven := Heaven.new()
	var sky := CampSky.open_sky(0.0, 0.0, func() -> float: return 0.5)
	heaven.follow(sky, 0.0, { season = "winter", weather = "clear" })
	heaven.change_weather(1.0 / 60)
	check("the first moment of winter", "snow", heaven.weather_now.snow_cover, Heaven.WINTER_SNOW)
	heaven.free()

# When New Year is over, what's in the air burns out, and nothing goes up anymore
func _burn_out() -> void:
	var camera := Camera3D.new()
	var heaven := Heaven.new()
	root.add_child(camera)
	root.add_child(heaven)
	var sky := CampSky.open_sky(0.0, 0.0, func() -> float: return 0.5)
	var clock := [100000.0]
	var goes_on := func(season: String, seconds: float) -> void:
		for i in roundi(seconds / STEP):
			clock[0] += STEP * 1000.0
			heaven.follow(sky, clock[0], { season = season, hour = 0.0, weather = "clear" })
			heaven.update(STEP, Vector3.ZERO, camera)
	goes_on.call("newyear", 10.0)
	var ended: float = clock[0] + STEP * 1000.0
	expect(heaven.fireworks.rockets.any(func(one: Fireworks.Rocket) -> bool: return one.at < ended), "some are in the air")
	goes_on.call("christmas", 0.2)
	expect(heaven.fireworks != null and heaven.fireworks.rockets.size() > 0, "they burn out")
	expect(heaven.fireworks == null or heaven.fireworks.rockets.all(func(one: Fireworks.Rocket) -> bool: return one.at < ended), "no new ones once it's over")
	goes_on.call("newyear", 0.2)
	expect(heaven.fireworks != null and heaven.fireworks.rockets.all(func(one: Fireworks.Rocket) -> bool: return one.at < ended or one.at >= ended + 200.0), "none in the middle of the sky when it goes on after all")
	goes_on.call("newyear", 5.0)
	expect(heaven.fireworks.rockets.any(func(one: Fireworks.Rocket) -> bool: return one.at >= ended + 200.0), "and new ones go up")
	goes_on.call("christmas", 9.0)
	expect(heaven.fireworks == null, "nothing is left after that")
	goes_on.call("newyear", 5.0)
	heaven.arrive()
	goes_on.call("christmas", STEP)
	expect(heaven.fireworks == null, "nor of those of another camp")
	goes_on.call("newyear", 5.0)
	goes_on.call("christmas", STEP)
	heaven.update(STEP, Vector3.ZERO, camera)
	expect(heaven.fireworks == null, "nor in the menu, where the clock stands still")
	heaven.free()
	camera.free()
