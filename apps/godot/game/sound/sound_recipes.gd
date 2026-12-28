class_name SoundRecipes
# What there is to hear: apps/game/src/sound/recipes.ts and kinds.ts

# What the player sets the volume of
const NATURE := &"nature"
const WORLD := &"world"
const MENUS := &"menus"
const MESSAGES := &"messages"
# See `Music`
const MUSIC := &"music"
const GROUPS: Array[StringName] = [NATURE, WORLD, MENUS, MESSAGES, MUSIC]

# For each sound:
#   group: whose volume it has
#   level: how loud it is, from 0 to 1
#   varies: how much higher or lower it may be every time, where 1 is an octave
#   loops: whether it goes on for as long as it's needed
const ALL: Dictionary[StringName, Dictionary] = {
	# Menus
	click = { group = MENUS, level = 0.32, varies = 0.05 },
	tick = { group = MENUS, level = 0.14, varies = 0.05 },
	switch_on = { group = MENUS, level = 0.33, varies = 0.05 },
	switch_off = { group = MENUS, level = 0.29, varies = 0.05 },
	open = { group = MENUS, level = 0.33, varies = 0.05 },
	close = { group = MENUS, level = 0.29, varies = 0.05 },
	wrong = { group = MENUS, level = 0.32, varies = 0.05 },
	talk_on = { group = MENUS, level = 0.31, varies = 0.05 },
	talk_off = { group = MENUS, level = 0.26, varies = 0.05 },
	# Messages, the only ones with notes, so that they stand out from all of the world
	message = { group = MESSAGES, level = 0.38 },
	sent = { group = MESSAGES, level = 0.18 },
	whisper = { group = MESSAGES, level = 0.25 },
	party_message = { group = MESSAGES, level = 0.39 },
	joined = { group = MESSAGES, level = 0.22 },
	left = { group = MESSAGES, level = 0.16 },
	asked = { group = MESSAGES, level = 0.38 },
	friendly = { group = MESSAGES, level = 0.37 },
	# Feet and paws
	grass = { group = WORLD, level = 0.2, varies = 0.14 },
	dirt = { group = WORLD, level = 0.24, varies = 0.12 },
	sand = { group = WORLD, level = 0.2, varies = 0.12 },
	wet_sand = { group = WORLD, level = 0.26, varies = 0.12 },
	snow = { group = WORLD, level = 0.26, varies = 0.12 },
	tent_floor = { group = WORLD, level = 0.24, varies = 0.12 },
	wood = { group = WORLD, level = 0.27, varies = 0.1 },
	stone = { group = WORLD, level = 0.2, varies = 0.1 },
	wade = { group = WORLD, level = 0.26, varies = 0.15 },
	swim = { group = WORLD, level = 0.26, varies = 0.12 },
	landing = { group = WORLD, level = 0.4, varies = 0.15 },
	jump = { group = WORLD, level = 0.14, varies = 0.15 },
	# Plants and what someone wears, eats and does
	rustle = { group = WORLD, level = 0.4, varies = 0.15 },
	bell = { group = WORLD, level = 0.27, varies = 0.06 },
	munch = { group = WORLD, level = 0.42, varies = 0.08 },
	crunch = { group = WORLD, level = 0.42, varies = 0.08 },
	chew = { group = WORLD, level = 0.42, varies = 0.1 },
	clothes = { group = WORLD, level = 0.16, varies = 0.12 },
	pat = { group = WORLD, level = 0.2, varies = 0.1 },
	stroke = { group = WORLD, level = 0.16, varies = 0.1 },
	wings = { group = WORLD, level = 0.34, varies = 0.12 },
	# Water, and fish
	splash = { group = WORLD, level = 0.5, varies = 0.1 },
	splash_shallow = { group = WORLD, level = 0.5, varies = 0.1 },
	puddle = { group = WORLD, level = 0.5, varies = 0.08 },
	splat = { group = WORLD, level = 0.66, varies = 0.12 },
	plop = { group = WORLD, level = 0.42, varies = 0.12 },
	bobber = { group = WORLD, level = 0.32, varies = 0.12 },
	nibble = { group = WORLD, level = 0.4, varies = 0.1 },
	bite = { group = WORLD, level = 0.5, varies = 0.08 },
	struggle = { group = WORLD, level = 0.3, varies = 0.2 },
	gurgle = { group = WORLD, level = 0.4, varies = 0.1 },
	shake = { group = WORLD, level = 0.36, varies = 0.08 },
	floatie = { group = WORLD, level = 0.08, varies = 0.08 },
	floatie_off = { group = WORLD, level = 0.08, varies = 0.08 },
	# Fishing
	whip = { group = WORLD, level = 0.26, varies = 0.1 },
	reel = { group = WORLD, level = 0.6, varies = 0.08 },
	caught = { group = WORLD, level = 0.7, varies = 0.04 },
	special = { group = WORLD, level = 0.85, varies = 0.04 },
	missed = { group = WORLD, level = 0.6, varies = 0.04 },
	# Fire and light
	lantern = { group = WORLD, level = 0.2, varies = 0.05 },
	torch = { group = WORLD, level = 0.32, varies = 0.08 },
	out = { group = WORLD, level = 0.16, varies = 0.08 },
	flare = { group = WORLD, level = 0.36, varies = 0.08 },
	fire = { group = WORLD, level = 0.19, loops = true },
	sizzle = { group = WORLD, level = 0.42, varies = 0.14 },
	hiss = { group = WORLD, level = 0.42, varies = 0.1 },
	hiss_in_snow = { group = WORLD, level = 0.42, varies = 0.1 },
	# Nature
	wind = { group = NATURE, level = 0.3, loops = true },
	gale = { group = NATURE, level = 0.12, loops = true },
	blizzard = { group = NATURE, level = 0.13, loops = true },
	leaves = { group = NATURE, level = 0.09, loops = true },
	rain = { group = NATURE, level = 0.65, loops = true },
	rain_on_tent = { group = NATURE, level = 0.34, loops = true },
	waves = { group = NATURE, level = 0.15, loops = true },
	surf = { group = NATURE, level = 0.17, loops = true },
	river = { group = NATURE, level = 0.14, loops = true },
	crickets = { group = NATURE, level = 0.045, loops = true },
	bee = { group = NATURE, level = 0.08, loops = true },
	grasshopper = { group = NATURE, level = 0.06, varies = 0.1 },
	bird = { group = NATURE, level = 0.16, varies = 0.12 },
	gull = { group = NATURE, level = 0.08, varies = 0.06 },
	owl = { group = NATURE, level = 0.09, varies = 0.06 },
	# Lightning that's close is louder than anything else, and rolls away. A bit less than Pawfire's 1.6, which gets
	# quieter there as soon as it's too much.
	strike = { group = NATURE, level = 1.1, varies = 0.06 },
	thunder = { group = NATURE, level = 0.9, varies = 0.1 },
	# Snowballs
	snow_scoop = { group = WORLD, level = 0.3, varies = 0.08 },
	snow_press = { group = WORLD, level = 0.3, varies = 0.08 },
	snow_throw = { group = WORLD, level = 0.1, varies = 0.08 },
	snow_breaks = { group = WORLD, level = 0.38, varies = 0.08 },
	snow_hits = { group = WORLD, level = 0.46, varies = 0.08 },
	snow_comes = { group = WORLD, level = 0.26, varies = 0.08 },
}

