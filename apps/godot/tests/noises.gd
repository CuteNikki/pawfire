extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/noises.gd: what is heard of what everyone does, and of an island

# A round island of 40 metres without any hills, with trees in the west, and a river that flows east from the middle
class Round extends Land:
	func _init() -> void:
		super(&"small", 1)
		fires.assign([Point.new(0, 0)])
		river = null
	func coast_distance(x: float, z: float) -> float: return Vector2(x, z).length() - 40.0
	func terrain_height(x: float, z: float) -> float: return 2.0 if coast_distance(x, z) < 0 else -1.0
	func out_at_sea(x: float, z: float) -> float: return coast_distance(x, z)
	func woods(x: float, _z: float) -> float: return 1.0 if x < 0 else 0.0

var heard: Array[String] = []

func run() -> void:
	root.add_child(Camera3D.new())
	var sounds := Sounds.the()
	sounds.played.connect(func(name: StringName, volume: float, _pitch: float, _place: Variant) -> void: heard.append("%s %.2f" % [name, volume]))
	await create_timer(0.1).timeout
	await feet()
	await in_each_other()
	await doing()
	around()
	thunder()
	await create_timer(0.5).timeout

# What was heard since the last time. The same sound has to wait for a moment until it's heard again.
func since() -> Array[String]:
	var all := heard.duplicate()
	heard.clear()
	await create_timer(0.04).timeout
	return all

func feet() -> void:
	Sounds.listen(Vector3(0, 0, 0), 0.0)
	var noises := Noises.new()
	var near := Vector3(1, 0, 0)
	noises.step(near, 6.4, &"grass", false, false)
	is_equal(await since(), ["grass 1.00"], "someone runs by")
	noises.step(near, 0.0, &"wetSand", false, true)
	is_equal(await since(), ["wet_sand 0.30"], "the player tiptoes")
	noises.step(near, 6.4, &"cloth", false, false)
	is_equal(await since(), ["tent_floor 1.00"], "on cloth")
	noises.step(near, 6.4, &"snow", false, false, false, 1.0, &"wood")
	is_equal(await since(), ["snow 1.00", "wood 0.45"], "on planks with snow on them")
	noises.step(near, 6.4, &"snow", false, false, false, 1.0, &"grass")
	is_equal(await since(), ["snow 1.00"], "on snow with only grass beneath")
	noises.litter(near, 6.4, 1, 1.0, false)
	is_equal(await since(), ["litter 0.55"], "on a fallen leaf")
	noises.litter(near, 6.4, 7, 0.5, false)
	is_equal(await since(), ["litter 0.50"], "on many that are half dry")
	noises.litter(near, 6.4, 7, 0.0, false)
	noises.litter(near, 6.4, 0, 1.0, false)
	is_equal(await since(), [], "on wet ones, and on none")
	noises.step(near, 6.4, &"puddle", false, false)
	is_equal(await since(), ["splat_hard 1.00"], "running through a puddle")
	noises.step(near, 0.0, &"puddle", false, false)
	is_equal(await since(), ["splat 0.40"], "slowly through a puddle")
	noises.step(near, 6.4, &"grass", true, false)
	is_equal(await since(), ["wade 1.00"], "in the water")
	noises.step(near, 6.4, &"grass", true, false, true)
	is_equal(await since(), [], "in a floatie")
	noises.jump(near, false, false)
	is_equal(await since(), ["jump 1.00"], "a jump")
	noises.jump(near, true, false)
	is_equal(await since(), ["wade 0.80"], "up out of the water")
	noises.land(near, 0.0, 1.0, &"puddle", false, false)
	is_equal(await since(), ["landing 1.00", "puddle 1.00"], "both feet into a puddle")
	is_true(Noises.sneaks(true) > Noises.sneaks(false), "whoever sneaks hears that better than others")
	noises.land(near, 0.0, 1.0, &"grass", false, false)
	noises.land(near, 0.0, 1.0, &"dirt", false, false)
	is_equal(await since(), ["landing 1.00", "grass 0.48", "dirt 0.48"], "after a jump, for two at once")
	noises.land(near, 0.0, 2.0, &"dirt", false, false)
	is_equal((await since())[0], "landing 1.80", "from high up")
	noises.land(near, 0.0, 1.0, &"snow", false, false)
	noises.land(near, 0.0, 1.0, &"mushroom", false, false)
	is_equal(await since(), ["landing_snow 1.00", "snow 0.48", "landing_tent_floor 1.00", "tent_floor 0.48"], "snow and cloth have landings of their own")
	noises.land(near, 0.0, 1.0, &"wood", false, false)
	is_equal((await since())[0], "landing 1.00", "and other ground doesn't")
	noises.jump_in(near, 1.0, 1.0)
	noises.jump_in(near, 0.3, 0.0)
	is_equal(await since(), ["splash 1.00", "splash_shallow 0.40"], "into the water")
	noises.plop(near, 0.2)
	noises.snow(near, &"hits")
	is_equal(await since(), ["bobber 0.52", "snow_hits 1.00"], "a pebble and a snowball")
	# Everyone hears the same recording of what happens anywhere on the island
	for at: Vector3 in [near, Vector3(-3.1, 0, 0.4), Vector3(-0.7, 0, -5.2)]:
		var takes := {}
		for i in 6:
			noises.hiss(at)
			takes[Sounds.the()._last[&"hiss_in_snow"]] = true
			await since()
		is_equal(takes.size(), 1, "one recording of a snowball in a fire at %s: %s" % [at, takes.keys()])
	noises.comes(Vector3(0, 1, 0), Vector3(-3, 1, 0), 0.1)
	is_equal(await since(), ["snow_comes 1.00"], "a snowball flies right past")
	noises.comes(Vector3(0, 9, 0), Vector3(-3, 9, 0), 0.0)
	is_equal(await since(), [], "and one far above")
	noises.piece(near, &"put")
	is_equal(await since(), ["wood 1.00"], "a piece is put down as loud as a step")
	noises.snow(Vector3(27, 0, 0), &"breaks")
	is_equal(await since(), ["snow_breaks 0.18"], "a snowball as far away as they land")

