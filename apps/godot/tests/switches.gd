extends "res://tests/checks.gd"
# Everything someone can do, and from each of it to everything else: nothing of a body may be thrown into the next thing or stop dead.
# What counts is how suddenly the speed of a part of it changes, seen from its hips.

const FRAME := 1.0 / 60
const RUN := 6.4
const WALK := 3.6
# How long someone does something before it changes, and how long the change is watched, in frames
const BEFORE := 70
const AFTER := 55
const JUMP_SPEED := 6.8
const GRAVITY := 17.0
const FALLS_FROM := 12.0
# How quickly players get faster and slower, in m/s for each second
const PUSH := 38.0
# How many of the worst are listed with LIST in the environment
const LISTED := 100000

const DOES: Array[StringName] = [
	&"idle", &"walk", &"run", &"turn", &"jump", &"jump walking", &"jump running", &"fall", &"sit", &"dangle", &"lie", &"lieLeft", &"lieBack", &"lieRight", &"sleep", &"dance", &"pat", &"hug",
	&"float", &"swim", &"sink", &"wade", &"splash", &"splash ring", &"splash wading", &"hover", &"fly", &"soar", &"lamp", &"rod", &"stick", &"ball", &"type", &"sit typing", &"ring", &"burn",
	&"rain", &"blizzard", &"warm", &"wonders", &"crouch", &"sneak", &"fours", &"crawl", &"doze", &"doze sit",
]

class One extends RefCounted:
	var animal: Animal
	var state := Animal.State.new()
	var does := &""
	var time := 0.0
	var rise := 0.0
	var speed := 0.0

	func _init(tree: SceneTree, wears := {}) -> void:
		animal = Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ hat = "none", clothes = "none", species = "cat" }, true).merged(wears, true))
		tree.root.add_child(animal)
		animal.set_who("someone")
		animal._time = 0.0
		state.grounded = true
		state.rain = &"none"

	func starts(what: StringName) -> void:
		# Whoever does something else after dozing has been asleep for long
		state.dozed = 0.0 if does else INF
		does = what
		time = 0.0
		animal.stop_looping()
		animal.emote = &""
		animal.has_lamp = false
		animal.fishing = null
		animal.notice = null
		animal.has_floatie = what in [&"float", &"swim", &"ring", &"splash ring"]
		var was_up := animal.position.y
		speed = 0.0
		state.grounded = true
		state.flies = false
		state.sinking = false
		state.floating = false
		state.dangling = false
		state.is_typing = false
		state.above = 0.0
		state.depth = 0.0
		state.low = 0
		state.dozes = what in [&"doze", &"doze sit"]
		state.place = &""
		state.rain = &"none"
		animal.position.y = 0.0
		# Nobody flies onto the ground faster than they can run there
		if what not in [&"fly", &"soar"]: state.speed = minf(state.speed, RUN)
		match what:
			&"crouch", &"sneak", &"fours", &"crawl":
				state.low = Sneaks.CRAWLS if what in [&"fours", &"crawl"] else Sneaks.CROUCHES
				speed = { &"sneak": EveryWay.SNEAKS, &"crawl": EveryWay.CRAWLS }.get(what, 0.0)
			&"doze": pass
			&"doze sit": animal.play(&"sit")
			&"walk": speed = WALK
			&"run": speed = RUN
			&"jump", &"jump walking", &"jump running", &"splash", &"splash ring", &"splash wading":
				state.grounded = false
				rise = JUMP_SPEED
				speed = WALK if what == &"jump walking" else (RUN if what == &"jump running" else 0.0)
			&"fall":
				state.grounded = false
				animal.position.y = FALLS_FROM
				rise = 0.0
			&"dangle":
				animal.play(&"sit")
				state.dangling = true
			&"dance": animal.play(&"dance", Choreography.new(3, 0))
			&"hug": animal.play(&"hug", Choreography.new(0, 0))
			&"float", &"swim":
				state.floating = true
				state.depth = INF
				speed = WALK / 2.0 if what == &"swim" else 0.0
			&"sink":
				state.sinking = true
				state.grounded = false
				state.depth = INF
				state.above = -1.0
			&"wade":
				state.depth = 0.4
				speed = WALK / 2.0
			&"hover", &"fly", &"soar":
				state.grounded = false
				state.flies = true
				state.above = 5.0
				speed = { &"hover": 0.0, &"fly": RUN, &"soar": 14.0 }[what]
			&"lamp":
				animal.has_lamp = true
				animal.lamp = Vector3(0.16, 0.05, 0.27)
			&"rod", &"stick", &"ball":
				var doing := EveryWay.Waits.new()
				doing.its = what
				doing.has_right = true
				doing.right = EveryWay.HOLDS
				animal.fishing = doing
			&"type": state.is_typing = true
			&"sit typing":
				animal.play(&"sit")
				state.is_typing = true
			&"rain", &"blizzard":
				state.place = what
				state.rain = &"falls"
			&"warm": state.place = &"warm"
			&"wonders":
				var notice := Notice.new()
				notice.feeling = &"wonder"
				notice.at = Vector3(-3.0, 3.0, 3.0)
				notice.lasts = 4.0
				animal.notice = notice
			&"idle", &"turn", &"ring", &"burn": pass
			_: animal.play(what, null, "", 0)
		if was_up and state.grounded:
			time = 0.0
			# It's put there, and didn't fall all of that way within a frame
			animal._was_high = 0.0

	func step() -> void:
		time += FRAME
		state.speed = move_toward(state.speed, speed, PUSH * FRAME)
		if animal.notice: animal.notice.time = time
		if state.dozes: state.dozed += FRAME
		if does == &"turn": animal.rotation.y += 4.0 * FRAME
		if not state.grounded and not state.flies and not state.sinking:
			rise -= GRAVITY * FRAME
			animal.position.y += rise * FRAME
			state.above = maxf(0.0, animal.position.y)
			if animal.position.y <= 0.0:
				animal.position.y = 0.0
				state.above = 0.0
				state.grounded = does != &"splash"
				if does == &"splash":
					state.sinking = true
					state.depth = INF
				elif does == &"splash ring":
					state.floating = true
					state.depth = INF
				elif does == &"splash wading": state.depth = 0.4
		animal.update(state, FRAME)

	# Where its parts are, in metres: paws, feet, head and the top of its body, seen from the middle of its hips, and the hips themselves
	func spots() -> PackedVector3Array:
		var hips := animal.trunk.hips
		var chest := animal.trunk.chest
		var found := PackedVector3Array()
		for is_left: bool in [true, false]:
			found.append(animal.global_transform.affine_inverse() * animal.paw_spot(is_left))
		found.append(hips * (animal.left_leg.place * (animal.left_leg.foot * LegJoints.SOLE)))
		found.append(hips * (animal.right_leg.place * (animal.right_leg.foot * LegJoints.SOLE)))
		found.append(animal.trunk.head * Vector3(0, 0.2, 0.2))
		found.append(chest * Vector3(0, 0.1, 0))
		found.append(hips.origin)
		return found

