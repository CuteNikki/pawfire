extends "res://tests/checks.gd"
# Whether a lantern or torch comes into the paw and goes away again without the arm ever going behind the back or folding up there

const FRAME := 1.0 / 60
const BEFORE := 40
const HELD := 70
const AFTER := 70
# How much further back than without a lamp a paw may get if that's behind the middle of the chest, in metres
const BACK_MOST := 0.03
# The furthest a paw and an elbow get in a frame beyond what they do anyway, in metres
const JUMP := 0.045
# After how many frames it doesn't count anymore how someone was made
const SETTLED := 5
const SPEEDS: Dictionary[StringName, float] = { &"idle": 0.0, &"walk": 3.6, &"run": 6.4, &"sit": 0.0, &"wade": 1.8 }
# After how many frames it's put away again: once it's out, and while it still comes out
const HOLDS := [HELD, 6, 14]

# One way of waiting with a lamp, and the calmest there is without one
class Fixed extends Takes:
	var its_style := 0

	func update(action: StringName, _seed: int, time: float, _count: int) -> void:
		style = its_style if action in Waiting.SETS else 0
		side = 1
		since = time

func run() -> void:
	_comes_and_goes()
	for does: StringName in [&"idle", &"sit"]: _whatever_it_did(does)

# However they stand or sit there with it, the arm doesn't come out of that once it's put away
func _whatever_it_did(does: StringName) -> void:
	var ways: Array = Waiting.SETS[StringName(does + " lamp")]
	for style in ways.size():
		var named := "%s %s" % [does, (ways[style] as Callable).get_method()]
		var got := _watch("cat", "lantern", does, HELD, true, style)
		var usual := _watch("cat", "lantern", does, HELD, false, style)
		is_true(got.back >= minf(usual.back, 0.0) - BACK_MOST, "%s: the paw is %.1f cm behind the chest, %.1f without it" % [named, -got.back * 100.0, -usual.back * 100.0])
		is_true(got.paw <= usual.paw + JUMP, "%s: the paw goes %.1f cm in a frame" % [named, got.paw * 100.0])

func _comes_and_goes() -> void:
	for species: String in ["cat", "bunny", "monkey"]: for kind: String in Looks.LIGHTS: for does in SPEEDS:
		for held: int in HOLDS:
			var named := "%s, %s, %s, held for %d frames" % [species, kind, does, held]
			var got := _watch(species, kind, does, held, true)
			var usual := _watch(species, kind, does, held, false)
			is_true(got.back >= minf(usual.back, 0.0) - BACK_MOST, "%s: the paw is %.1f cm behind the chest, %.1f without it" % [named, -got.back * 100.0, -usual.back * 100.0])
			is_true(got.paw <= usual.paw + JUMP, "%s: the paw goes %.1f cm in a frame, %.1f without it" % [named, got.paw * 100.0, usual.paw * 100.0])
			is_true(got.elbow <= usual.elbow + JUMP, "%s: the elbow goes %.1f cm in a frame, %.1f without it" % [named, got.elbow * 100.0, usual.elbow * 100.0])
			is_true(got.gone, "%s: nothing of it is left" % named)
			is_true(held < HELD or got.lit, "%s: it shines" % named)

func _watch(species: String, kind: String, does: StringName, held: int, has: bool, style := -1) -> Dictionary:
	var look := Looks.random_look(PawRandom.new(7).next).merged({ species = species, light = kind, hat = "none", clothes = "none", back = "none" }, true)
	var animal := Animal.new(look)
	root.add_child(animal)
	animal.set_who("someone")
	animal._time = 0.0
	if style >= 0:
		var takes := Fixed.new()
		takes.its_style = style
		animal._takes = takes
	var lamp := Lamp.new(animal, look)
	root.add_child(lamp)
	var state := Animal.State.new()
	state.grounded = true
	state.rain = &"none"
	state.speed = SPEEDS[does]
	if does == &"sit": animal.play(&"sit")
	if does == &"wade":
		state.depth = 0.3
		animal.position.y = -0.3
	var found := { back = INF, paw = 0.0, elbow = 0.0, lit = false, gone = false }
	var paw := Vector3.INF
	var elbow := Vector3.INF
	for i in BEFORE + held + AFTER:
		lamp.on = has and i >= BEFORE and i < BEFORE + held
		lamp.reach(FRAME)
		animal.update(state, FRAME)
		lamp.update(FRAME)
		var paw_now := ArmSpots.paw(animal, true)
		var elbow_now := ArmSpots.elbow(animal, true)
		# Without it, also how it gets there: behind its back, say, which is as far as from there to a lantern
		if i >= BEFORE or (not has and i >= SETTLED):
			found.back = minf(found.back, paw_now.z)
			found.paw = maxf(found.paw, paw_now.distance_to(paw))
			found.elbow = maxf(found.elbow, elbow_now.distance_to(elbow))
			found.lit = found.lit or lamp.strength == 1.0
		paw = paw_now
		elbow = elbow_now
	found.gone = not lamp.visible and not animal.has_lamp and lamp.strength == 0.0
	lamp.free()
	animal.free()
	return found
