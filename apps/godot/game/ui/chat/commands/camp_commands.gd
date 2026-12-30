class_name CampCommands
# How a camp is, which everyone can ask, and those who look after it can change

const NOW := {
	clear = "It's clear", cloudy = "It's cloudy", rain = "It's raining", storm = "There's a thunderstorm", fog = "It's foggy",
	snow = "It's snowing", blizzard = "There's a blizzard",
}
const STAYS := ", and stays that way"

# What the weather can be, and whether it changes by itself
const SKIES := {
	clear = "Sun, or stars",
	cloudy = "Mostly clouds",
	rain = "Better get into a tent",
	storm = "Rain and lightning",
	fog = "Can't see far",
	snow = "It settles on everything",
	blizzard = "Snow, and a storm that howls",
	aurora = "A clear night with northern lights",
	stop = "It stays what it is",
	go = "It comes and goes by itself",
}

static func all() -> Array[Command]: return [
	Command.new("camp-moderator", [], "They help with this camp only, or not anymore", { rank = Command.OWNER, options = [PersonOption.new()], run = _ask_moderator }),
	Command.new("time", [], "What time it is, or changes it", {
		example = "night, 18:30, Berlin", rank = Command.TEAM, needs_line = true, options = [TimeOption.new({ is_optional = true })],
		ask = _tell_time, run = func(asked: Dictionary) -> void: Ui.game.change_sky({ type = "time" }.merged(asked.change)),
	}),
	Command.new("weather", [], "What the weather is, or changes it", {
		example = "rain, aurora, stop, go", rank = Command.TEAM, needs_line = true, options = [WordOption.new(&"change", SKIES, { is_optional = true })],
		ask = _tell_weather, run = func(asked: Dictionary) -> void: Ui.game.change_sky({ type = "weather", change = asked.change }),
	}),
	Command.new("season", [], "Which season it is, or changes it", {
		example = "fall, winter, stop, go", rank = Command.TEAM, needs_line = true, options = [WordOption.new(&"change", _seasons(), { is_optional = true })],
		ask = _tell_season, run = func(asked: Dictionary) -> void: Ui.game.change_sky({ type = "season", change = asked.change }),
	}),
	Command.new("gamerules", ["gamerule"], "What changes by itself, and how fast", {
		example = "dayMinutes 40", rank = Command.TEAM, needs_line = true, options = [RuleOption.new({ is_optional = true }), RuleValueOption.new({ is_optional = true })],
		ask = _tell_rules, run = func(asked: Dictionary) -> void: Ui.game.change_sky({ type = "rule" }.merged(asked.change)),
	}),
	Command.new("seed", [], "Which island this is, or goes to another one", { example = "new, 123456", rank = Command.OWNER, needs_line = true, options = [SeedOption.new({ is_optional = true })], ask = _tell_seed, run = _set_seed }),
]

static func _seasons() -> Dictionary:
	var words := {}
	for season in Season.SEASONS: words[season] = SeasonWords.WORDS[season].about
	return words.merged({ stop = "It stays what it is", go = "It changes by itself" })

static func _ask_moderator(asked: Dictionary) -> void:
	var is_helping := UiState.the.camp_rank(asked.to.id) == CampTeam.CAMP_MODERATOR
	UiState.the.change({ &"asking": { about = "drop-camp-moderator" if is_helping else "camp-moderator", id = asked.to.id, name = asked.to.name } })

static func _sky() -> Dictionary: return UiState.the.camp.get("sky", {})

static func _tell_time(_asked: Dictionary) -> void:
	var time: Dictionary = _sky().get("time", {})
	if time: ChatTalk.tell("It's " + CampTime.clock_time(CampTime.hour_at(time, Ui.game.now())) + (", as in " + CampTime.place_of(time.zone) if time.zone else "" if time.moves else STAYS))

static func _tell_weather(_asked: Dictionary) -> void:
	var sky := _sky()
	if sky: ChatTalk.tell(NOW[Weather.weather_at(sky.weather, sky.season.season, Ui.game.now())] + (STAYS if sky.weather.picked else ""))

static func _tell_season(_asked: Dictionary) -> void:
	var season: Dictionary = _sky().get("season", {})
	if season: ChatTalk.tell(SeasonWords.WORDS[season.season].now + ("" if season.moves else STAYS))

# One rule, or all of them
static func _tell_rules(asked: Dictionary) -> void:
	var sky := _sky()
	if not sky: return
	var rules := GameRules.rules_of(sky.time, sky.weather, sky.season)
	for one: String in [asked.rule] if asked.rule else GameRules.RULE_NAMES: Ui.game.add_line("%s %s" % [one, RuleWords.rule_text(rules[one])], RuleWords.RULES[one].about, ChatTalk.LIST)

static func _tell_seed(_asked: Dictionary) -> void:
	var about := UiState.the.about()
	if about: ChatTalk.tell("The seed of this island is %d, and its size is %s" % [about.seed, about.island])

static func _set_seed(asked: Dictionary) -> void:
	var about := UiState.the.about()
	# Everyone's stays where it is, also on a server without accounts, where anyone can change the rest
	if not about.code: ChatTalk.tell(Command.ONLY_OWNERS, "error")
	else: Ui.game.change_details(Camps.with_change(about, { seed = asked.seed }))
