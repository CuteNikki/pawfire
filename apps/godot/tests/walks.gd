extends "res://tests/checks.gd"
# How everyone gets along: feet that stay where they are while they're down, arms that bend while they swing, and nothing that jumps, also
# when someone sets off, stops, turns, lands or gets into another way

const FRAME := 1.0 / 60
const WALK := 3.6
const RUN := 6.4
# A foot this close to the ground is on it, in metres, and doesn't get along on it faster than this then, in m/s, but for the first and the
# last moment
const DOWN := 0.004
const SLIDES := 0.5
# Feet are down for a moment only, so they're looked at this often in a second, and how many of these belong to touching and leaving it, nearly as long as a frame
const OFTEN := 360
const TOUCHES := 5
# No sole gets into the ground further than this, in metres
const SINKS := 0.012
# How far an elbow bends at least from its straightest to its furthest, in radians, and how much later than its shoulder, as a share of a
# round. Those whose paws have something to do up there bend less.
const BENDS := 0.12
const LATER := 0.03
# How far an arm swings to be one that could look stiff, in radians
const SWINGS := 0.2
# How far a paw, a foot and the head get in a frame at most, seen from its hips, in metres. A foot that stands goes back as fast as its owner
# gets ahead.
const JUMP := 0.083
const FOOT_JUMP := 0.05
const SWEEPS := 1.2
const HEAD_JUMP := 0.045
# Those who are low get up for a jump at the same time, and have less speed for their feet to go along with, in metres
const LOW_MORE := 0.008
const SETTLED := 90
# As slow as with a stick that's hardly pushed, in m/s, and how suddenly a foot may change its speed then, in m/s from one frame to the next
const SLOW := 0.6
const FOOT_SNAPS := 6.0
# How steep a slope can be, as height for each metre, and how far a sole may be in it or off it, in metres
const STEEP := 0.5
const OFF_SLOPE := 0.025
# How high above the ground someone falls, in metres, how quickly someone jumps, in m/s, and for how many frames
const HIGH := 20.0
const RISES := 4.5
const JUMPS := 40

func run() -> void:
	for named: StringName in EveryWay.sets():
		var gait := String(named).get_slice(" ", 0)
		if gait not in ["walk", "run", "sneak", "crawl"]: continue
		for style in EveryWay.styles(named):
			_feet(named, style)
			# Those are where the ground is
			if gait != "crawl": _arms(named, style)
			_goes_on(named, style)
			if gait == "walk": _slowly(named, style)
	for way: Vector2 in [Vector2(0, STEEP), Vector2(0, -STEEP), Vector2(STEEP, 0)]: for named: StringName in [&"walk", &"run", &"crouch", &"sneak", &"fours", &"crawl"]:
		for style in (Poses.ways_of(named).size() if Sneaks.SETS.has(named) else 1): _on_a_slope(named, style, way)
	for named: StringName in [&"jump", &"hover", &"fly", &"soar", &"fall"]: for style in Poses.ways_of(named).size(): _arms(named, style)

static func _someone(named: StringName, style: int) -> EveryWay:
	var one := EveryWay.new({}).does(named, style)
	if one.action == &"walk": one.state.speed = WALK
	elif one.action == &"run": one.state.speed = RUN
	elif one.action == &"fall": one.state.above = HIGH
	elif one.action == &"soar": one.state.speed = Wings.FAST
	return one

static func _step(one: EveryWay, i: int) -> void:
	one.animal.position.z += (one.state.speed if one.state.grounded else 0.0) * FRAME
	one.step(i)

# Where a foot is, seen from its hips
static func _foot(animal: Animal, is_left: bool) -> Transform3D:
	return animal.left_leg.place * animal.left_leg.foot if is_left else animal.right_leg.place * animal.right_leg.foot

static func _foot_place(animal: Animal, is_left: bool) -> Transform3D: return animal.global_transform * animal.trunk.hips * _foot(animal, is_left)