# Sounds that players can turn off by themselves, whatever their group's volume is. Those in two of them go with either one.
const KINDS: Dictionary[StringName, Array] = {
	&"wind": [&"wind", &"gale", &"blizzard", &"leaves"],
	&"rain": [&"rain", &"rain_on_tent", &"sizzle", &"hiss"],
	&"thunder": [&"strike", &"thunder"],
	&"waves": [&"waves", &"surf"],
	&"river": [&"river"],
	&"birds": [&"bird", &"gull", &"owl", &"wings"],
	&"insects": [&"bee", &"crickets", &"grasshopper"],
	&"steps": [
		&"grass", &"dirt", &"sand", &"wet_sand", &"snow", &"tent_floor", &"wood", &"stone", &"jump", &"landing", &"snow_scoop",
		&"snow_press", &"snow_throw", &"snow_breaks", &"snow_hits", &"snow_comes",
	],
	&"bell": [&"bell"],
	&"plants": [&"rustle"],
	&"water": [
		&"wade", &"swim", &"splash", &"splash_shallow", &"puddle", &"splat", &"plop", &"struggle", &"gurgle", &"shake", &"floatie",
		&"floatie_off",
	],
	&"fishing": [&"whip", &"bobber", &"nibble", &"bite", &"reel", &"caught", &"special", &"missed"],
	&"fire": [&"fire", &"flare", &"torch", &"lantern", &"out", &"sizzle", &"hiss", &"hiss_in_snow"],
	&"hugs": [&"clothes", &"pat", &"stroke"],
	&"eating": [&"munch", &"crunch", &"chew"],
}

# The kinds each sound is of. None for those of menus and messages.
static var _kinds := _by_name()

static func kinds_of(name: StringName) -> Array: return _kinds.get(name, [])

static func _by_name() -> Dictionary:
	var all := {}
	for kind in KINDS:
		for name: StringName in KINDS[kind]:
			if not all.has(name): all[name] = []
			all[name].append(kind)
	return all
