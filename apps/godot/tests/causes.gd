extends "res://tests/checks.gd"
# Whether characters do the same on every screen, whatever each player picked for their own eyes: another season, no animals, or a sky
# of their own

const BEGINS := 1790000000.0
const STEP := 0.1
const PEOPLE := 24
const HOUR := 60 * 60 * 1000.0

var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
var camera := Camera3D.new()
var look := Looks.random_look(func() -> float: return 0.3)
var meadow := PackedVector3Array()
var others := PackedVector3Array()

# Flowers where a test wants them
class Garden:
	extends Plants
	var by_nature := {}
	func flowers_in(its_nature: StringName) -> PackedVector3Array: return by_nature[String(its_nature)]

# One screen, with what its player sees
class Screen:
	var camp := CampNow.new()
	var awareness := Awareness.new()
	var people := {}
	var causes: Causes
	var creatures: Creatures
	var decorations := Decorations.new()
	var garden := Garden.new()
	var seen: Array[Dictionary] = []

	func free_all() -> void:
		creatures.free()
		decorations.free()
		garden.free()
		for one: Avatar in people.values(): one.free()

func run() -> void:
	Here.settle(land)
	root.add_child(camera)
	camera.global_position = Vector3(0, 3, 0)
	for i in 400:
		var spot := Vector3(sin(i * 2.4) * (3.0 + i * 0.04), 0, cos(i * 2.4) * (3.0 + i * 0.04))
		spot.y = land.terrain_height(spot.x, spot.z)
		if i % 2: meadow.append(spot)
		else: others.append(spot)
	_is_the_sky()
	await _is_the_same(&"butterfly", "summer", 11.0, 60.0)
	await _is_the_same(&"ghost", "halloween", 23.0, 40.0)
	await _is_the_same(&"bird", "summer", 11.0, 60.0)
	await _is_the_same(&"fireworks", "newyear", 23.0, 20.0)
	await _is_there(&"ghost", "fall")
	await _is_there(&"fireworks", "christmas")

func _sky(season: String, hour: float) -> Dictionary:
	return {
		time = { hour = hour, since = BEGINS * 1000.0, moves = false, length = CampTime.DAY_LENGTH, zone = null, seed = 5 },
		weather = { picked = "clear", seed = 7, length = Weather.SPELL, spell = 0, since = BEGINS * 1000.0, auroras = "never" },
		season = { season = season, moves = false, days = null },
	}

# It's what the player sees who picked nothing for themselves
func _is_the_sky() -> void:
	var sky := CampSky.open_sky(BEGINS * 1000.0, BEGINS * 1000.0, func() -> float: return 0.42)
	sky.season.season = "fall"
	var camp := CampNow.new()
	var heaven := Heaven.new()
	var kinds := {}
	for i in 900:
		var now := BEGINS * 1000.0 + HOUR + i * 4000.0
		# As someone who has just come there, as nobody waits here for the weather to change
		camp.arrive()
		camp.follow(sky, now, 1.0)
		heaven.arrive()
		heaven.season_now = SeasonNow.new()
		heaven.season_now.update(Season.nature_of(sky.season.season), 0.0)
		heaven.follow(sky, now)
		heaven.weather_now.update(heaven.weather, 0.0, -1.0, 0.0, false, heaven.lying_snow())
		kinds[camp.weather] = true
		is_equal([camp.weather, camp.season], [heaven.weather, heaven.season], "the weather and the season are the camp's")
		is_near(camp.hour, heaven.hour, "and so is the time of day", 1e-9)
		is_near(camp.weather_now.rain, heaven.weather_now.rain, "it rains as much", 1e-6)
		is_near(camp.puddles(), heaven.weather_now.puddles * (1.0 - heaven.weather_now.snow_cover), "puddles are as full", 1e-6)
	is_true(kinds.size() > 2, "there was all kinds of weather: %s" % [kinds.keys()])
	heaven.free()