func doing() -> void:
	var noises := Noises.new()
	var cat := Audible.new()
	cat.at = Vector3(1, 0, 0)
	cat.head = cat.at
	cat.bobber = cat.at
	cat.food_at = cat.at
	var all := { "ben": cat }
	var tell := func(changes: Dictionary, seconds := 0.1) -> Array[String]:
		for name: String in changes: cat.set(name, changes[name])
		noises.update(seconds, all, "ben")
		return await since()
	is_equal(await tell.call({ emote = &"dance" }), [], "nothing of what was before")
	is_equal(await tell.call({ emote = &"hug" }), ["clothes 1.00"], "a hug")
	is_equal(await tell.call({ emote = &"", light = &"torch", light_at = cat.at }), ["torch 1.00"], "a torch")
	is_near(noises._torch._wanted, 0.4, "it crackles", 0.001)
	is_equal(await tell.call({ is_light_away = true }), ["out 0.50"], "they lie down with it")
	is_near(noises._torch._wanted, 0.0, "it doesn't crackle then", 0.001)
	is_equal(await tell.call({ light = &"" }), [], "they put it away while they lie there")
	is_equal(await tell.call({ light = &"torch" }), [], "and take it out again")
	is_equal(await tell.call({ is_light_away = false }), ["torch 0.50"], "they get up again")
	is_equal(await tell.call({ light = &"" }), ["out 1.00"], "it goes out")
	is_equal(await tell.call({ flies = true }), ["whip 0.90", "clothes 1.00"], "takes off")
	is_equal(await tell.call({ flies = false }), [], "comes down again")
	is_equal(await tell.call({ fishing = &"cast", fishing_time = 0.1 }), [], "a cast begins")
	is_equal(await tell.call({ fishing_time = 0.4 }), ["whip 1.00"], "the rod swings")
	is_equal(await tell.call({ fishing_time = 1.0 }), ["bobber 1.00"], "the bobber lands")
	is_equal(await tell.call({ fishing = &"wait", nibbles = 1 }), ["nibble 1.00"], "something nibbles")
	is_equal(await tell.call({ fishing = &"bite" }), ["bite 1.00"], "it bites")
	is_equal(await tell.call({ fishing = &"wait" }), ["missed 0.60"], "it gets away")
	is_equal(await tell.call({ fishing = &"" }), ["reel 0.50"], "they walk away from it")
	is_equal(await tell.call({ fishing = &"wait" }), [], "they fish again")
	is_equal(await tell.call({ fishing = &"bite" }), ["bite 1.00"], "it bites again")
	is_equal(await tell.call({ fishing = &"reel" }), ["reel 1.00"], "it's reeled in")
	is_true(not Sounds.the()._fades.is_empty(), "and the water of the bite is quiet")
	is_equal(await tell.call({ fishing = &"pull" }), [], "it's out")
	is_equal(await tell.call({ fishing = &"carry", is_special = true }), ["special 1.00"], "a new one")
	is_true(Fish.is_special({ kind = "goldfish", size = 20 }) and Fish.is_special({ kind = "perch", size = 32 }) and Fish.is_special({ kind = "perch", size = 14 }, true), "a rare, a huge and a new one")
	is_true(not Fish.is_special({ kind = "perch", size = 14 }) and not Fish.is_special({ kind = "boot", size = 31 }, true), "but not every one, and no boot")
	is_equal(await tell.call({ fishing = &"reel" }), ["reel 1.00"], "again")
	is_equal(await tell.call({ fishing = &"" }), ["missed 1.00"], "gone")
	is_equal(await tell.call({ fishing = &"bite" }), ["bite 1.00"], "one more")
	await create_timer(0.3).timeout
	is_true(Sounds.the()._fades.is_empty(), "it's as loud as it was")
	noises.forget("ben")
	is_true(not Sounds.the()._fades.is_empty(), "the water of the bite is quiet as they leave")
	is_equal(await tell.call({ fishing = &"" }), [], "and nothing else is heard of that")
	is_equal(await tell.call({ meal = &"roast" }), ["clothes 0.70"], "over the fire")
	is_equal(await tell.call({ stage = &"warm", fried = 1 }), ["sear 0.70"], "it fries")
	is_equal(await tell.call({ stage = &"warm" }), [], "it only gets warmer")
	is_equal(await tell.call({ stage = &"golden", fried = 2 }), ["sear 1.00", "just_right 1.00"], "golden")
	is_equal(await tell.call({ meal = &"hold", is_crisp = true }), ["whip 0.40", "just_right 1.00"], "golden, and off the fire")
	is_equal(await tell.call({ meal = &"eat", bites = 1 }), ["crunch 1.00"], "a bite")
	is_equal(await tell.call({ chews = 1 }), ["chew 1.00", "crunch 0.55"], "chews")
	is_equal(await tell.call({ meal = &"", sticks = 1 }), ["wood 0.40"], "the stick falls")
	is_equal(await tell.call({ snow = &"scoop", snow_time = 0.0 }), ["snow_scoop 1.00"], "snow")
	is_equal(await tell.call({ snow_time = 0.5 }), ["snow_press 1.00"], "pressed")
	is_equal(await tell.call({ snow = &"", soaked = &"feet", shaking = 0.9 }), ["shake 0.40"], "shakes a foot")
	is_equal(await tell.call({ shaking = 0.0, floatie = true }), ["floatie 1.00"], "a floatie")
	is_equal(await tell.call({ afloat = true, strokes = 1, speed = 6.4 }), ["swim 1.00"], "swims")
	is_equal(await tell.call({ strokes = 2, speed = 0.0 }), [], "drifts in the floatie")
	is_equal(await tell.call({ afloat = false, floatie = false }), ["floatie_off 1.00"], "out of it")
	is_equal(await tell.call({ afloat = true, strokes = 3 }), ["swim 0.35"], "stays above the water")
	cat.afloat = false
	cat.speed = 6.4
	is_equal(await tell.call({ bell = 15.0 }), [], "a bell swings")
	is_equal(await tell.call({ bell = 5.0 }), ["bell 1.00"], "and rings")
	is_equal(await tell.call({ bell = 0.0, sinking = 1.0, strokes = 2 }), ["struggle 1.00"], "goes under")
	is_equal(await tell.call({ sinking = 2.5 }), ["gurgle 1.00"], "bubbles")
	is_equal(await tell.call({ sinking = -1.0, pats = 1, pats_how = &"stroke" }), ["stroke 1.00"], "a pat")
	noises.ground_at = func(_at: Vector3) -> StringName: return &"wood"
	is_equal(await tell.call({ emote = &"sit", speed = 0.0 }, 0.9), ["clothes 0.50"], "sits down, after nobody looked for a while")
	is_equal(await tell.call({}, 0.3), [], "not there yet")
	is_equal(await tell.call({}, 0.3), ["wood 0.27"], "on planks")
	is_equal(await tell.call({}, 0.3), [], "and that's it")
	is_equal(await tell.call({ emote = &"" }), ["clothes 0.40"], "gets up")
	noises.stamp(cat.at, false, &"grass", false, true)
	noises.stamp(cat.at, true, &"dirt", false, false)
	is_equal(await since(), ["grass 0.30", "dirt 0.56"], "a dance")
	is_equal(await tell.call({ burning = true }), ["flare 1.00"], "into the fire")
	for high: float in [0.4, 0.2]: is_equal(await tell.call({ at = Vector3(1, high, 0) }), [], "up and down")
	is_equal(await tell.call({ at = Vector3(1, 0.4, 0) }), ["flare 0.30"], "and up again")
	is_equal(await tell.call({ burning = false }), [], "out of it")
	cat.at = Vector3(40, 0, 0)
	is_equal(await tell.call({ emote = &"hug" }), [], "too far away")
	is_true(noises._before.is_empty(), "whoever is gone is forgotten")
	noises.stop()
	# A full camp
	for i in 99:
		all[str(i)] = Audible.new()
		all[str(i)].at = Vector3(i % 10, 0, i / 10.0)
	var from := Time.get_ticks_usec()
	for i in 100: noises.update(0.016, all, "ben")
	print("  a full camp takes %.2f ms" % ((Time.get_ticks_usec() - from) / 100000.0))