const PARTS := ["left paw", "right paw", "left foot", "right foot", "head", "chest", "hips"]
# How far speeds may change in a frame, in m/s: as they do anyway while doing the same thing, and this much more
const MOST: Array[float] = [7.0, 7.0, 4.0, 4.0, 2.6, 1.8, 1.8]
# Pushing off the ground is quick, or a jump would come too late: the head is down there in the first frame, as it doesn't go up with the rest yet
const MOST_JUMPING: Array[float] = [7.0, 7.0, 3.6, 3.6, 13.5, 4.6, 4.4]
# And landing is, where hips drop between the knees at once
const MOST_LANDING: Array[float] = [7.0, 7.0, 4.0, 4.0, 3.4, 3.2, 3.0]
# Rolling over, whatever is lowest lies on the ground, which is another part of the body all the time
const MOST_ROLLING: Array[float] = [6.0, 6.0, 3.6, 3.6, 3.4, 3.4, 3.4]
const PUSHES_OFF: Array[StringName] = [&"jump", &"jump walking", &"jump running", &"splash", &"splash ring", &"splash wading"]

# On paws, players get up before they jump, and before water carries them
const COMES_BETWEEN: Dictionary[StringName, Array] = {
	&"fours": PUSHES_OFF + [&"float", &"swim"], &"crawl": PUSHES_OFF + [&"float", &"swim"], &"sneak": [&"float", &"swim"], &"crouch": [&"float", &"swim"],
}

var _usual := {}

