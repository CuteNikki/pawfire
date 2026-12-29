extends "res://tests/checks.gd"
# Whether a fishing rod and a stick with food come into the paw and go away again without the arm ever going behind the back, as
# tests/lamp.gd has it for lanterns and torches

const FRAME := 1.0 / 60
const BEFORE := 40
const AFTER := 80
# How much further back than without anything a paw may get if that's behind the middle of the chest, in metres
const BACK_MOST := 0.03
# The furthest a paw gets in a frame beyond what it does anyway, in metres
const JUMP := 0.06
# And the furthest the thing itself does, where the paw holds it, in metres
const THING_JUMPS := 0.1
const SPEEDS: Dictionary[StringName, float] = { &"idle": 0.0, &"walk": 3.6, &"sit": 0.0 }
const THINGS: Array[StringName] = [&"rod", &"catch", &"roast", &"food"]
# After how many frames it's put away again: once it's out, and while it still comes out
const HOLDS: Array[int] = [80, 8, 20]

func run() -> void:
	Here.land = FlatLand.new(0.3, Vector2(0.0, 1.3), 20.0)
	for species: String in ["cat", "monkey"]: for thing in THINGS: for does in SPEEDS: for held in HOLDS:
		var named := "%s, %s, %s, held for %d frames" % [species, thing, does, held]
		var got := _watch(species, thing, does, held)
		var usual := _watch(species, &"", does, held)
		is_true(got.back >= minf(usual.back, 0.0) - BACK_MOST, "%s: the paw is %.1f cm behind the chest, %.1f without it" % [named, -got.back * 100.0, -usual.back * 100.0])
		is_true(got.paw <= usual.paw + JUMP, "%s: the paw goes %.1f cm in a frame, %.1f without it" % [named, got.paw * 100.0, usual.paw * 100.0])
		is_true(got.thing <= usual.paw + THING_JUMPS, "%s: it goes %.1f cm in a frame" % [named, got.thing * 100.0])
		is_true(got.gone, "%s: nothing of it is left" % named)

func _watch(species: String, thing: StringName, does: StringName, held: int) -> Dictionary:
	var look := Looks.random_look(PawRandom.new(7).next).merged({ species = species, hat = "none", clothes = "none", back = "none" }, true)
	var animal := Animal.new(look)
	root.add_child(animal)
	animal.position.y = 0.3
	animal.set_who("someone")
	animal._time = 0.0
	var angler := Angler.new(animal)
	var skewer := Skewer.new(animal)
	for one: Node in [angler, skewer]: root.add_child(one)
	var state := Animal.State.new()
	state.grounded = true
	state.rain = &"none"
	state.speed = SPEEDS[does]
	if does == &"sit": animal.play(&"sit")
	var found := { back = INF, paw = 0.0, thing = 0.0, gone = false }
	var paw := Vector3.INF
	var before := Vector3.INF
	for i in BEFORE + held + AFTER:
		if i == BEFORE:
			match thing:
				&"rod": angler.cast(Vector2(0, 5))
				&"catch": angler.carry({ kind = "boot", size = 0.4, style = 0 })
				&"roast": skewer.take({ food = "marshmallow", since = 0.0, taken = null })
				&"food": skewer.take({ food = "marshmallow", since = 0.0, taken = 9000.0 })
		if i == BEFORE + held:
			angler.stop()
			skewer.stop()
		animal.update(state, FRAME)
		angler.update(FRAME)
		skewer.update(FRAME, 9000.0)
		var now := ArmSpots.paw(animal, false)
		if i >= BEFORE:
			found.back = minf(found.back, now.z)
			found.paw = maxf(found.paw, now.distance_to(paw))
		paw = now
		var shown: Node3D = angler._rod if angler._rod.visible else (skewer._stick if skewer._stick.visible else null)
		if shown and before.is_finite(): found.thing = maxf(found.thing, shown.global_position.distance_to(before))
		before = shown.global_position if shown else Vector3.INF
	found.gone = not animal.fishing and not animal.snacking and not angler._rod.visible and not skewer._stick.visible
	for one: Node in [angler, skewer, animal]: one.free()
	return found
