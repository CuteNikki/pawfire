class_name CampSky
# packages/shared/src/sky/sky.ts: what time, weather and season it is at a camp, and how they go on. Never changed, only replaced:
# { time, weather, season, seasonStart: which of the camp's days the season began on }.
# `now` is the camp's clock in ms, and `today` the calendar's.

# When northern lights are at their best
const AURORA_HOUR := 23.0

# What it's like when a camp opens
static func open_sky(now: float, today: float, random: Callable = randf) -> Dictionary:
	var new_seed := func() -> int: return floori(random.call() * 2147483648.0)
	return {
		time = { hour = CampTime.MORNING, since = now, moves = true, length = CampTime.DAY_LENGTH, zone = null, seed = new_seed.call() },
		weather = { picked = null, seed = new_seed.call(), length = Weather.SPELL, spell = 0, since = now, auroras = "rare" },
		season = { season = Season.season_now(today), moves = true, days = null },
		seasonStart = 0,
	}

# `event` is one of the messages that change it: "time", "weather", "season" or "rule"
static func change_sky(sky: Dictionary, event: Dictionary, now: float, today: float) -> Dictionary:
	match event.type:
		"time": return sky.merged({ time = CampTime.change_time(sky.time, event, now, today) }, true)
		"weather": return with_weather(sky, event.change, now, today)
		"season": return with_season(sky, event.change, now, today)
		"rule": return with_rule(sky, event.rule, event.value, now, today)
	return sky

static func with_weather(sky: Dictionary, change: String, now: float, today: float) -> Dictionary:
	var weather: Dictionary = sky.weather
	if change == "aurora":
		return sky.merged({
			time = CampTime.change_time(sky.time, { hour = AURORA_HOUR, aurora = true }, now, today),
			weather = weather.merged({ picked = "clear", auroras = "rare" if weather.auroras == "never" else weather.auroras }, true),
		}, true)
	var picked: Variant = change
	if change == "go": picked = null
	elif change == "stop": picked = Weather.weather_at(weather, sky.season.season, now)
	return sky.merged({ weather = weather.merged({ picked = picked }, true) }, true)

static func with_season(sky: Dictionary, change: String, now: float, today: float) -> Dictionary:
	var season: String = sky.season.season
	var days: Variant = sky.season.days
	var season_start := CampTime.days_at(sky.time, now)
	if change != "go":
		return sky.merged({ seasonStart = season_start, season = { season = season if change == "stop" else change, moves = false, days = days } }, true)
	# With days of its own, a camp goes on from the season it has
	return sky.merged({ seasonStart = season_start, season = { season = Season.season_now(today) if days == null else season, moves = true, days = days } }, true)

static func with_rule(sky: Dictionary, rule: String, value: Variant, now: float, today: float) -> Dictionary:
	match rule:
		"timeCycle": return sky.merged({ time = CampTime.change_time(sky.time, { moves = value }, now, today) }, true)
		"dayMinutes": return sky.merged({ time = CampTime.change_time(sky.time, { length = value * GameRules.MINUTE }, now, today) }, true)
		"weatherCycle": return with_weather(sky, "go" if value else "stop", now, today)
		"weatherMinutes": return sky.merged({ weather = Weather.set_spells(sky.weather, value * GameRules.MINUTE, now) }, true)
		"auroras": return sky.merged({ weather = sky.weather.merged({ auroras = value }, true) }, true)
		"seasonDays":
			var next := sky.merged({ season = sky.season.merged({ days = value }, true) }, true)
			return with_season(next, "go", now, today) if next.season.moves else next
		"seasonCycle": return with_season(sky, "go" if value else "stop", now, today)
	return sky

# Keeps the clock right while it follows a real one
static func correct_sky(sky: Dictionary, now: float, today: float) -> Dictionary:
	var time := CampTime.correct_time(sky.time, now, today)
	return sky if is_same(time, sky.time) else sky.merged({ time = time }, true)

# Goes on to the next season once its day has come
static func turn_season(sky: Dictionary, now: float, today: float) -> Dictionary:
	var last: String = sky.season.season
	var days: Variant = sky.season.days
	if not sky.season.moves: return sky
	var day := CampTime.days_at(sky.time, now)
	var season := last
	if days == null: season = Season.season_now(today)
	elif day >= sky.seasonStart + days: season = Season.season_after(last)
	return sky if season == last else sky.merged({ season = { season = season, moves = true, days = days }, seasonStart = day }, true)

# The same sky on another clock that is `shift` ms ahead
static func shift_sky(sky: Dictionary, shift: float) -> Dictionary:
	return sky.merged({
		time = sky.time.merged({ since = sky.time.since + shift }, true),
		weather = sky.weather.merged({ since = sky.weather.since + shift }, true),
	}, true)
