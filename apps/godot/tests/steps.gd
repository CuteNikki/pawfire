extends "res://tests/checks.gd"
# Every move of a dance and every way of an emote: that legs and elbows do something in it, that feet stay on the ground, stand still while
# they carry somebody and keep out of each other, and that nothing jumps, from one move to the next either. And that nobody freezes.

const FRAME := 1.0 / 60
const JOINTS := 4
# The joints of both feet in the shapes, which has others than the skeleton
const FEET: Array[int] = [22, 23]
const ALL_OF_IT := 0.9
# Every so many corners of a foot are looked at
const CORNERS := 5
const SPECIES: Array[String] = ["cat", "mouse"]
# What each leg and each elbow does at least, in metres that some corner of a foot gets around, and in radians against the upper arm
const LEG_MOVES := 0.03
const ELBOW_MOVES := 0.15
# The same for emotes, which have less time for it, and only from when it's in the middle of them on
const LEG_STIRS := 0.012
const ELBOW_STIRS := 0.05
# In so many frames of an emote some part of it gets this far, in metres
const WINDOW := 15
const STIRS := 0.003
# How far lower a foot may be than when someone stands, which is 12 mm above the ground, and what counts as standing on it, in metres
const IN := 0.01
const STANDS := 0.003
# How far a foot on the ground may get in a frame, and in those that turn on their feet or set off for long steps
const SLIDES := 0.009
const TURNS: Dictionary[StringName, float] = { &"_twist": 0.011, &"_spin": 0.011, &"_waltz": 0.011, &"_vine": 0.011 }
const FOOT_JUMPS := 0.045
const PAW_JUMPS := 0.075
const HEAD_JUMPS := 0.03
# The same for a paw of someone who gets into the middle of a turn or out of it
const PAW_TURNS := 0.085
# How far into another foot a corner may be, as a share of that foot
const IN_A_FOOT := 0.72
# How close to where they always stand feet are when a phrase ends
const HOME := 0.025
# The first of what's watched may still be on the way out of standing there
const SETTLES := 40
const PHRASES := 2
# Dances that go on for a while, and what starts and ends in the middle of a move
const SEEDS: Array[int] = [4711, 90210, 777]
const LONG := 45.0
const STOPS := 9
# What two screens may differ by, as they have no frames at the same moment
const SAME := 0.02

var body: CharacterPart
var soles: Dictionary[int, PackedInt32Array] = {}
var middles: Dictionary[int, AABB] = {}

func run() -> void:
	# What someone does before and after a dance is up to chance
	seed(SEEDS[0])
	for species in SPECIES:
		_look_at(species)
		for style in Dances.MOVES.size(): _moves(species, &"dance", style)
		for emote: StringName in Emotes.SETS: for style in Poses.ways_of(emote).size(): _moves(species, emote, style)
	_look_at(SPECIES[0])
	for seed_ in SEEDS: _goes_on(seed_)
	_starts_and_stops()
	_same_everywhere()
	_all_come()

func _look_at(species: String) -> void:
	body = load(CharacterShapes.FOLDER + species + "-body-0.res")
	for foot in FEET:
		var all := PackedInt32Array()
		var box := AABB()
		for i in body.positions.size():
			if body.joints[i * JOINTS] != foot or body.weights[i * JOINTS] < ALL_OF_IT: continue
			box = AABB(body.positions[i], Vector3.ZERO) if not all else box.expand(body.positions[i])
			all.append(i)
		soles[foot] = PackedInt32Array()
		for i in range(0, all.size(), CORNERS): soles[foot].append(all[i])
		middles[foot] = box

