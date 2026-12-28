extends "res://tests/checks.gd"
# Everything that's done while standing, sitting or walking, one way after the other: no arm in the head, no paw in head, chest or hips, none of
# them too long, and no jumps

const FRAME := EveryWay.FRAME
# How long it takes to get into it, in seconds
const BEGINS := 0.6
# How far the middle of an arm stays out of the head, that of a paw out of the head and the body, and the furthest a paw gets in a frame,
# in metres. Arms that wag are fast.
const ARM_OUT := 0.023
const PAW_OUT := 0.035
const HANGS_OUT := 0.008
const JUMP := 0.075
# How far an arm at least is bent at its elbow in an emote, if it's raised this far, in radians, as a straight one looks like a tube. Not
# while it goes up or down, in seconds after it began and before it ends.
const BENT := 0.5
const RAISED := 0.95
const GOES_UP := 0.6
const GOES_DOWN := 0.65
# No arm is longer than this from its shoulder over its elbow to its paw, in metres
const LONGEST := 0.26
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
		for style in Poses.ways_of(named).size(): _look_at(_someone().does(named, style))
	for emote: StringName in [&"idle", &"sit"]: for manner in EveryWay.MANNERS: for at in EveryWay.spots(): _look_at(_someone().does(emote, 0).reacts(manner, at))
	_look_at(_someone().does(&"idle", 0).reacts(&"", Vector3(0, 1, EveryWay.FAR)))
	for named: StringName in EveryWay.sets(): for take: Callable in Poses.ways_of(named): _follow(take)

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

func _someone() -> EveryWay: return EveryWay.new({})

func _look_at(one: EveryWay) -> void:
	var animal := one.animal
	var arm := INF
	var head := INF
	var body := INF
	var hips := INF
	var long := 0.0
	var jump := 0.0
	var bent := INF
	var before := {}
	var ends: float = Animal.EMOTE_SECONDS.get(one.action, INF) - GOES_DOWN if one.action in Emotes.SETS else 0.0
	for i in int(one.lasts / FRAME):
		one.step(i)
		for is_left: bool in [true, false]:
			if (animal._left_holds if is_left else animal._right_holds) > 0.01: continue
			var paw := ArmSpots.paw(animal, is_left)
			arm = minf(arm, ArmSpots.arm_out_of_head(animal, is_left))
			head = minf(head, ArmSpots.out_of_head(animal, paw))
			if (animal.pose.left_reach if is_left else animal.pose.right_reach) == 0.0:
				body = minf(body, ArmSpots.out_of_chest(paw))
				hips = minf(hips, ArmSpots.out_of_hips(animal, paw))
			long = maxf(long, ArmSpots.length(animal, is_left))
			if is_left in before and i * FRAME > (0.1 if one.action in Animal.EMOTE_SECONDS else BEGINS): jump = maxf(jump, paw.distance_to(before[is_left]))
			before[is_left] = paw
			if i * FRAME > GOES_UP and i * FRAME < ends and ArmSpots.raised(animal, is_left) > RAISED: bent = minf(bent, ArmSpots.bend(animal, is_left))
	var which := one.title
	is_true(arm >= ARM_OUT, "%s: an arm is %.1f cm out of the head" % [which, arm * 100.0])
	is_true(head >= PAW_OUT, "%s: a paw is %.1f cm out of the head" % [which, head * 100.0])
	is_true(body >= PAW_OUT, "%s: a paw is %.1f cm out of the chest" % [which, body * 100.0])
	is_true(hips >= HANGS_OUT, "%s: a paw is %.1f cm out of the hips" % [which, hips * 100.0])
	is_true(long <= LONGEST, "%s: an arm is %.1f cm long" % [which, long * 100.0])
	is_true(bent >= BENT, "%s: a raised arm is bent by %.2f" % [which, bent])
	is_true(jump <= JUMP, "%s: a paw gets %.1f cm in a frame" % [which, jump * 100.0])
	animal.free()
