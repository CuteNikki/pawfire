extends SceneTree
# Plans where all animals of everyone's camp go, for nobody to wait for that: godot --headless --path . --script tools/bakery/trips.gd
# Has to run again whenever tests/creatures.gd says so: after anything stands or grows somewhere else, or animals find other ways.

func _initialize() -> void: _write.call_deferred()

func _write() -> void:
	var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
	var nature := Nature.new()
	root.add_child(nature)
	await nature.make(land, INF)
	var known := KnownTrips.new()
	for season in SeasonLook.NATURES:
		nature.season = StringName(season)
		var creatures := Creatures.new()
		creatures.uses_known = false
		creatures.bushes = nature.growing.bushes()
		creatures.flowers = nature.growing.shared_flowers
		root.add_child(creatures)
		await creatures.make(land, INF)
		creatures.tell(known)
		creatures.free()
	known.write(land)
	print("%d bytes" % FileAccess.get_file_as_bytes(KnownTrips.path_of(land)).size())
	quit()
