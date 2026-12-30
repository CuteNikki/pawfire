extends "res://tests/checks.gd"
# From where a floatie is offered: beside the rack as well, but not over the water, where they may want to fish instead

func run() -> void:
	change_scene_to_file("res://start.tscn")
	var world: World
	while not world or not world.scene:
		await process_frame
		var main: Main = root.find_child("Main", true, false)
		if main: world = main.world
	var actor := BenchmarkActor.new(world)
	await actor.arrive(0)
	while not actor.is_all_there(): await process_frame
	world.set_process(false)
	world.set_physics_process(false)
	for rack: Prop in Here.land.racks:
		var called := "the rack at (%.0f, %.0f)" % [rack.x, rack.z]
		is_true(_offered(world.player, rack, 1.5) >= 6, called + ": from right there")
		is_true(_offered(world.player, rack, 2.3) >= 4, called + ": and from beside it")
		is_equal(_offered(world.player, rack, 3.2), 0, called + ": but not from further away")
	_water_first(world.player)

# From how many of 24 sides it's offered so far away
func _offered(player: Player, rack: Prop, far: float) -> int:
	var count := 0
	for i in 24:
		_put(player, rack.x + sin(i * TAU / 24) * far, rack.z + cos(i * TAU / 24) * far)
		count += int(player.offers.offer.get("kind") == &"takeFloatie")
	return count

# Where both can be done, the rack comes first right in front of it only
func _water_first(player: Player) -> void:
	var fished := 0
	for rack: Prop in Here.land.racks:
		for i in 72:
			for far: float in [1.5, 2.0, 2.5]:
				var way := i * TAU / 72
				_put(player, rack.x + sin(way) * far, rack.z + cos(way) * far)
				if player.angling.find_fish() == null: continue
				fished += 1
				is_equal(player.offers.offer.get("kind"), &"takeFloatie" if far < Offers.RACK_FIRST else &"cast", "%.1f m from it by the water" % far)
	is_true(fished > 0, "there's water within reach of a rack: %d" % fished)

func _put(player: Player, x: float, z: float) -> void:
	player.body.x = x
	player.body.z = z
	player.body.y = Here.land.floor_height(x, z)
	player.body.grounded = true
	player.yaw = atan2(x, z)
	player.offers.find()