func _screen(season: String, hour: float, sees: String, shows_animals: bool) -> Screen:
	var one := Screen.new()
	one.causes = Causes.new(one.awareness.happenings, one.camp, one.people)
	one.creatures = Creatures.new()
	var garden := one.garden
	for nature: String in Season.NATURES: garden.by_nature[nature] = meadow if nature == Season.nature_of(season) else others
	one.creatures.flowers = garden.by_nature[Season.nature_of(sees)]
	one.creatures.season = Season.nature_of(sees)
	one.creatures.are_shown = shows_animals
	root.add_child(one.creatures)
	await one.creatures.make(land, INF)
	one.causes.wildlife.settle(one.creatures, garden)
	root.add_child(one.decorations)
	one.decorations.season = StringName(sees)
	await one.decorations.make(land, Here.extras)
	for i in PEOPLE:
		var avatar := Avatar.new(look, "someone")
		root.add_child(avatar)
		avatar.animal.set_who("person %d" % i)
		var turn := TAU * i / PEOPLE
		avatar.pose.x = sin(turn) * (4.0 + i % 3 * 4.0)
		avatar.pose.z = cos(turn) * (4.0 + i % 3 * 4.0)
		avatar.pose.y = land.terrain_height(avatar.pose.x, avatar.pose.z)
		avatar.pose.grounded = true
		avatar.animal.position = avatar.pose.place()
		one.people["person %d" % i] = avatar
	one.camp.follow(_sky(season, hour), BEGINS * 1000.0, 1.0)
	return one

# Everyone's reactions of one kind on a screen
func _watch(one: Screen, kind: StringName, season: String, hour: float, seconds: float) -> Dictionary:
	var found := {}
	SharedTime.exact = BEGINS
	# It takes a moment to know where everything is
	for i in 200:
		one.causes.wildlife.update(one.decorations)
		one.creatures.update(0.001, [] as Array[Visitor], one.camp.dark, 0.0, camera)
		if i % 20 == 0: await process_frame
	# Someone walks up to the birds
	var walker: Avatar = one.people["person 0"]
	for i in ceili(seconds / STEP):
		var now := BEGINS + i * STEP
		SharedTime.exact = now
		one.camp.follow(_sky(season, hour), now * 1000.0, STEP)
		if kind == &"bird" and i % 20 == 0:
			var birds := one.creatures.all_birds.critters
			var trip := birds[(i / 20) % birds.size()].trip
			trip.follow(now)
			walker.pose.x = trip.stop.x + 1.0
			walker.pose.z = trip.stop.z
			walker.pose.speed = 1.5
			for k in range(1, PEOPLE):
				var avatar: Avatar = one.people["person %d" % k]
				avatar.pose.x = trip.stop.x + sin(k) * 5.0
				avatar.pose.z = trip.stop.z + cos(k) * 5.0
				avatar.animal.position = avatar.pose.place()
		one.causes.update(STEP, now * 1000.0, one.decorations)
		one.awareness.update(STEP, now * 1000.0, one.people, func(_id: String) -> Variant: return null)
		for id: String in one.people:
			var its := one.awareness.happenings.of(id, now)
			if its and its.kind == kind: found["%s %s" % [id, its.key]] = [its.manner, its.feeling, snappedf(its.from, 0.001), snappedf(its.until, 0.001)]
	return found

func _is_the_same(kind: StringName, season: String, hour: float, seconds: float) -> void:
	var all: Array[Dictionary] = []
	# What the camp has, another season, and no animals
	for own: Array in [[season, true], ["winter" if season != "newyear" else "summer", true], [season, false]]:
		var one := await _screen(season, hour, own[0], own[1])
		all.append(await _watch(one, kind, season, hour, seconds))
		one.free_all()
	is_true(all[0].size() > 2, "%s: some react, %d times" % [kind, all[0].size()])
	is_equal(all[1], all[0], "%s: the same for someone who sees another season" % kind)
	is_equal(all[2], all[0], "%s: the same for someone who sees no animals" % kind)

# Someone who picked a holiday for themselves is the only one who sees ghosts and fireworks, so nobody looks up
func _is_there(kind: StringName, season: String) -> void:
	var one := await _screen(season, 23.0, "halloween" if kind == &"ghost" else "newyear", true)
	is_equal((await _watch(one, kind, season, 23.0, 20.0)).size(), 0, "nobody at a camp without it looks at a %s" % kind)
	one.free_all()
