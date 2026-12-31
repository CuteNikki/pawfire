extends SceneTree
# Writes down how everything in the game is drawn, for programs to prepare all of it at the first start (game/play/shader_kinds.gd):
# godot --headless --path . --script tools/shaders/kinds.gd
# Has to run again whenever tests/shaders.gd says so.

# How many others there are, for all kinds of characters and what they do
const OTHERS := 60
# How long to look at each season, and at what everyone does, in seconds
const LOOKS := 1.0
const EMOTES: Array[StringName] = [&"wave", &"love", &"cry", &"sleep", &"dance"]

var kinds := ShaderKinds.new()
var world: World

func _initialize() -> void: _write.call_deferred()

func _write() -> void:
	change_scene_to_file("res://start.tscn")
	while not world or not world.scene:
		await process_frame
		var main: Main = root.find_child("Main", true, false)
		if main: world = main.world
	var actor := BenchmarkActor.new(world)
	actor.change({ &"auto_quality": false })
	await actor.arrive(OTHERS)
	while not actor.is_all_there(): await process_frame
	world.add_child(_rare())
	world.me.animal.has_floatie = true
	for emote in EMOTES:
		world.player.emote(emote)
		await _look()
	# Those who make way for the camera
	var figure := world.me.animal.figure
	figure.fade(0.5)
	for material: Material in [figure.paint, figure._fading_line]: kinds.add(material, figure.mesh)
	figure.fade(0.0)
	for season in Settings.SEASONS:
		actor.set_sky({ &"season": season })
		await _look()
	# The lines around characters are drawn from all that has their fur, and so is a piece on a board before it's put down
	for pair: Array in [["characters/outline", "characters/character"], ["boards/ghost", "boards/piece"]]:
		var to := kinds._of("res://game/%s.gdshader" % pair[0], false)
		for make in kinds._of("res://game/%s.gdshader" % pair[1], false).makes: if make not in to.makes: to.makes.append(make)
	kinds.write()
	var missing := Array(ShaderKinds.shaders("spatial")).filter(func(path: String) -> bool: return not kinds.has(path, false) and not kinds.has(path, true))
	print("%d kinds%s" % [kinds.all.size(), ", but never saw %s" % ", ".join(missing) if missing else ""])
	quit()

# What's only there once someone catches, drops, swims or opens the menu
func _rare() -> Node3D:
	var all := Node3D.new()
	all.add_child(Prize.new({ kind = "perch", size = 30.0, style = 0 }))
	all.add_child(DroppedStick.new(BoxMesh.new(), PackedVector3Array(), Transform3D.IDENTITY, 0, 1, 0.01))
	var wakes := Wakes.new(world.scene.nature.splashes.wake_material)
	all.add_child(wakes)
	var wake := Wake.new(0.0)
	for i in 4: wake.follow(Vector2(i, 0), true, LOOKS)
	wakes.draw([wake] as Array[Wake], Transform3D.IDENTITY)
	var bolt := LightningBolt.new()
	all.add_child(bolt)
	bolt.strike(0.0, 0.0, 1, 1.0, 0.0, Vector3.ZERO, null)
	all.add_child(BehindMenu.new())
	return all

func _look() -> void:
	await create_timer(LOOKS).timeout
	var things := world.scene.things
	while not things.decorations.is_made(): await process_frame
	kinds.collect(world)
	var ways: Array[GivingWay] = [world.scene.nature.giving_way, things.giving_way]
	ways.append_array(things.deck_ways)
	if things.decorations.party: ways.append(things.decorations.party.giving_way)
	for way in ways: kinds.collect_clear(way)
