extends Node
# What each part of the world costs: starts the whole game, and once it's settled leaves out one after the other.
# In a browser: -- --scene=res://tests/scenes/parts.tscn

const SETTLES := 14.0

var game := Main.new()

func _ready() -> void:
	add_child(game)
	await get_tree().create_timer(SETTLES).timeout
	game.world.orbit.is_off = true
	await _tell("all", func(_on: bool) -> void: pass)
	var world: World = game.world
	for light: Light3D in world.find_children("*", "Light3D", true, false):
		if light.visible: await _tell("shadows of %s %s" % [light.get_class(), light.name], func(on: bool) -> void: light.shadow_enabled = on)
	for light: Light3D in world.find_children("*", "Light3D", true, false):
		if light.visible: await _tell("light %s %s" % [light.get_class(), light.name], func(on: bool) -> void: light.visible = on)
	for parent: Node in [world, world.scene, world.scene.nature, world.scene.things, world.heaven]:
		for part: Node in parent.get_children():
			if part is Node3D and part.visible and not part is Light3D and part != world.scene: await _tell("%s/%s" % [parent.get_script().get_global_name(), part.get_script().get_global_name() if part.get_script() else str(part.name)], func(on: bool) -> void: part.visible = on)
	print("PARTS DONE")

var _before := Vector3.ZERO

func _count() -> Vector3:
	for i in 3: await RenderingServer.frame_post_draw
	return Vector3(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), 0)

func _tell(name_of: String, turn: Callable) -> void:
	var with: Vector3 = await _count()
	turn.call(false)
	var without: Vector3 = await _count()
	turn.call(true)
	if name_of == "all": print("PART all: %dk triangles, %d calls" % [with.x / 1000, with.y])
	elif with.x - without.x > 2000: print("PART %s: %dk, %d calls" % [name_of, (with.x - without.x) / 1000, with.y - without.y])
