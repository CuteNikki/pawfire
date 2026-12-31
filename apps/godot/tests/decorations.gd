extends "res://tests/checks.gd"
# What only stands there in a season is made over many frames, and shown once all of it is there, one part in each frame

# How many frames it may take at most
const PATIENCE := 600
const LEAVES := 30

var land := Land.new(&"small", 7)
var decorations := Decorations.new()

func run() -> void:
	root.add_child(decorations)
	await decorations.make(land, Extras.new(land))
	is_equal(_parties().size(), 0, "nothing in summer")
	is_true(decorations.is_made(), "and that's all there is")
	for season: StringName in Decorations.FESTIVITIES:
		decorations.season = season
		is_true(not decorations.is_made(), "%s takes a moment" % season)
		var most := await _settle()
		is_true(decorations.is_made(), "%s is there" % season)
		is_equal(_parties().size(), 1, "only %s" % season)
		is_equal(_hidden(), 0, "all of %s can be seen" % season)
		is_true(most <= 1, "no more than one part of %s in a frame: %d" % [season, most])
		if season == &"halloween": _light_goes_along(decorations.party)
	# Someone goes through all of them in the settings
	for wait: int in [0, 1, 3, 10]:
		for season: StringName in [&"christmas", &"summer", &"halloween", &"christmas", &"easter"]:
			decorations.season = season
			for i in wait: await process_frame
		await _settle()
		is_equal([decorations.shown, _parties().size(), _hidden(), decorations.is_made()], [&"easter", 1, 0, true], "only the last one stays, %d frames each" % wait)
	decorations.season = &"summer"
	await _settle()
	is_equal(_parties().size(), 0, "nothing is left of them in summer")
	# The same season again while it's still being made for the first time
	for wait: int in [0, 1, 3]:
		for season: StringName in [&"christmas", &"summer", &"christmas", &"summer", &"christmas"]:
			decorations.season = season
			for i in wait: await process_frame
		await _settle()
		for i in LEAVES * 4: await process_frame
		is_equal(_parties().size(), 1, "only once, however often it was asked for, %d frames each" % wait)
		decorations.season = &"summer"
		await _settle()
		is_equal(_parties().size(), 0, "and all of it goes")
	# The island is left while they are made
	decorations.season = &"christmas"
	await process_frame
	decorations.queue_free()
	for i in LEAVES: await process_frame
	is_true(not is_instance_valid(decorations) and errors.count == 0, "an island can be left meanwhile")

# While the camera is in the grinning tree, no light falls out of a mouth that nobody sees
func _light_goes_along(party: Decorations.Party) -> void:
	var trees := {}
	for square: Array in party.giving_way.branches.squares.values(): for plant: OutOfBranches.Plant in square: trees[plant] = true
	var left := func() -> float: return (party.spill.material_override as ShaderMaterial).get_shader_parameter(&"left")
	is_true(trees.size() == 1 and party.spill != null and party.face != null, "there's a tree with a face and light on the ground")
	for plant: OutOfBranches.Plant in trees:
		plant.tell.call(0.25)
		is_equal(left.call(), 0.75, "the light on the ground fades with the grinning tree")
		plant.tell.call(1.0)
		is_equal([left.call(), party.face.visible], [0.0, false], "and is gone with it and its face")
		plant.tell.call(0.0)
		is_equal([left.call(), party.face.visible], [1.0, true], "all of it comes back")

# Waits until nothing changes anymore. Returns how many parts came into sight in one frame at most.
func _settle() -> int:
	var most := 0
	var same := 0
	var before := 0
	for i in PATIENCE:
		await process_frame
		var party := decorations.party
		var now := party.get_children().filter(func(one: Node3D) -> bool: return one.visible).size() if party else 0
		most = maxi(most, now - before)
		same = same + 1 if now == before and decorations.is_made() else 0
		before = now
		if same > 5: break
	return most

func _parties() -> Array: return decorations.get_children().filter(func(one: Node) -> bool: return one is Decorations.Party and not one.is_queued_for_deletion())
# Without lights where a season has none
func _hidden() -> int: return decorations.party.get_children().filter(func(one: Node3D) -> bool: return not one.visible and not one is FairyLights).size() if decorations.party else 0