func run() -> void:
	var does: Array[StringName] = DOES.duplicate()
	for what: StringName in Animal.EMOTE_SECONDS: if what not in does: does.append(what)
	var only := OS.get_environment("ONLY").split(",", false)
	for what in does: _usual[what] = _usually(what)
	var found: Array[Dictionary] = []
	for from in does: for to in does:
		if (from == to and from not in Animal.EMOTE_SECONDS) or to in COMES_BETWEEN.get(from, []): continue
		if only and StringName(from) not in Array(only) and StringName(to) not in Array(only): continue
		found.append_array(_from_to(from, to))
	if OS.get_environment("LIST"):
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.over > b.over)
		var sum := PackedFloat32Array()
		sum.resize(PARTS.size())
		var count := 0
		for one in found:
			sum[one.part] += one.worst
			if one.over > 1.0: count += 1
		for i in PARTS.size(): print("L %s: %.3f on average" % [PARTS[i], sum[i] * PARTS.size() / found.size()])
		print("L %d of %d too sudden" % [count, found.size()])
		for i in mini(LISTED, found.size()): print("L %-13s > %-13s %-10s %.2f m/s in frame %d, fastest %.1f m/s" % [found[i].from, found[i].to, PARTS[found[i].part], found[i].worst, found[i].at, found[i].fastest])
	for one in found: is_true(one.over <= 1.0, "%s > %s: the %s changes its speed by %.2f m/s within frame %d" % [one.from, one.to, PARTS[one.part], one.worst, one.at])

# How suddenly each part moves while someone just goes on
func _usually(what: StringName) -> PackedFloat32Array:
	var one := One.new(self)
	one.starts(what)
	for i in BEFORE: one.step()
	var most := _watch(one, AFTER)
	one.animal.free()
	return most[0]

func _from_to(from: StringName, to: StringName) -> Array[Dictionary]:
	var one := One.new(self)
	one.starts(from)
	var before := one.spots()
	var last := before
	# A jump is changed on its way, and everything else once it's all there
	var waits := 20 if one.state.above > 0.0 or not one.state.grounded else BEFORE
	for i in waits:
		last = before
		before = one.spots()
		one.step()
	var now := one.spots()
	last = before
	before = now
	var went_up := one.rise * FRAME if one.state.above > 0.0 and not one.state.flies else 0.0
	one.starts(to)
	var most := _watch(one, AFTER, before, last, went_up)
	one.animal.free()
	var found: Array[Dictionary] = []
	for part in PARTS.size():
		var usual := maxf(_usual[from][part], _usual[to][part])
		found.append({ from = from, to = to, part = part, worst = most[0][part], fastest = most[1][part], at = int(most[2][part]), over = (most[0][part] - usual) / _most(from, to)[part] })
	return found

static func _most(from: StringName, to: StringName) -> Array[float]:
	if to in PUSHES_OFF: return MOST_JUMPING
	# The water catches whoever falls into it as the ground does
	if from in PUSHES_OFF or from == &"fall": return MOST_LANDING
	return MOST_ROLLING if Animal.is_lying(from) else MOST

# The largest change of speed of each part within a frame, the largest speed, and when that was
func _watch(one: One, frames: int, before := PackedVector3Array(), last := PackedVector3Array(), went_up := 0.0) -> Array[PackedFloat32Array]:
	var worst := PackedFloat32Array()
	var fastest := PackedFloat32Array()
	var at := PackedFloat32Array()
	worst.resize(PARTS.size())
	fastest.resize(PARTS.size())
	at.resize(PARTS.size())
	var high := one.animal.position.y
	for i in frames:
		one.step()
		var now := one.spots()
		var up := one.animal.position.y - high
		high = one.animal.position.y
		var thrown := (up - went_up) / FRAME
		went_up = up
		if last: for part in PARTS.size():
			var speed := (now[part] - before[part]) / FRAME
			var change := speed - (before[part] - last[part]) / FRAME
			# Whoever is thrown up or stopped by the ground is so with all they are, and a part that stays behind then goes on smoothly
			var sudden := minf(change.length(), (change + Vector3.UP * thrown).length())
			if sudden > worst[part]:
				worst[part] = sudden
				at[part] = i
			fastest[part] = maxf(fastest[part], speed.length())
		last = before
		before = now
	return [worst, fastest, at]