func _feet(named: StringName, style: int) -> void:
	var one := _someone(named, style)
	var animal := one.animal
	# Soles are a little above the ground, or both would flicker
	var ground := Trunk.GAP + Trunk.LEG_AT.y - float(CharacterShapes.info.soles) - LegJoints.LENGTH
	for i in SETTLED: _step(one, i)
	var slides := 0.0
	var sinks := 0.0
	var downs := 0
	for is_left: bool in [true, false]:
		var was: Array[Vector3] = []
		# How fast whatever it stands on got along, for as long as it has been down
		var fast := PackedFloat64Array()
		for i in OFTEN * 2:
			animal.position.z += one.state.speed / OFTEN
			animal.update(one.state, 1.0 / OFTEN)
			var at := _foot_place(animal, is_left)
			var spots: Array[Vector3] = [at * LegJoints.TOES, at * LegJoints.HEEL]
			sinks = maxf(sinks, ground - minf(spots[0].y, spots[1].y))
			if was:
				var on := 0 if was[0].y + spots[0].y < was[1].y + spots[1].y else 1
				if maxf(was[on].y, spots[on].y) < ground + DOWN: fast.append(Vector2(spots[on].x - was[on].x, spots[on].z - was[on].z).length() * OFTEN)
				else:
					for k in range(TOUCHES + 1, fast.size() - TOUCHES + 1):
						downs += 1
						slides = maxf(slides, fast[k])
					fast.clear()
			was = spots
	is_true(downs > 4, "%s: a foot is hardly ever down: %d" % [one.title, downs])
	is_true(slides < SLIDES, "%s: a foot slides at %.2f m/s" % [one.title, slides])
	is_true(sinks < SINKS, "%s: a foot is %.1f cm in the ground" % [one.title, sinks * 100.0])
	animal.free()

func _slowly(named: StringName, style: int) -> void:
	var one := _someone(named, style)
	one.state.speed = SLOW
	var before: Array[PackedVector3Array] = []
	var most := 0.0
	for i in SETTLED * 4:
		_step(one, i)
		var now := PackedVector3Array()
		for is_left: bool in [true, false]:
			var foot := one.animal.trunk.hips * _foot(one.animal, is_left)
			now.append(foot * LegJoints.TOES)
			now.append(foot * LegJoints.HEEL)
		if i > SETTLED: for k in now.size(): most = maxf(most, (now[k] - before[-1][k] * 2.0 + before[-2][k]).length() / FRAME)
		before.append(now)
	is_true(most < FOOT_SNAPS, "%s: a foot changes its speed by %.1f m/s at once when it's slow" % [one.title, most])
	one.animal.free()

# Feet go along with the ground, which climbs by so much to the left and ahead
func _on_a_slope(named: StringName, style: int, climb: Vector2) -> void:
	var one := _someone(named, style)
	var animal := one.animal
	one.state.ground = Vector3(-climb.x, 1.0, -climb.y).normalized()
	var level := Trunk.GAP + Trunk.LEG_AT.y - float(CharacterShapes.info.soles) - LegJoints.LENGTH
	var deepest := INF
	var closest := INF
	for i in SETTLED * 2:
		_step(one, i)
		if i < SETTLED: continue
		for is_left: bool in [true, false]:
			var foot := animal.trunk.hips * _foot(animal, is_left)
			for spot: Vector3 in [LegJoints.TOES, LegJoints.HEEL]:
				var at := foot * spot
				var above := at.y - climb.dot(Vector2(at.x, at.z)) - level
				deepest = minf(deepest, above)
				if animal.pose.hop < DOWN: closest = minf(closest, absf(above))
	is_true(deepest > -OFF_SLOPE, "%s on a slope of %s: a foot is %.1f cm in the ground" % [one.title, climb, -deepest * 100.0])
	is_true(closest < OFF_SLOPE, "%s on a slope of %s: feet are %.1f cm off the ground" % [one.title, climb, closest * 100.0])
	animal.free()

func _arms(named: StringName, style: int) -> void:
	var one := _someone(named, style)
	var pose := one.animal.pose
	var is_jump := one.action == &"jump"
	if not is_jump: for i in SETTLED: _step(one, i)
	for is_left: bool in [true, false]:
		if (pose.left_head if is_left else pose.right_head) > 0.5: continue
		var elbows := PackedFloat64Array()
		var shoulders := PackedFloat64Array()
		var outs := PackedFloat64Array()
		for i in JUMPS if is_jump else 150:
			if is_jump:
				# Up and down again
				if not i: one.animal._airborne = 0.0
				one.animal.position.y = RISES * i * FRAME - RISES * (i * FRAME) ** 2 / (JUMPS * FRAME)
			_step(one, SETTLED + i)
			elbows.append(pose.left_elbow if is_left else pose.right_elbow)
			shoulders.append(pose.left_arm_swing if is_left else pose.right_arm_swing)
			outs.append(pose.left_arm if is_left else pose.right_arm)
		var bends := _far(elbows)
		is_true(bends > BENDS, "%s: an elbow only bends by %.2f" % [one.title, bends])
		var swing := shoulders if _far(shoulders) > _far(outs) else outs
		if _far(swing) < SWINGS: continue
		is_true(_alike(elbows, swing) < 0.985, "%s: an elbow is in step with its shoulder: %.3f" % [one.title, _alike(elbows, swing)])
	one.animal.free()