static func _bones(animal: Animal) -> Array[Transform3D]:
	var bones: Array[Transform3D] = []
	for bind in animal.figure.skin.get_bind_count(): bones.append(animal.figure.skeleton.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
	return bones

# Where the corners of a foot are
func _foot(bones: Array[Transform3D], foot: int) -> PackedVector3Array:
	var found := PackedVector3Array()
	for i in soles[foot]:
		var at := Vector3.ZERO
		for k in range(i * JOINTS, (i + 1) * JOINTS): at += bones[body.joints[k]] * body.positions[i] * body.weights[k]
		found.append(at)
	return found

static func _low(spots: PackedVector3Array) -> float:
	var least := INF
	for at in spots: least = minf(least, at.y)
	return least

static func _middle(spots: PackedVector3Array) -> Vector3:
	var all := Vector3.ZERO
	for at in spots: all += at
	return all / spots.size()

# How far the corners of one are from the middle of the other, where 1 is its edge
func _apart(spots: PackedVector3Array, bones: Array[Transform3D], other: int) -> float:
	var back := bones[other].affine_inverse()
	var box := middles[other]
	var least := INF
	for at in spots: least = minf(least, ((back * at - box.get_center()) / (box.size / 2.0)).length())
	return least

# Which way a lower arm points, seen from the upper one
static func _bends(animal: Animal, is_left: bool) -> Vector2:
	var elbow := animal.pose.left_elbow if is_left else animal.pose.right_elbow
	return Vector2.from_angle(animal.pose.left_elbow_way if is_left else animal.pose.right_elbow_way) * elbow

func _moves(species: String, action: StringName, style: int) -> void:
	var dances := action == &"dance"
	var named: StringName = (Poses.ways_of(action)[style] as Callable).get_method()
	var one := EveryWay.new({ species = species, back = "none" }).does(action, style)
	var animal := one.animal
	var least: Dictionary[int, PackedVector3Array] = {}
	var most: Dictionary[int, PackedVector3Array] = {}
	var before: Dictionary[int, PackedVector3Array] = {}
	var arm_from: Array[Vector2] = [Vector2.INF, Vector2.INF]
	var arm_to: Array[Vector2] = [-Vector2.INF, -Vector2.INF]
	var bent_least: Array[float] = [INF, INF]
	var bent_most: Array[float] = [-INF, -INF]
	var home := _bones(animal)
	animal.update(one.state, FRAME)
	var ground := INF
	var lowest := INF
	var slides := 0.0
	var foot_jump := 0.0
	var apart := INF
	var off := 0.0
	home = _bones(animal)
	for foot in FEET: ground = minf(ground, _low(_foot(home, foot)))
	var phrase := roundi(Dances.PHRASE / FRAME)
	var frames := phrase * PHRASES + SETTLES if dances else int(one.lasts / FRAME)
	var watched := {}
	var least_move := INF
	for i in frames:
		one.step(i)
		var bones := _bones(animal)
		for foot in FEET:
			var spots := _foot(bones, foot)
			var low := _low(spots)
			lowest = minf(lowest, low)
			if foot in before:
				var was := before[foot]
				var by := _middle(spots) - _middle(was)
				foot_jump = maxf(foot_jump, by.length())
				if i > SETTLES and low < ground + STANDS and _low(was) < ground + STANDS:
					# What's on the ground of it, as the rest may tip
					var stays := INF
					for k in spots.size(): if spots[k].y < ground + STANDS * 2.0: stays = minf(stays, Vector2(spots[k].x - was[k].x, spots[k].z - was[k].z).length())
					if stays < INF: slides = maxf(slides, stays)
			before[foot] = spots
			if i < SETTLES: continue
			if foot not in least:
				least[foot] = spots.duplicate()
				most[foot] = spots.duplicate()
			for k in spots.size():
				least[foot][k] = least[foot][k].min(spots[k])
				most[foot][k] = most[foot][k].max(spots[k])
		apart = minf(apart, minf(_apart(before[FEET[0]], bones, FEET[1]), _apart(before[FEET[1]], bones, FEET[0])))
		for side in 2:
			var bends := _bends(animal, side == 0)
			if i < SETTLES: continue
			arm_from[side] = arm_from[side].min(bends)
			arm_to[side] = arm_to[side].max(bends)
			bent_least[side] = minf(bent_least[side], ArmSpots.bend(animal, side == 0))
			bent_most[side] = maxf(bent_most[side], ArmSpots.bend(animal, side == 0))
		if not dances and i % WINDOW == 0 and i > SETTLES / 2.0 and i < frames - WINDOW * 1.5:
			var spots := _parts(animal, before)
			if watched:
				var moved := 0.0
				for part: String in spots: moved = maxf(moved, (spots[part] as Vector3).distance_to(watched[part]))
				least_move = minf(least_move, moved)
			watched = spots
		if dances and i > SETTLES and absf(fposmod(animal._choreography.time + Dances.PHRASE / 2.0, Dances.PHRASE) - Dances.PHRASE / 2.0) < FRAME / 2.0:
			for foot in FEET: off = maxf(off, _middle(before[foot]).distance_to(_middle(_foot(home, foot))))
	animal.free()
	var name_ := "%s, %s" % [species, named]
	for foot in FEET:
		var moves := 0.0
		for k in least[foot].size(): moves = maxf(moves, least[foot][k].distance_to(most[foot][k]))
		is_true(moves >= (LEG_MOVES if dances else LEG_STIRS), "%s: a leg only gets around by %.1f cm" % [name_, moves * 100.0])
	for side in 2:
		# Where it's told to go, or where a paw that reaches for something takes it
		var bends := maxf(arm_from[side].distance_to(arm_to[side]), bent_most[side] - bent_least[side])
		is_true(bends >= (ELBOW_MOVES if dances else ELBOW_STIRS), "%s: an elbow only moves by %.2f" % [name_, bends])
	is_true(lowest >= ground - IN, "%s: a foot is %.1f mm in the ground" % [name_, (ground - lowest) * 1000.0])
	is_true(slides <= TURNS.get(named, SLIDES), "%s: a foot that stands slides by %.1f mm" % [name_, slides * 1000.0])
	is_true(foot_jump <= FOOT_JUMPS, "%s: a foot jumps %.1f cm" % [name_, foot_jump * 100.0])
	is_true(apart >= IN_A_FOOT, "%s: one foot is in the other, %.2f from its middle" % [name_, apart])
	is_true(least_move >= STIRS, "%s: it doesn't move for a while, or only by %.1f mm" % [name_, least_move * 1000.0])
	is_true(off <= HOME, "%s: a foot is %.1f cm from where it always stands when a phrase ends" % [name_, off * 100.0])

# Where whatever can be seen moving is
static func _parts(animal: Animal, feet: Dictionary[int, PackedVector3Array]) -> Dictionary[String, Vector3]:
	var chest := animal.figure.skeleton.get_bone_global_pose(Bones.CHEST)
	var head := animal.figure.skeleton.get_bone_global_pose(Bones.HEAD)
	return {
		"left foot": _middle(feet[FEET[0]]), "right foot": _middle(feet[FEET[1]]), "head": head.origin,
		"left paw": chest * ArmSpots.paw(animal, true), "right paw": chest * ArmSpots.paw(animal, false),
	}

# Nothing jumps from one frame to the next, whatever comes after what. Returns how it is then.
func _watch(animal: Animal, state: Animal.State, before: Dictionary, most: Dictionary) -> void:
	animal.update(state, FRAME)
	var bones := _bones(animal)
	var now := _parts(animal, { FEET[0]: _foot(bones, FEET[0]), FEET[1]: _foot(bones, FEET[1]) })
	for part: String in now:
		if part in before: most[part] = maxf(most.get(part, 0.0), (now[part] as Vector3).distance_to(before[part]))
		before[part] = now[part]

func _judge(what: String, most: Dictionary, paws := PAW_JUMPS) -> void:
	for part: String in most:
		var may := HEAD_JUMPS if part == "head" else (FOOT_JUMPS if "foot" in part else paws)
		is_true(most[part] <= may, "%s: the %s jumps %.1f cm" % [what, part, most[part] * 100.0])

func _make() -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ species = SPECIES[0], hat = "none", clothes = "none", neck = "none", back = "none" }, true))
	root.add_child(animal)
	animal.set_who("someone")
	return animal

