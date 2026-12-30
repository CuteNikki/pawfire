class_name SkySettings
extends UiView
# What it's like at a camp, and how it goes on: the same as the commands do. Props: sky, now(): the clock it goes by, in ms,
# is_patient: waits for the slider to rest, for a camp where everyone hears about it, change(event), about

# How often the clock and the weather are read, in seconds
const TICK := 0.5
# How long the slider has to rest before everyone gets the new time, as the arrow keys go there step by step
const RESTS := 0.4
# In hours
const QUARTER := 0.25
const DAYS: Array[String] = ["never", "10", "20", "40", "60", "real"]
const SPELLS: Array[String] = ["never", "2", "5", "20"]
const YEARS: Array[String] = ["never", "calendar", "1", "3", "7"]

# Where the slider was moved to, until the camp has a new time
var _picked := -1.0
var _before := {}
var _rests := Timer.new()

func _init() -> void:
	_rests.one_shot = true
	_rests.timeout.connect(_send)
	tree_exiting.connect(func() -> void: if not _rests.is_stopped(): _send())

func mounted() -> void:
	add_child(_rests, false, INTERNAL_MODE_BACK)
	watch_screen()

func _send() -> void:
	_rests.stop()
	props.change.call({ type = "time", hour = _picked })

func _pick_hour(hour: float) -> void:
	_picked = hour
	_before = props.sky.time
	if props.is_patient: _rests.start(RESTS)
	else: _send()
	rerender()

func _change(events: Array) -> void: for event: Dictionary in events: props.change.call(event)

func _pick_day(picked: String) -> void:
	if picked == "never": _change([{ type = "time", moves = false }])
	elif picked == "real": _change([{ type = "time", zone = DeviceZone.find() }])
	else: _change([{ type = "rule", rule = "dayMinutes", value = picked.to_int() }] + ([] if props.sky.time.moves else [{ type = "time", moves = true }]))

func _pick_spell(picked: String) -> void:
	if picked == "never": _change([{ type = "weather", change = "stop" }])
	else: _change([{ type = "rule", rule = "weatherMinutes", value = picked.to_int() }] + ([] if props.sky.weather.picked == null else [{ type = "weather", change = "go" }]))

func _pick_year(picked: String) -> void:
	if picked == "never": _change([{ type = "season", change = "stop" }])
	else: _change([{ type = "rule", rule = "seasonDays", value = null if picked == "calendar" else picked.to_int() }] + ([] if props.sky.season.moves else [{ type = "season", change = "go" }]))

# What to know about a value that isn't there to pick, as commands can set any other
static func _other(value: String, options: Array[String], name: String) -> String: return "" if value in options else "It's %s now, set with a command." % name

func render() -> Variant:
	var sky: Dictionary = props.sky
	var time: Dictionary = sky.time
	var rules := GameRules.rules_of(time, sky.weather, sky.season)
	var day := "never" if not time.moves else "real" if time.zone else Texts.of_number(rules.dayMinutes)
	var spell := Texts.of_number(rules.weatherMinutes) if rules.weatherCycle else "never"
	var year := "never" if not sky.season.moves else "calendar" if sky.season.days == null else Texts.of_number(sky.season.days)
	var hour := _picked if _picked >= 0 and is_same(_before, time) else CampTime.hour_at(time, props.now.call())
	var about_day := _other(day, DAYS, Texts.of_number(rules.dayMinutes) + " min")
	if not about_day: about_day = "Real time is the time in %s." % CampTime.place_of(time.zone) if time.zone else "Real time is the time where you live."
	return [Rows.group("", [
		Rows.slider_row("Time", hour, { least = 0, most = CampTime.HOURS - QUARTER, step = QUARTER }, CampTime.clock_time(hour), _pick_hour),
		Rows.pick_row("A day takes", { "never": "Stopped", "10": "10 min", "20": "20 min", "40": "40 min", "60": "1 hour", "real": "Real time" }, DAYS, day, _pick_day, about_day),
		Rows.pick_row("Weather", ViewSettings.WEATHERS, Weather.WEATHERS, Weather.weather_at(sky.weather, sky.season.season, props.now.call()), func(picked: String) -> void: _change([{ type = "weather", change = picked }])),
		Rows.pick_row("New weather every", { "never": "Never", "2": "2 min", "5": "5 min", "20": "20 min" }, SPELLS, spell, _pick_spell, _other(spell, SPELLS, Texts.of_number(rules.weatherMinutes) + " min")),
		Rows.pick_row("Season", ViewSettings.season_names(), Season.SEASONS, sky.season.season, func(picked: String) -> void: _change([{ type = "season", change = picked }])),
		Rows.pick_row("New season every", { "never": "Never", "calendar": "Calendar", "1": "1 day", "3": "3 days", "7": "7 days" }, YEARS, year, _pick_year, _other(year, YEARS, year + " days")),
		Rows.pick_row("Northern lights", { "rare": "Rare", "always": "Every night", "never": "Never" }, Weather.AURORAS, sky.weather.auroras, func(picked: String) -> void: _change([{ type = "rule", rule = "auroras", value = picked }])),
	], { &"about": H.text(props.about, &"Muted") }), H.every(TICK, rerender)]