# Two of them stand in each other and do the same at the same moment: what the player does is heard whatever the other one does
func in_each_other() -> void:
	Sounds.listen(Vector3.ZERO, 0.0)
	var noises := Noises.new()
	var all: Dictionary[String, Audible] = { "ben": Audible.new(), "cat": Audible.new() }
	all["cat"].at = Vector3(0.2, 0, 0)
	noises.update(0.1, all, "ben")
	await since()
	var ways: Dictionary[String, Callable] = {
		"step": func(at: Vector3, is_me: bool) -> void: noises.step(at, 6.4, &"grass", false, is_me),
		"stamp": func(at: Vector3, is_me: bool) -> void: noises.stamp(at, false, &"grass", false, is_me),
		"walk through leaves": func(at: Vector3, is_me: bool) -> void: noises.litter(at, 6.4, 7, 1.0, is_me),
		"jump": func(at: Vector3, is_me: bool) -> void: noises.jump(at, false, is_me),
		"jump out of the water": func(at: Vector3, is_me: bool) -> void: noises.jump(at, true, is_me),
	}
	for how in ways:
		ways[how].call(all["cat"].at, false)
		ways[how].call(Vector3.ZERO, true)
		is_equal((await since()).size(), 2, "both of them %s" % how)
	for one: Audible in all.values(): one.emote = &"hug"
	noises.update(0.1, all, "ben")
	is_equal((await since()).size(), 2, "both of them hug")

