extends "res://tests/checks.gd"
# Whether long tails stay out of the backs and heads of their owners, whatever those do, and with jumps, landings, turns and wind on top

const STEP := 1.0 / 60
# How long someone gets into it before it's looked at, in seconds, and how often that is then, in frames
const FROM := 0.3
const EVERY := 3
# Along each part it's looked at so many spots
const SPOTS := 4
# How far the middle of a tail may be in someone, in metres
const IN := -0.01
# Jumps: how quickly someone leaves the ground, what pulls them back, both in m/s, and how long all of it is looked at, in seconds
const RISES := 5.0
const GRAVITY := 14.0
const HIGH: Array[float] = [0.0, 3.0]
const JUMPS := 2.6
const TURNS := 7.0
# All of them are kept out of there the same way, so everything there is to do is only looked at with a usual tail and a long one
const DO_ALL: Array[String] = ["cat", "fox"]

# How far out a body is at each height, next to its middle: from its hips up to its neck
var body: Curve = Curve.new()
# Its middle seen from its joint, and how far it reaches from there
var head: Array = FarShadows.HEAD
var worst := {}

func run() -> void:
	_measure()
	var only := OS.get_environment("ONLY").split(",", false)
	for species: String in CharacterShapes.info.species:
		if species in Animal.SHORT_TAILS or (only and species not in only): continue
		worst = { at = -INF, how = "" }
		if species in DO_ALL: for named: StringName in EveryWay.sets(): for style in EveryWay.styles(named):
			var its := String(named).get_slice(" ", 1)
			if its in Gaits.KINDS.values() and Gaits.KINDS.get(StringName(species), Gaits.KINDS.get(species, "")) != its: continue
			_does(EveryWay.new({ species = species }).does(named, style))
		for high in HIGH: for speed: float in [0.0, 3.6, 6.4]: for turns: float in [0.0, TURNS]: _jumps(species, high, speed, turns)
		print("  %s: %.1f cm in it, %s" % [species, worst.at * 100.0, worst.how])
		is_true(worst.at < IN, "the tail of a %s is %.1f cm in it: %s" % [species, worst.at * 100.0, worst.how])

func _measure() -> void:
	var part: CharacterPart = load(CharacterShapes.FOLDER + "cat-body-0.res")
	var far: Dictionary[float, float] = {}
	for i in part.positions.size():
		if part.joints[i * 4] not in [Animal.HIPS, Animal.CHEST]: continue
		var at := part.positions[i]
		if absf(at.x) < 0.04 and at.z < 0.0: far[snappedf(at.y, 0.05)] = maxf(far.get(snappedf(at.y, 0.05), 0.0), -at.z)
	body.max_value = 1.0
	for high in far: if high >= 0.2 and high <= 0.55: body.add_point(Vector2(high, far[high]))

func _does(one: EveryWay) -> void:
	for i in roundi(one.lasts / STEP):
		one.step(i, STEP)
		if i * STEP >= FROM and i % EVERY == 0: _look(one.animal, "%s after %.1f s" % [one.title, i * STEP])
	one.animal.free()

func _jumps(species: String, high: float, speed: float, turns: float) -> void:
	var one := EveryWay.new({ species = species })
	var animal := one.animal
	one.state.speed = speed
	var rise := RISES
	animal.position.y = high
	one.state.grounded = false
	for i in roundi(JUMPS / STEP):
		if not one.state.grounded:
			rise -= GRAVITY * STEP
			animal.position.y = maxf(0.0, animal.position.y + rise * STEP)
			one.state.grounded = animal.position.y == 0.0
			one.state.above = animal.position.y
		animal.rotation.y += turns * STEP
		animal.position += Vector3(sin(animal.rotation.y), 0, cos(animal.rotation.y)) * speed * STEP
		animal.update(one.state, STEP)
		_look(animal, "jumps from %.0f m at %.1f m/s, turning at %.0f, after %.2f s" % [high, speed, turns, i * STEP])
	animal.free()

func _look(animal: Animal, how: String) -> void:
	var bones := animal._skeleton
	var end: Array = CharacterShapes.species(animal.look.species).tail.end.spot
	var hips := bones.get_bone_global_pose(Animal.HIPS)
	var chest := bones.get_bone_global_pose(Animal.CHEST)
	var skull := bones.get_bone_global_pose(Animal.HEAD)
	for part in range(1, Tail.PARTS):
		var from := bones.get_bone_global_pose(Animal.TAIL + part)
		var to := bones.get_bone_global_pose(Animal.TAIL + part + 1).origin if part + 1 < Tail.PARTS else from * Vector3(end[0], end[1], end[2])
		for k in SPOTS:
			var spot := from.origin.lerp(to, (k + 1.0) / SPOTS)
			var in_ := maxf(_in_body(hips.affine_inverse() * spot + Animal.HIPS_AT, false), _in_body(chest.affine_inverse() * spot + Animal.CHEST_AT, true))
			var up: Vector3 = (skull.affine_inverse() * spot - head[0]) / head[1]
			in_ = maxf(in_, (1.0 - up.length()) * head[1].z)
			if in_ > worst.at: worst = { at = in_, how = how }

func _in_body(at: Vector3, is_chest: bool) -> float:
	if at.y < (0.33 if is_chest else 0.2) or at.y > (0.55 if is_chest else 0.36): return -INF
	return body.sample(at.y) - Vector2(at.x, at.z).length()
