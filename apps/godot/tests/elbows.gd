extends "res://tests/checks.gd"
# Whether arms fold at their elbows as the poses say, stay as they were without that, and never go into head or chest

const FRAME := 1.0 / 60
const LASTS := 5.0
# Those that fold their arms, by set
const FOLDS: Dictionary[StringName, Array] = { &"dance": [&"_dance_5", &"_dance_9"], &"wave": [&"_wave_1"], &"hug": [&"hug"] }
# How far the middle of an arm stays out of the head, that of a paw out of head and chest, and the furthest a paw gets in a frame, in metres
const ARM_OUT := 0.025
const PAW_OUT := 0.035
const JUMP := 0.06
# No arm looks longer than this from its shoulder over its elbow to its paw, in metres
const LONGEST := 0.42
const NEAR := 0.0001

class Fixed extends Takes:
	var its_style := 0

	func update(_action: StringName, _seed: int, time: float, _count: int) -> void:
		style = its_style
		since = time

func run() -> void:
	_folds()
	_mirrors()
	for action in FOLDS: for style in Poses.ways_of(action).size():
		var method := (Poses.ways_of(action)[style] as Callable).get_method()
		if method not in FOLDS[action]: continue
		for clothes: String in ["none", "sweater"]: _stays_out(action, style, method, clothes)

# The upper part goes where the arm says, and the lower one where the elbow does
func _folds() -> void:
	var animal := _make("none")
	animal.pose.left_arm = 1.2
	animal._apply()
	is_true(animal._left_bend == Vector3.ZERO and animal._left_longer == 0.0, "an arm is straight by itself")
	var upper := animal._left_turn * Vector3.DOWN
	for way: float in [0.0, Poses.ELBOW_UP, Poses.ELBOW_DOWN]:
		animal.pose.left_elbow = 1.3
		animal.pose.left_elbow_way = way
		animal._apply()
		var elbow := ArmSpots.elbow(animal, true)
		is_true((elbow - animal._left_at).normalized().distance_to(upper) < NEAR, "the upper part stays where it is, folded to %.1f" % way)
		var lower := (ArmSpots.paw(animal, true) - elbow).normalized()
		is_true(absf(lower.angle_to(upper) - 1.3) < NEAR, "how far it's folded to %.1f" % way)
		var goes: Vector3 = { 0.0: Vector3.BACK, Poses.ELBOW_UP: Vector3.UP, Poses.ELBOW_DOWN: Vector3.DOWN }[way]
		is_true(lower.dot(goes) > upper.dot(goes) + 0.3, "it's folded the way it should be, to %.1f" % way)
	animal.free()

func _mirrors() -> void:
	var animal := _make("none")
	for one: Array in [[0.7, -0.3, 1.1, 0.6], [2.0, 0.2, -0.5, -1.0]]:
		animal.pose.left_arm = one[0]
		animal.pose.left_arm_swing = one[1]
		animal.pose.left_elbow = one[2]
		animal.pose.left_elbow_way = one[3]
		animal._apply()
		var left := ArmSpots.elbow(animal, true)
		var paw := ArmSpots.paw(animal, true)
		animal.pose.mirror()
		animal._apply()
		var right := ArmSpots.elbow(animal, false)
		is_true(right.distance_to(left * Vector3(-1, 1, 1)) < NEAR, "the right elbow is the left one in a mirror")
		is_true(ArmSpots.paw(animal, false).distance_to(paw * Vector3(-1, 1, 1)) < NEAR, "and so is the paw")
		animal.pose.mirror()
	animal.free()

func _stays_out(action: StringName, style: int, what: StringName, clothes: String) -> void:
	var animal := _make(clothes)
	(animal._takes as Fixed).its_style = style
	animal.play(action, Choreography.new(style, 0) if action != &"wave" else null)
	var state := Animal.State.new()
	state.grounded = true
	state.rain = &"none"
	var arm := INF
	var paw_head := INF
	var paw_chest := INF
	var jump := 0.0
	var longest := 0.0
	var before := {}
	for i in int(minf(LASTS, Animal.EMOTE_SECONDS.get(action, LASTS)) / FRAME):
		animal.update(state, FRAME)
		for is_left: bool in [true, false]:
			var now := ArmSpots.paw(animal, is_left)
			arm = minf(arm, ArmSpots.arm_out_of_head(animal, is_left))
			paw_head = minf(paw_head, ArmSpots.out_of_head(animal, now))
			paw_chest = minf(paw_chest, ArmSpots.out_of_chest(now))
			longest = maxf(longest, ArmSpots.length(animal, is_left))
			if before.has(is_left): jump = maxf(jump, now.distance_to(before[is_left]))
			before[is_left] = now
	animal.free()
	var padding: float = CharacterShapes.info.thickness[clothes]
	is_true(arm >= ARM_OUT, "%s: an arm is %.1f cm out of the head" % [what, arm * 100.0])
	is_true(paw_head >= PAW_OUT, "%s: a paw is %.1f cm out of the head" % [what, paw_head * 100.0])
	is_true(paw_chest >= PAW_OUT + padding, "%s with %s: a paw is %.1f cm out of the chest" % [what, clothes, (paw_chest - padding) * 100.0])
	is_true(jump <= JUMP, "%s: a paw jumps %.1f cm" % [what, jump * 100.0])
	is_true(longest <= LONGEST, "%s: an arm is %.1f cm long" % [what, longest * 100.0])

func _make(clothes: String) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ hat = "none", clothes = clothes }, true))
	root.add_child(animal)
	animal.set_who("someone")
	animal._takes = Fixed.new()
	return animal
