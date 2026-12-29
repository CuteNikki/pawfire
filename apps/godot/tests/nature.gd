extends "res://tests/checks.gd"
# Whether everything stands where it does in Pawfire, and what someone walks on: godot --headless --path . --script tests/nature.gd
# The places are from `bun tools/bakery/nature.ts --check`, for everyone's camp in fall. Without them, only what has to be true on
# any island is looked at.

const PLACES := "res://raw/nature-places.json"
# How far off a plant may be, in metres
const CLOSE := 0.02
const NAMES := { &"old-tree": &"oldTree" }

func run() -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var nature := Nature.new()
	nature.season = &"fall"
	root.add_child(nature)
	var began := Time.get_ticks_msec()
	await nature.make(Here.land, INF)
	print("made in %d ms" % (Time.get_ticks_msec() - began))
	is_true(nature.is_made, "is made")
	_look_at_ground(nature)
	await _look_at_pictures(nature.maps)
	if FileAccess.file_exists(PLACES): _look_at_places(nature)
	_work_spare_time()
	nature.free()
	await _fall_again()

# Fallen leaves are only made once someone sees fall, and only once, however quickly the season changes meanwhile
func _fall_again() -> void:
	var nature := Nature.new()
	root.add_child(nature)
	await nature.make(Here.land, INF)
	nature.growing.pause = Pause.new(1.0)
	var count := func() -> int: return nature.growing.kinds.filter(func(kind: Plants.Kind) -> bool: return kind.name == &"fallen").size()
	is_equal(count.call(), 0, "no fallen leaves in summer")
	for season: StringName in [&"fall", &"summer", &"fall", &"summer", &"fall"]:
		nature.season = season
		await process_frame
	for i in 600: await process_frame
	is_equal(count.call(), 1, "fallen leaves are only made once")
	_find_leaves(nature)
	nature.free()

# They are heard beneath a paw where they lie, and only while they are shown
func _find_leaves(nature: Nature) -> void:
	const REACH := 0.4
	var kind: Plants.Kind = nature.growing.kinds.filter(func(it: Plants.Kind) -> bool: return it.name == &"fallen")[0]
	is_true(kind.tops.size() > 1000, "%d fallen leaves" % kind.tops.size())
	for i in range(0, kind.tops.size(), 97):
		var at := kind.tops[i]
		var found := 0
		for one in kind.tops: if one.distance_to(at) < REACH: found += 1
		is_equal(nature.growing.leaves_near(at, REACH), found, "leaves around one of them")
	var first := kind.tops[0]
	is_equal(nature.growing.leaves_near(first + Vector3.UP, REACH), 0, "leaves below a deck")
	nature.season = &"winter"
	is_equal(nature.growing.leaves_near(first, REACH), 0, "leaves in winter")
	nature.season = &"fall"
	nature.growing.set_amount(0.0)
	is_equal(nature.growing.leaves_near(first, REACH), 0, "leaves for whoever doesn't show any")

func _look_at_ground(nature: Nature) -> void:
	is_equal(Footing.ground_at(Here.land, 3, 3), &"dirt", "ground in the camp")
	is_equal(Footing.ground_at(Here.land, 0, Here.land.half - 1), &"", "ground at sea")
	is_equal(Footing.felt_at(Here.land, 60, 40, &"grass", 1, null), &"snow", "grass in winter")
	is_equal(Footing.felt_at(Here.land, 0.5, 0.5, &"grass", 1, null), &"grass", "next to a fire in winter")
	is_true(not nature.puddles.all.is_empty(), "there are puddles")
	nature.puddles.level = 1
	var one := nature.puddles.all[0]
	is_true(nature.puddles.is_in(one.x, one.z), "in the middle of a puddle")
	is_equal(Footing.felt_at(Here.land, one.x, one.z, &"dirt", 0, nature.puddles), &"puddle", "dirt with a puddle on it")
	is_true(not nature.growing.flowers.is_empty(), "there are flowers")
	var top := nature.growing.flowers[0]
	is_true(nature.growing.loose_near(top.x, top.z).any(func(it: Plants.Loose) -> bool: return it.at.distance_to(top) < CLOSE), "a flower rustles where it is")

# If this is wrong, tools/bakery/land.gd has to make them again
func _look_at_pictures(maps: GroundMaps) -> void:
	var kept := GroundPictures.of(maps.land)
	var now := await maps.ask(Pause.new(INF))
	is_true(kept.about.get_data() == now.about.get_data() and kept.beaches.get_data() == now.beaches.get_data(), "the kept pictures of the ground")

# Less work in each frame while they are late, and more again once they aren't
func _work_spare_time() -> void:
	var pause := Pause.new(Pause.SPARE)
	for i in 20: pause._adapt(25, 16)
	is_equal(pause.most, 25 * Pause.LEAST_SHARE, "milliseconds of work in late frames")
	for i in 200: pause._adapt(16, 16)
	is_equal(pause.most, Pause.MOST, "milliseconds of work in frames that are on time")
	for i in 20: pause._adapt(4, 2.8)
	is_equal(pause.most, Pause.LEAST, "milliseconds of work on a screen that shows 360 frames a second")

func _look_at_places(nature: Nature) -> void:
	var wanted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLACES))
	for name: String in wanted:
		if name.begins_with("grass"): continue
		var crowd: Crowd = nature.find_child(NAMES.get(StringName(name), name), true, false)
		if not crowd:
			is_true(false, name + " is missing")
			continue
		is_equal(crowd.count, wanted[name].count, name)
		var places := Marshalls.base64_to_raw(wanted[name].places).to_float32_array()
		var off := 0
		for square: Crowd.Square in crowd.squares.values():
			# Three numbers for the turn come before each for the place
			var copies := square.drawn[0].multimesh.buffer
			for i in square.order.size():
				var at := Vector3(copies[i * Crowd.EACH + 3], copies[i * Crowd.EACH + 7], copies[i * Crowd.EACH + 11])
				var k := square.order[i] * 5
				if k >= places.size() or at.distance_to(Vector3(places[k], places[k + 1], places[k + 2])) > CLOSE: off += 1
		is_true(off <= crowd.count * 0.01, "%s: %d of %d stand somewhere else" % [name, off, crowd.count])