func around() -> void:
	Here.land = Round.new()
	var here := func(x: float, z: float, up: float, changes := {}) -> Ambience:
		var ambience := Ambience.new()
		for name: String in changes: ambience.set(name, changes[name])
		Sounds.listen(Vector3(x, maxf(0.0, Here.land.terrain_height(x, z)) + up, z), 0.0)
		for i in 100:
			SharedTime.exact += 0.1
			ambience.update(0.1)
		return ambience
	var night := { dark = 1.0, wind = 0.2 }
	var middle: Ambience = here.call(-10, 0, 1, night)
	is_near(middle._crickets._wanted, 1.0, "crickets on the ground", 0.001)
	is_true(middle._leaves._wanted > 0.1 and middle._waves._wanted < 0.05, "leaves in the middle, and no waves")
	is_true(middle._fire._wanted > 0.1, "the fire")
	var home: Ambience = here.call(-10, 0, 1, { is_home = true })
	is_true(home._fire._wanted < middle._fire._wanted * Ambience.HOME_FIRE, "and less of it on the home screen")
	home.is_home = false
	for i in 20: home.update(0.1)
	is_near(home._fire._wanted, middle._fire._wanted, "which comes back at a camp", 0.001)
	var beach: Ambience = here.call(41, 0, 1, night)
	is_true(beach._waves._wanted > 0.5, "waves at the beach: %.2f" % beach._waves._wanted)
	var inland: Ambience = here.call(30, 0, 1, night)
	is_true(inland._waves._place.x > 39.0, "they come from the sea")
	var before := [INF, INF, INF]
	var began := SharedTime.exact
	for up: float in [1.0, 10.0, 20.0, 50.0]:
		# In the same gust
		SharedTime.exact = began
		var one: Ambience = here.call(41, 0, up, night)
		var now := [one._crickets._wanted, one._leaves._wanted, one._waves._wanted]
		for i in 3: is_true(now[i] <= before[i], "it gets quieter on the way up")
		before = now
	is_equal(before, [0.0, 0.0, 0.0], "until nothing is left of it")
	var out: Ambience = here.call(95, 0, 1, night)
	is_true(out._crickets._wanted == 0.0 and out._leaves._wanted == 0.0 and out._waves._wanted > 0.0, "only waves far out")
	var storm: Ambience = here.call(41, 0, 1, { rain = 1.0, wind = 1.0 })
	is_true(absf(linear_to_db(storm._rain._wanted)) < Ambience.RAIN_GUSTS and absf(linear_to_db(storm._gale._wanted)) < Ambience.STORM_GUSTS and storm._surf._wanted > storm._waves._wanted and storm._blizzard._wanted == 0.0, "a storm")
	var tent: Ambience = here.call(5, 0, 1, { rain = 1.0, roof = &"tent" })
	is_near(tent._rain._wanted, Ambience.IN_TENT.rain, "rain outside of a tent", 0.001)
	is_near(tent._rain_on_tent._wanted, Ambience.ON_CLOTH, "and on it", 0.001)
	var bee: Ambience = here.call(5, 0, 1, { bee = Vector3(6, 3, 0) })
	is_near(bee._bee._wanted, 1.0, "a bee", 0.001)
	heard.clear()
	# One wherever it may be the turn of
	var birds := PackedVector3Array()
	for x in range(-27, 28, 9): for z in range(-27, 28, 9): birds.append(Vector3(5 + x, 6, z))
	here.call(5, 0, 1, { hour = 5.5, birds = birds })
	is_true(heard.any(func(one: String) -> bool: return one.begins_with("bird")), "birds by day: %s" % [heard])
	var from := Time.get_ticks_usec()
	for i in 100: tent.update(0.016)
	print("  an island takes %.2f ms" % ((Time.get_ticks_usec() - from) / 100000.0))

func thunder() -> void:
	heard.clear()
	var ambience := Ambience.new()
	ambience.rain = 1.0
	ambience.wind = 1.0
	ambience.lightning = { ago = 100.0, turn = 0.0, far = 0.1, shape = 1 }
	ambience.update(0.02)
	is_true(not "strike 1.00" in heard, "lightning is seen first")
	ambience.update(0.15)
	is_true("strike 1.00" in heard, "a strike off the beach")
	ambience.lightning = { ago = 100.0, turn = 0.0, far = 1.0, shape = 2 }
	for i in 58: ambience.update(0.1)
	is_true(not "thunder 0.60" in heard, "not yet")
	for i in 3: ambience.update(0.1)
	is_true("thunder 0.60" in heard, "thunder from far away")
	ambience.lightning = { ago = 1500.0, turn = 0.0, far = 0.1, shape = 3 }
	heard.clear()
	for i in 10: ambience.update(0.1)
	is_true(not "strike 1.00" in heard, "whoever comes later hasn't seen it")
