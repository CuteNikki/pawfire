extends "res://tests/checks.gd"
# Whether everything there is has a name, a button, an icon and whatever else it needs. Each kind of thing has several lists, in different
# parts of the game: whoever adds one and forgets a list hears of it here, by name, rather than from a player.

# What the options for each part of a look are called. The parts that aren't in here have the names of another one, see `SAME_NAMES`.
const LOOK_NAMES := {
	species = LookNames.SPECIES, coat = LookNames.COATS, pattern = LookNames.PATTERNS, eyes = LookNames.EYES, eyeShape = LookNames.EYE_SHAPES,
	lashes = LookNames.LASHES, brows = LookNames.BROWS, nose = LookNames.NOSES, mouth = LookNames.MOUTHS, cheeks = LookNames.CHEEKS,
	blush = LookNames.BLUSHES, whiskers = LookNames.WHISKERS, neck = LookNames.NECKS, hat = LookNames.HATS, glasses = LookNames.GLASSES,
	face = LookNames.FACES, clothes = LookNames.CLOTHES, back = LookNames.BACKS, light = LookNames.LIGHTS,
}
# Colors there are to pick besides those with a name in the rules
const MORE := { coat = Looks.MORE_COATS, eyes = Looks.MORE_EYES, nose = Looks.MORE_NOSES, blush = Looks.MORE_BLUSHES }
const SAME_NAMES := { mark = "coat", otherEye = "eyes", beans = "nose" }

func run() -> void:
	_looks()
	_emotes()
	_at_the_camp()
	_on_the_island()

func _looks() -> void:
	for part: String in Looks.OPTIONS:
		if SAME_NAMES.has(part): continue
		var options: Variant = Looks.OPTIONS[part]
		var has_colors := options is Dictionary
		var wanted: Array = options.keys() if has_colors else options
		var names: Dictionary
		if part.ends_with("Pattern"): names = LookNames.CLOTH_PATTERNS
		elif has_colors and options == Looks.CLOTH_COLORS:
			names = LookNames.CLOTHS
			wanted = wanted + Looks.MORE_CLOTHS
		else:
			is_true(LOOK_NAMES.has(part), "nothing says what the options for %s are called" % part)
			names = LOOK_NAMES.get(part, {})
			wanted = wanted + Array(MORE.get(part, []))
		_has_all(names.keys(), wanted, "a name for each " + part)
	_has_all(RestingSpots.EARS.keys(), Looks.SPECIES, "how far the ears of each animal reach")

func _emotes() -> void:
	var on_wheels: Array = (Wheels.SAY + Wheels.FEEL + Wheels.REST + Wheels.DANCE).map(func(one: Array) -> String: return one[0])
	var wanted: Array = Looks.EMOTES + Protocol.DANCE_MOVES.map(func(move: String) -> String: return "dance " + move)
	_has_all(on_wheels, wanted, "a place on the wheel for each emote")
	for one: Array in Wheels.SAY + Wheels.FEEL + Wheels.REST + Wheels.DANCE: _has_icon(one[2], one[0])
	var seconds := {}
	for emote: String in Looks.EMOTE_SECONDS: if Looks.EMOTE_SECONDS[emote] != null: seconds[emote] = Looks.EMOTE_SECONDS[emote]
	_has_all(Animal.EMOTE_SECONDS.keys(), seconds.keys(), "how long each emote takes")
	for emote: String in seconds: is_equal(Animal.EMOTE_SECONDS.get(StringName(emote)), seconds[emote], "how long a character takes for " + emote)
	# Pats and hugs are made by `Pats` instead
	var acted: Array = seconds.keys().filter(func(emote: String) -> bool: return not Looks.is_touch(emote))
	_has_all(Emotes.SETS.keys(), acted, "ways to do each emote")
	for emote: StringName in Emotes.SETS: is_true(not Emotes.SETS[emote].is_empty(), "there's a way to do %s" % emote)

func _at_the_camp() -> void:
	_has_all(Wheels.FOODS.keys(), Cooking.FOODS, "a place on the wheel for each food")
	for food: String in Wheels.FOODS: _has_icon(Wheels.FOODS[food][1], food)
	_has_all(Cooking.SECONDS.keys(), Cooking.FOODS + ["fish"], "how long each food takes")
	for lists: Array in [
		[Wheels.GAME_ICONS.keys(), "an icon"], [BoardGames.GAME_NAMES.keys(), "a name"], [BoardSizes.CELLS.keys(), "the size of its cells"],
	]: _has_all(lists[0], BoardGames.GAMES, lists[1] + " for each board game")
	for game: String in Wheels.GAME_ICONS: _has_icon(Wheels.GAME_ICONS[game], game)
	for lists: Array in [
		[SeasonWords.WORDS.keys(), "words"], [Settings.SEASONS, "an option in the settings"], [SeasonLook.SEASONS, "colors"],
		[Settings.OPTIONS[&"season"].filter(func(one: StringName) -> bool: return one != &"camp"), "a choice for the player alone"],
	]: _has_all(lists[0], Season.SEASONS, lists[1] + " for each season")
	var decorated: Array = Decorations.FESTIVITIES.keys()
	for season in Season.SEASONS: if season not in Season.NATURES: is_true(StringName(season) in decorated, "something is put up for " + season)

func _on_the_island() -> void:
	_has_all(PropKinds.KINDS.keys(), Prop.LAND_KINDS + Prop.SEASONAL_KINDS, "what each thing is like")
	var places: Array = Hangout.KINDS.keys() + Spot.KINDS
	_has_all(DiscordWords.PLACES.keys(), places, "words for whoever is at each place")
	for place: StringName in places: is_true(Way.GOAL_NAMES.has(place), "signs say where %s is" % place)
	_has_all(IslandPicker.ABOUT.keys(), Camps.ISLAND_SIZES, "words about each size of island")

func _has_icon(icon: StringName, what: String) -> void: is_true(Icons.ALL.has(icon), "%s has an icon, %s" % [what, icon])

# Both ways: one that nobody asks for anymore is left over
func _has_all(names: Array, wanted: Array, what: String) -> void:
	var known := names.map(func(one: Variant) -> String: return str(one))
	var asked := wanted.map(func(one: Variant) -> String: return str(one))
	var missing := asked.filter(func(one: String) -> bool: return one not in known)
	var left := known.filter(func(one: String) -> bool: return one not in asked)
	is_true(missing.is_empty(), "%s: missing %s" % [what, ", ".join(missing)])
	is_true(left.is_empty(), "%s: left over %s" % [what, ", ".join(left)])
