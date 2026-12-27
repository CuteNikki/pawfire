extends SceneTree
# Compares the sky with what Pawfire's own code makes of it: godot --headless --path . --script tests/heaven.gd
# The numbers to compare with are from tools/compare/heaven.ts.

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
	print("Furthest off, as a share: ", worst)
	print("%d numbers are wrong" % wrong if wrong else "All as in Pawfire")
	quit(1 if wrong else 0)