func _stands() -> Animal.State:
	var state := Animal.State.new()
	state.grounded = true
	state.rain = &"none"
	return state

func _goes_on(seed_: int) -> void:
	var animal := _make()
	var state := _stands()
	var before := {}
	var most := {}
	animal.play(&"dance", Choreography.new(seed_, 0.0))
	for i in int(LONG / FRAME):
		state.time = i * FRAME * 1000.0
		_watch(animal, state, before, most)
	_judge("dance %d" % seed_, most)
	animal.free()

func _starts_and_stops() -> void:
	for style in Dances.MOVES.size():
		var animal := _make()
		var state := _stands()
		var before := {}
		var most := {}
		var time := 0.0
		for stop in STOPS:
			# Somewhere else in its phrase each time
			animal.play(&"dance", Choreography.new(style, time * 1000.0))
			for part in 2:
				for i in int(Dances.PHRASE * (0.35 if part == 0 else 0.2) / FRAME):
					time += FRAME
					state.time = time * 1000.0
					_watch(animal, state, before, most)
				animal.emote = &""
		_judge("%s, begun and ended anywhere" % (Dances.MOVES[style] as Callable).get_method(), most, PAW_TURNS)
		animal.free()

# Someone who came later, with other frames, sees the same
func _same_everywhere() -> void:
	const SINCE := 5_432_100.0
	const LATE := 7.3
	var early := _make()
	var late := _make()
	for one: Animal in [early, late]: one.play(&"dance", Choreography.new(SEEDS[0], SINCE))
	var state := _stands()
	for i in int(20.0 / FRAME):
		state.time = SINCE + i * FRAME * 1000.0
		early.update(state, FRAME)
	var steps := ceili((20.0 - LATE) / 0.021)
	for i in steps + 1:
		state.time = SINCE + (LATE + (20.0 - LATE - FRAME) * i / steps) * 1000.0
		late.update(state, (20.0 - LATE - FRAME) / steps)
	is_true(early.dance().style == late.dance().style, "both screens are at the same move")
	for joint: StringName in [&"left_leg", &"right_leg", &"left_knee", &"shift", &"left_arm", &"right_arm", &"left_elbow", &"right_elbow", &"chest_twist"]:
		is_true(absf(early.pose.get(joint) - late.pose.get(joint)) < SAME, "%s is %.3f on one screen and %.3f on the other" % [joint, early.pose.get(joint), late.pose.get(joint)])
	early.free()
	late.free()
	# Those who began at other moments are on the same beat
	var one := Choreography.new(SEEDS[0], SINCE)
	var other := Choreography.new(SEEDS[1], SINCE + 12_345.0)
	one.at(20.0)
	other.at(20.0 - 12.345)
	is_true(absf(fposmod(one.time - other.time + 1.0, Dances.PHRASE) - 1.0) < 0.001, "everybody dances to the same beat")

