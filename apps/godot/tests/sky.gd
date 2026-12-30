extends "res://tests/checks.gd"
# Time, weather, seasons and rules, against what Pawfire says (tools/compare/sky.ts)

# Godot reads the last digit of some numbers in JSON a little differently.
# Moments and hours are far from 0, so the last digits may differ
const OFF := 1e-6

func run() -> void:
	var wanted: Dictionary = expected("sky")
	for one: Dictionary in wanted.randoms:
		var random := PawRandom.new(int(one.seed))
		for value: float in one.values: is_near(random.next(), value, "random %s" % one.seed)
	for day: Array in wanted.seasons: is_equal(Season.season_on(day[0], day[1], day[2]), day[3], "season on %s" % str(day))
	for one: Dictionary in wanted.weathers:
		for i: int in one.got.size(): is_equal(Weather.weather_at(one.weather, one.season, i * Weather.SPELL + 6000), one.got[i], "weather %d" % i)
	for one: Dictionary in wanted.lightning:
		var got := Weather.lightning_at({ seed = one.seed }, one.now)
		if one.got == null: is_true(got.is_empty(), "no lightning at %s" % one.now)
		else: is_close(got, one.got, "lightning at %s" % one.now)
	for one: Array in wanted.hours: is_near(CampTime.hour_in(one[0], one[1]), one[2], "hour in %s at %s" % [one[0], one[1]], OFF)
	for one: Array in wanted.rules: is_equal(GameRules.parse_rule(one[0], one[1]), one[2] if one[2] != null else {}, "rule %s %s" % [one[0], one[1]])
	for story: Dictionary in wanted.stories: tell(story)
	_moon()

# Its dark part is as solid as the lit one, or stars shine through it
func _moon() -> void:
	var code := FileAccess.get_file_as_string("res://game/sky/dome.gdshader")
	is_true(code.contains("color += stars(look) * (1.0 - full)"), "no stars in front of the moon")

func tell(story: Dictionary) -> void:
	var sky: Dictionary = story.first
	for step: Dictionary in story.steps:
		match step.kind:
			"correct": sky = CampSky.correct_sky(sky, step.now, step.today)
			"turn": sky = CampSky.turn_season(sky, step.now, step.today)
			"shift": sky = CampSky.shift_sky(sky, step.shift)
			_: sky = CampSky.change_sky(sky, step.event, step.now, step.today)
		var what := "%s %s" % [step.kind, step.event]
		is_close(sky, step.sky, what)
		is_equal(Weather.weather_at(sky.weather, sky.season.season, step.now), step.weather, "weather after " + what)
		is_near(CampTime.hour_at(sky.time, step.now), step.hour, "hour after " + what, OFF)
		is_near(CampTime.days_at(sky.time, step.now), step.days, "days after " + what, OFF)
		is_equal(CampTime.has_aurora(sky.time, step.now), step.aurora, "aurora after " + what)
		is_equal(CampTime.clock_time(CampTime.hour_at(sky.time, step.now)), step.clock, "clock after " + what)
		is_close(GameRules.rules_of(sky.time, sky.weather, sky.season), step.rules, "rules after " + what)

func is_close(got: Dictionary, wanted: Dictionary, what: String) -> void:
	is_equal(got.keys().size(), wanted.keys().size(), "parts of " + what)
	for part: String in wanted:
		var value: Variant = got.get(part)
		if value is Dictionary and wanted[part] is Dictionary: is_close(value, wanted[part], "%s of %s" % [part, what])
		elif Checked.is_number(value) and Checked.is_number(wanted[part]): is_near(value, wanted[part], "%s of %s" % [part, what], OFF)
		else: is_equal(value, wanted[part], "%s of %s" % [part, what])
