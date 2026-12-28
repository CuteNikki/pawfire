extends "res://tests/checks.gd"
# One thing right after the other: no paw whips around the body, no arm snaps when it begins to fold, and nobody hops when sitting down or getting up

const FRAME := EveryWay.FRAME
# The furthest a paw gets in a frame, in metres
const JUMP := 0.076
# How long the first one takes, and how long the second one is looked at, in frames
const FIRST := 50
const SECOND := 60
# How much more an arm is folded in every step, in radians, and how far its paw gets by that at most, in metres
const FOLDS := 0.02
const FOLDS_BY := 0.012
# How much faster or slower a head goes up or down from one frame to the next at most, in metres
const HOPS := 0.02

# With paws behind the back, on the seat, and far up
const FIRSTS: Array[Array] = [[&"shy", 2], [&"sit", 0], [&"stretch", 2]]

func run() -> void:
	for clothes: String in ["none", "raincoat"]:
		for first in FIRSTS: for emote: StringName in Emotes.SETS: for style in Poses.ways_of(emote).size(): _follows(clothes, first, emote, style)
	for clothes: String in Looks.CLOTHES:
		for way: float in [0.0, 1.2, -1.2]: _folds(clothes, way)
		_sits(clothes)

func _follows(clothes: String, first: Array, emote: StringName, style: int) -> void:
	var one := EveryWay.new({ clothes = clothes }).does(first[0], first[1])
	for i in FIRST: one.step(i)
	one.animal.emote = &""
	one.does(emote, style)
	var before: Dictionary[bool, Vector3] = {}
	var jump := 0.0
	for i in SECOND:
		one.step(i)
		for left: bool in [true, false]:
			var paw := ArmSpots.paw(one.animal, left)
			if left in before: jump = maxf(jump, paw.distance_to(before[left]))
			before[left] = paw
	is_true(jump <= JUMP, "%s %d in %s after %s: a paw gets %.1f cm in a frame" % [emote, style + 1, clothes, first[0], jump * 100.0])
	one.animal.free()

func _folds(clothes: String, way: float) -> void:
	var animal := EveryWay.new({ clothes = clothes }).animal
	var before := Vector3.INF
	var step := 0.0
	for i in 40:
		var pose := Joints.new()
		pose.left_elbow = i * FOLDS
		pose.left_elbow_way = way
		animal.pose = pose
		animal._apply()
		var paw := ArmSpots.paw(animal, true)
		if before.is_finite(): step = maxf(step, paw.distance_to(before))
		before = paw
	is_true(step <= FOLDS_BY, "%s, folded %.1f: a paw gets %.1f cm in a step" % [clothes, way, step * 100.0])
	animal.free()

func _sits(clothes: String) -> void:
	# Bent forward is where the ground is reached at once
	var one := EveryWay.new({ clothes = clothes }).does(&"bow", 1)
	for i in FIRST: one.step(i)
	var most := 0.0
	for what: StringName in [&"lie", &"bow", &"sit", &"bow"]:
		one.animal._takes.its_style = int(what == &"bow")
		one.animal.play(what)
		var last := one.animal.chest_place().origin.y
		var speed := 0.0
		for i in SECOND:
			one.step(i)
			var now := one.animal.chest_place().origin.y
			most = maxf(most, absf(now - last - speed))
			speed = now - last
			last = now
	is_true(most <= HOPS, "%s: hops %.1f cm when it sits down or gets up" % [clothes, most * 100.0])
	one.animal.free()
