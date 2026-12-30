extends "res://tests/checks.gd"
# Everything that's done while standing, sitting or walking, one way after the other: no arm in the head, no paw in head, chest or hips, none of
# them too long, and no jumps

const FRAME := EveryWay.FRAME
# How long it takes to get into it, in seconds
const BEGINS := 0.6
# How far the middle of an arm stays out of the head, that of a paw out of the head and the body, and the furthest a paw gets in a frame,
# in metres. Arms that wag are fast. Someone who hides gets closest to the head, by a breath more or less: tried at 40 moments of it.
const ARM_OUT := 0.012
const PAW_OUT := 0.035
const HANGS_OUT := 0.008
# On all fours paws stand below the chest and pass the hips, so they're closer to both
const BELOW_CHEST := 0.012
const BELOW_HIPS := 0.005
const JUMP := 0.075
# How far an arm at least is bent at its elbow in an emote, if it's raised this far, in radians, as a straight one looks like a tube. Not
# while it goes up or down, in seconds after it began and before it ends.
const BENT := 0.5
const RAISED := 0.95
const GOES_UP := 0.6
const GOES_DOWN := 0.65
# An arm that gets further than this in a frame is on its way from one place to another, in metres, and may be straight for a moment
const PASSES := 0.02
# Folded arms, whose paws are this far apart in clothes, from middle to middle in metres, as they'd look like one
const FOLDS: Array[String] = ["_love_4", "_cry_4", "_grumpy_2", "_laugh_2"]
const PAWS_APART := 0.08
# No arm is longer than this from its shoulder over its elbow to its paw, in metres
const LONGEST := 0.26
# How far something turns in a step, in radians, and how far down it gets by that at most, in metres
const TURNS := 0.005
const EVENLY := 0.005
# What's worn on the back, for the middle of a paw: how far it goes to each side, and how far back it begins, in metres
const BAG := Vector2(0.14, 0.1)
# Sets in which arms are somewhere else than beside the body: on the ground, in the air, or around somebody
const NOT_HERE: Array[StringName] = [&"lie", &"lieLeft", &"lieRight", &"lieBack", &"sleep", &"hover", &"fly", &"soar", &"fall", &"jump"]
# What's how many seconds behind
const FOLLOWS: Dictionary[StringName, float] = {
	&"chest_lean": 0.045, &"chest_sway": 0.045, &"chest_twist": 0.045,
	&"left_arm": 0.08, &"right_arm": 0.08, &"nod": 0.08, &"tilt": 0.08, &"head_turn": 0.08,
	&"left_arm_swing": 0.12, &"right_arm_swing": 0.12, &"left_elbow": 0.12, &"right_elbow": 0.12, &"left_elbow_way": 0.12, &"right_elbow_way": 0.12,
	&"tail_wag": 0.12, &"tail_lift": 0.12, &"tail_swing": 0.12,
}

func run() -> void:
	for named: StringName in EveryWay.sets():
		if named in NOT_HERE: continue
		for style in EveryWay.styles(named): _look_at(_someone().does(named, style))
	for clothes: String in Looks.CLOTHES: if clothes != "none":
		for emote: StringName in Emotes.SETS: for style in Poses.ways_of(emote).size(): _look_at(EveryWay.new({ clothes = clothes }).does(emote, style), clothes)
	for emote: StringName in [&"idle", &"sit"]: for manner in EveryWay.MANNERS: for at in EveryWay.spots(): _look_at(_someone().does(emote, 0).reacts(manner, at))
	_look_at(_someone().does(&"idle", 0).reacts(&"", Vector3(0, 1, EveryWay.FAR)))
	for named: StringName in EveryWay.sets():
		if named in NOT_HERE: continue
		for style in EveryWay.styles(named): _stays_off(named, style)
	for emote: StringName in Emotes.SETS: _use_the_free_paw(emote)
	for part: String in ["head", "chest", "hips", "leftArm", "leftLeg"]: _rests_evenly(part)
	for named: StringName in EveryWay.sets(): if named not in Gaits.SETS and named not in Airs.SETS: for take: Callable in Poses.ways_of(named): _follow(take)

# What comes later than the rest is the same as if everything had been worked out for back then
func _follow(take: Callable) -> void:
	var off := 0.0
	for i in 60:
		var time := i * 0.11
		var pose := Joints.new()
		Poses.perform(take, pose, time)
		for key: StringName in FOLLOWS:
			var then := Joints.new()
			take.call(then, maxf(0.0, time - FOLLOWS[key]), 0.0)
			off = maxf(off, absf(float(then.get(key)) - float(pose.get(key))))
	is_true(off < 0.0001, "%s: something that follows is %.4f off" % [take.get_method(), off])