# Moves with a number of their own stay what they are, and a mixed dance gets to all of them
func _all_come() -> void:
	for i in Protocol.DANCE_MOVES.size():
		var picked := Choreography.new(i, 0.0)
		picked.at(100.0)
		is_true(picked.style == i, "%s stays that" % Protocol.DANCE_MOVES[i])
	for style in Dances.MOVES.size():
		var pose := Joints.new()
		var turned := 0.0
		for i in 60:
			(Dances.MOVES[style] as Callable).call(pose.reset(), Dances.PHRASE * i / 60.0, 0.0)
			turned = maxf(turned, absf(pose.twist))
		is_true((turned > PI) == (style in Dances.TURNS), "%s is known for whether it turns around" % (Dances.MOVES[style] as Callable).get_method())
	var mixed := Choreography.new(SEEDS[0], 0.0)
	var seen: Dictionary[int, bool] = {}
	var was := -1
	var last_change := 0.0
	var early := 0
	for i in int(Dances.PHRASE * Dances.MOVES.size() * 4.0 / 0.05):
		mixed.at(i * 0.05)
		if mixed.style != was:
			if was >= 0 and fmod(mixed.time, Dances.PHRASE) > 0.05: early += 1
			was = mixed.style
			last_change = mixed.time
		seen[mixed.style] = true
	is_true(seen.size() == Dances.MOVES.size(), "a long dance has %d of %d moves" % [seen.size(), Dances.MOVES.size()])
	is_true(early == 0, "%d moves change in the middle of a phrase" % early)
