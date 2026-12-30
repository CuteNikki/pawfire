extends "res://tests/checks.gd"
# A body that gives: with the same volume, from its feet up, never too much, the same however long frames are, and all of it over at the end

const T := preload("res://tests/switches.gd")
const FRAME := 1.0 / 60
const BEFORE := 90
const AFTER := 150
# How far the volume may be off, as a share, how far feet may be from the ground, in metres, and how much a body gives in a frame
const VOLUME := 0.01
const ON_GROUND := 0.012
const IN_A_FRAME := 0.06
# How much flatter someone has to be to see it from the usual distance, and the most of all
const SEEN := 0.06
const MOST := 0.125
const FAR_DOWN := 25.0
const NEARLY := 0.004

func run() -> void:
	_springs()
	for jump: Array in [[&"idle", &"jump"], [&"walk", &"jump walking"], [&"run", &"jump running"]]: _jumps(jump[0], jump[1])
	_falls()
	_stays_in_water()
	_moves_less()
	for what: StringName in [&"walk", &"run", &"sit", &"lie", &"turn"]: _hardly(what)

func _springs() -> void:
	for gives: float in [-Springy.MOST, -0.05, 0.0, 0.05, Springy.MOST]:
		var size := Springy.size_of(gives)
		is_true(absf(size.x * size.y * size.z - 1.0) < VOLUME, "the volume at %.2f" % gives)
	is_true(absf(Springy.gives(INF)) <= Springy.MOST, "never more than the most")
	var ends: Array[float] = []
	for frames: int in [30, 60, 144]:
		var spring := Springy.new()
		var at := 0.0
		var most := 0.0
		for i in frames:
			at = spring.go(at, 0.05, 1.0 / frames)
			most = maxf(most, at)
			@warning_ignore("integer_division")
			if i == frames / 6 - 1: ends.append(at)
		is_true(most > 0.05 and most < 0.067, "it goes a little too far once: %.3f" % most)
		for i in frames * 2: at = spring.go(at, 0.0, 1.0 / frames)
		is_true(at == 0.0, "and is back exactly")
	is_true(absf(ends[0] - ends[1]) < NEARLY and absf(ends[1] - ends[2]) < NEARLY, "the same with other frames: %s" % [ends])

# What someone's body does from `from` to `to`, as the least and the most that it gives, with all that has to be right in each frame
func _watch(from: StringName, to: StringName, drop := 0.0) -> Vector2:
	var one := T.One.new(self)
	one.starts(from)
	for i in BEFORE: one.step()
	one.starts(to)
	if drop: one.animal.position.y = drop
	var animal := one.animal
	var seen := Vector2.ZERO
	var last := animal.trunk.hips_size.y - 1.0
	var sudden := 0.0
	var volume := 0.0
	var off := 0.0
	var stood := 0
	for i in AFTER:
		one.step()
		var gives := animal.trunk.hips_size.y - 1.0
		seen = Vector2(minf(seen.x, gives), maxf(seen.y, gives))
		sudden = maxf(sudden, absf(gives - last))
		last = gives
		volume = maxf(volume, absf(animal.trunk.hips_size.x * animal.trunk.hips_size.y * animal.trunk.hips_size.z - 1.0))
		volume = maxf(volume, absf(animal.trunk.head_size.x * animal.trunk.head_size.y * animal.trunk.head_size.z - 1.0))
		is_true(absf(animal.trunk.head_size.y - 1.0) <= absf(gives) * 0.5 + VOLUME, "%s: a head gives less than the body" % to)
		# Some feet are lifted in a pose, but one of them is always down
		stood = stood + 1 if one.state.grounded and not one.state.floating and animal.pose.rest == 0.0 else 0
		if stood > 1:
			var low := INF
			for foot: Transform3D in [animal.left_leg.place * animal.left_leg.foot, animal.right_leg.place * animal.right_leg.foot]:
				for spot: Vector3 in [LegJoints.SOLE, LegJoints.TOES, LegJoints.HEEL]: low = minf(low, (animal.trunk.hips * (foot * spot)).y)
			# After a long fall it may have a paw down there as well, which other poses don't
			if to in [&"jump", &"turn"]: off = maxf(off, absf(low - Trunk.GAP))
	is_true(sudden < IN_A_FRAME, "%s > %s: it gives %.3f in a frame" % [from, to, sudden])
	is_true(volume < VOLUME, "%s > %s: the volume is %.3f off" % [from, to, volume])
	is_true(off < ON_GROUND, "%s > %s: feet are %.1f cm off the ground" % [from, to, off * 100.0])
	animal.free()
	return seen

func _jumps(from: StringName, to: StringName) -> void:
	var seen := _watch(from, to)
	is_true(seen.x < -SEEN and seen.x > -MOST, "%s: down to %.3f" % [to, seen.x])
	is_true(seen.y > SEEN and seen.y < MOST, "%s: up to %.3f" % [to, seen.y])

func _falls() -> void:
	var little := _watch(&"idle", &"fall")
	var far := _watch(&"idle", &"fall", FAR_DOWN)
	is_true(far.x < little.x and far.x > -MOST, "a harder landing gives more: %.3f after %.3f" % [far.x, little.x])

func _stays_in_water() -> void:
	var one := T.One.new(self)
	one.starts(&"idle")
	for i in BEFORE: one.step()
	one.starts(&"splash ring")
	var least := 0.0
	for i in AFTER:
		one.step()
		if one.state.floating: least = minf(least, one.animal.trunk.hips_size.y - 1.0)
	is_true(least > -0.05, "water is softer than the ground: %.3f" % least)
	one.animal.free()

func _moves_less() -> void:
	WeatherNow.less_motion = true
	var seen := _watch(&"idle", &"jump")
	WeatherNow.less_motion = false
	is_true(seen.x > -SEEN and seen.y < SEEN, "much less for less motion: %s" % seen)

func _hardly(what: StringName) -> void:
	var seen := _watch(&"idle", what)
	is_true(maxf(-seen.x, seen.y) < 0.075, "%s: only a little, %s" % [what, seen])
