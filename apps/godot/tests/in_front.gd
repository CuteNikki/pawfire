extends "res://tests/checks.gd"
# Whether others make way for the camera when it's about to be in them: godot --headless --path . --script tests/in_front.gd

const FRAME := 1.0 / 60

func run() -> void:
	paint()
	what_it_has()
	await at_the_camp()

# All of a character fades, and nobody else's paint costs more for it
func paint() -> void:
	var one := Animal.new(Looks.parse_saved_look(Presets.ALL.values()[0][0].look))
	var other := Animal.new(Looks.parse_saved_look(Presets.ALL.values()[0][0].look))
	for animal in [one, other]: root.add_child(animal)
	var usual := one.figure.paint.shader
	one.fade(0.3)
	is_true(one.figure.paint.shader != usual and one.figure.paint.get_shader_parameter(&"left_out") == 0.3, "its paint leaves out as much as it should")
	is_true(not Figure.has_lines or one.figure.paint.next_pass.get_shader_parameter(&"left_out") == 0.3, "and so does its line")
	is_true(other.figure.paint.shader == usual and other.figure.paint.next_pass == (Figure.line() if Figure.has_lines else null), "that of others doesn't")
	one.set_distance(3.0, false)
	is_true(not Figure.has_lines or one.figure.paint.next_pass != Figure.line(), "its line still does when its shape is another one")
	one.fade(1.0)
	var casts := func(mesh: MeshInstance3D) -> bool: return mesh.visible and mesh.mesh != null and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	is_true(casts.call(one.figure.mesh) or casts.call(one.figure.caster), "it still has a shadow")
	is_true(not one.figure.mesh.visible or one.figure.mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "and nothing else is drawn of it")
	one.fade(0.0)
	is_true(one.figure.paint.shader == usual and one.figure.mesh.visible and one.figure.mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "then it's painted like before")
	for animal in [one, other]: animal.queue_free()

# What it holds and wears around it goes along
func what_it_has() -> void:
	var one := Avatar.new(Looks.parse_saved_look(Presets.ALL.values()[0][0].look), "Someone")
	root.add_child(one)
	one.animal.has_floatie = true
	one.lamp.hold()
	var ring: MeshInstance3D = one.animal._floatie
	one.lamp.update(FRAME)
	is_true(one.lamp.visible, "a lamp is seen in a paw")
	one.animal.fade(0.8)
	one.lamp.update(FRAME)
	is_true(not one.lamp.visible and one.lamp.light.glow > 0.0, "it goes with whoever holds it, but shines on")
	is_equal(ring.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "only the shadow is left of a floatie")
	one.fade_label(1.0, false, false)
	is_true(one._name_shown < 0.25, "and hardly anything of the name")
	is_true(one.fade_label(1.0, false, true), "but what they say stays")
	one.animal.fade(0.0)
	one.lamp.update(FRAME)
	is_true(one.lamp.visible and ring.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "all of it comes back")
	one.queue_free()

func at_the_camp() -> void:
	change_scene_to_file("res://start.tscn")
	var world: World
	while not world or not world.scene:
		await process_frame
		var main: Main = root.find_child("Main", true, false)
		if main: world = main.world
	var actor := BenchmarkActor.new(world)
	await actor.arrive(8)
	while not actor.is_all_there(): await process_frame
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var company := world.company
	var camera := world.orbit.camera
	var other: RemoteAvatar = world.others.values()[0]
	var eyes := world.player.eyes()
	# On the way from the camera to the player, so far from the camera
	var look := func(away: float, distance: float, frames: int) -> float:
		var way := Vector3(1, 0, 0)
		camera.global_position = eyes + way * distance
		camera.look_at(eyes)
		var at := eyes + way * (distance - away) + Vector3.DOWN * 0.7
		other.motion = RemoteMotion.new(Pose.at(at, 0.0))
		other.animal.position = at
		for i in frames:
			company.show(world.session.now(), FRAME)
		return other.animal.figure.gone
	is_equal(look.call(3.0, 5.2, 30), 0.0, "whoever is further away stays")
	var first: float = look.call(1.2, 5.2, 1)
	is_true(first > 0.0 and first < 0.2, "whoever is right in front of the camera begins to go softly, %.2f" % first)
	is_equal(look.call(1.2, 5.2, 20), 1.0, "and is gone a moment later")
	is_equal(look.call(1.65, 5.2, 20), 1.0, "a small step doesn't bring them back")
	is_equal(look.call(2.5, 5.2, 20), 0.0, "a larger one does")
	is_equal(look.call(1.2, 2.0, 20), 0.0, "with the camera close to the player, whoever stands next to them stays")
	world.orbit.gets_closer = true
	is_equal(look.call(1.2, 5.2, 20), 0.0, "and so does whoever sits on the other side of a board")
	world.orbit.gets_closer = false
	is_equal(world.me.animal.figure.gone, 0.0, "the player's own never goes")