# No paw goes into what's worn on the back
func _stays_off(named: StringName, style: int) -> void:
	var one := EveryWay.new({ back = "backpack" }).does(named, style)
	var animal := one.animal
	var into := INF
	for i in int(one.lasts / FRAME):
		one.step(i)
		if i * FRAME < BEGINS: continue
		for is_left: bool in [true, false]:
			if (animal.left_arm.holds if is_left else animal.right_arm.holds) > 0.01: continue
			var paw := ArmSpots.paw(animal, is_left)
			into = minf(into, maxf(absf(paw.x) - BAG.x, paw.z + BAG.y))
	is_true(into > 0.0, "%s: a paw is %.1f cm in what's on the back" % [one.title, -into * 100.0])
	animal.free()

# With a lamp in one paw, all ways of an emote are done with the other one
func _use_the_free_paw(emote: StringName) -> void:
	for side: int in [1, -1]:
		var one := _someone().does(emote, 0)
		one.holds(&"lamp")
		one.animal._takes.side = side
		for i in 10: one.step(i)
		is_equal(one.animal._way_side, 1, "%s: the free paw" % emote)
		one.animal.free()

# How low a part gets while it turns slowly never goes in steps, or whoever sits or lies would hop
func _rests_evenly(part: String) -> void:
	var step := 0.0
	for start in 6:
		var before := INF
		for i in ceili(TAU / TURNS):
			var low := CharacterShapes.lowest(part, Transform3D(Basis.from_euler(Vector3(i * TURNS, 0.0, start * 0.5)), Vector3.ZERO))
			if before < INF: step = maxf(step, absf(low - before))
			before = low
	is_true(step < EVENLY, "%s: goes %.2f cm in a step while it turns" % [part, step * 100.0])

func _someone() -> EveryWay: return EveryWay.new({})

func _look_at(one: EveryWay, clothes := "none") -> void:
	var animal := one.animal
	var arm := INF
	var head := INF
	var body := INF
	var hips := INF
	var long := 0.0
	var jump := 0.0
	var bent := INF
	var apart := INF
	var folds := one.title.get_slice(": ", 1) in FOLDS
	var before := {}
	var ends: float = Animal.EMOTE_SECONDS.get(one.action, INF) - GOES_DOWN if one.action in Emotes.SETS else 0.0
	for i in int(one.lasts / FRAME):
		one.step(i)
		for is_left: bool in [true, false]:
			if (animal.left_arm.holds if is_left else animal.right_arm.holds) > 0.01: continue
			var paw := ArmSpots.paw(animal, is_left)
			arm = minf(arm, ArmSpots.arm_out_of_head(animal, is_left))
			head = minf(head, ArmSpots.out_of_head(animal, paw))
			if (animal.pose.left_reach if is_left else animal.pose.right_reach) == 0.0:
				body = minf(body, ArmSpots.out_of_chest(paw))
				hips = minf(hips, ArmSpots.out_of_hips(animal, paw))
			long = maxf(long, ArmSpots.length(animal, is_left))
			var is_calm: bool = is_left in before and paw.distance_to(before[is_left]) < PASSES
			if is_left in before and i * FRAME > (0.1 if one.action in Animal.EMOTE_SECONDS else BEGINS): jump = maxf(jump, paw.distance_to(before[is_left]))
			before[is_left] = paw
			if is_calm and i * FRAME > GOES_UP and i * FRAME < ends and ArmSpots.raised(animal, is_left) > RAISED: bent = minf(bent, ArmSpots.bend(animal, is_left))
		if folds and i * FRAME > GOES_UP and i * FRAME < ends: apart = minf(apart, ArmSpots.paw(animal, true).distance_to(ArmSpots.paw(animal, false)))
	var which := one.title if clothes == "none" else "%s in %s" % [one.title, clothes]
	is_true(arm >= ARM_OUT, "%s: an arm is %.1f cm out of the head" % [which, arm * 100.0])
	is_true(head >= PAW_OUT, "%s: a paw is %.1f cm out of the head" % [which, head * 100.0])
	is_true(body >= (BELOW_CHEST if one.action == &"crawl" else PAW_OUT), "%s: a paw is %.1f cm out of the chest" % [which, body * 100.0])
	is_true(hips >= (BELOW_HIPS if one.action == &"crawl" else HANGS_OUT), "%s: a paw is %.1f cm out of the hips" % [which, hips * 100.0])
	is_true(long <= LONGEST, "%s: an arm is %.1f cm long" % [which, long * 100.0])
	is_true(bent >= BENT, "%s: a raised arm is bent by %.2f" % [which, bent])
	if folds: is_true(apart >= (PAWS_APART if clothes != "none" else 0.0), "%s: the paws are %.1f cm apart" % [which, apart * 100.0])
	is_true(jump <= JUMP, "%s: a paw gets %.1f cm in a frame" % [which, jump * 100.0])
	animal.free()