static func _far(values: PackedFloat64Array) -> float:
	var least := INF
	var most := -INF
	for value in values:
		least = minf(least, value)
		most = maxf(most, value)
	return most - least

# How much two go together, from 0 to 1 for always, in either direction
static func _alike(a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	var middle := Vector2.ZERO
	for i in a.size(): middle += Vector2(a[i], b[i]) / a.size()
	var both := 0.0
	var alone := Vector2.ZERO
	for i in a.size():
		var off := Vector2(a[i], b[i]) - middle
		both += off.x * off.y
		alone += off * off
	return absf(both) / maxf(sqrt(alone.x * alone.y), 0.000001)

# Sets off, turns, runs or walks, stops, jumps and lands into it again, with nothing that's somewhere else from one frame to the next
func _goes_on(named: StringName, style: int) -> void:
	var one := _someone(named, style)
	var animal := one.animal
	var speed := one.state.speed
	var other: float = { WALK: RUN, EveryWay.SNEAKS: EveryWay.SNEAKS / 2.0, EveryWay.CRAWLS: EveryWay.CRAWLS / 2.0 }.get(speed, WALK)
	var before: Array[Vector3] = []
	var most := [0.0, 0.0, 0.0]
	var when := ["", "", ""]
	var turned := 0.0
	for i in 540:
		var part := "stands"
		one.state.grounded = true
		one.state.above = 0.0
		if i < 40: one.state.speed = 0.0
		elif i < 130:
			part = "sets off"
			one.state.speed = minf(speed, (i - 39) * 0.6)
		elif i < 200:
			part = "turns"
			turned += 2.5 * FRAME
		elif i < 270:
			part = "goes faster or slower"
			one.state.speed = move_toward(one.state.speed, other, 0.5)
		elif i < 330:
			part = "goes on as before"
			one.state.speed = move_toward(one.state.speed, speed, 0.5)
		elif i < 360:
			part = "jumps"
			one.state.grounded = false
			var time := (i - 330) / 30.0
			one.state.above = 4.0 * time * (1.0 - time) * 0.7
		elif i < 420: part = "lands"
		elif i < 480:
			part = "stops"
			one.state.speed = maxf(0.0, speed - (i - 419) * 0.6)
		elif i < 500:
			part = "turns on the spot"
			turned += 3.0 * FRAME
		else: part = "stands again"
		animal.rotation.y = turned
		animal.position.y = one.state.above
		animal.position += Vector3(sin(turned), 0, cos(turned)) * one.state.speed * FRAME
		one.step(i)
		# From the hips, as those go up and down with every step
		var now: Array[Vector3] = [
			animal.trunk.hips.affine_inverse() * animal.trunk.chest * ArmSpots.paw(animal, true), animal.trunk.hips.affine_inverse() * animal.trunk.chest * ArmSpots.paw(animal, false),
			_foot(animal, true) * LegJoints.SOLE, _foot(animal, false) * LegJoints.SOLE,
			animal.trunk.hips.affine_inverse() * (animal.trunk.head.origin + animal.trunk.head.basis.y * 0.3),
		]
		if before and i > 5:
			for k in 5:
				var far := now[k].distance_to(before[k])
				if k == 2 or k == 3: far -= maxf(one.state.speed, animal._usual_speed) * FRAME * SWEEPS
				var kind := 0 if k < 2 else (1 if k < 4 else 2)
				if far > most[kind]:
					most[kind] = far
					when[kind] = "%s at %d" % [part, i]
		before = now
	is_true(most[0] < JUMP, "%s: a paw jumps %.1f cm when it %s" % [one.title, most[0] * 100.0, when[0]])
	var more := LOW_MORE if Sneaks.SETS.has(named) else 0.0
	is_true(most[1] < FOOT_JUMP + more, "%s: a foot jumps %.1f cm when it %s" % [one.title, most[1] * 100.0, when[1]])
	is_true(most[2] < HEAD_JUMP + more, "%s: the head jumps %.1f cm when it %s" % [one.title, most[2] * 100.0, when[2]])
	animal.free()
