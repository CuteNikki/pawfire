extends "res://tests/checks.gd"
# Pats as the world plays them, with both of them moving: the paw gets onto the head or the hat, with the same paw all the time, an arm
# that's only as long as an arm, air between their heads, and no jump from the first moment until it's over

const FRAME := 1.0 / 60
# In seconds: until the paw is there, until it goes back, and until both stand there again
const THERE := 0.85
const GOES := 2.4
const OVER := 3.8
# From when on it no longer reaches for that head, as `World` has it
const BOWS := 2.75
# How far the middle of the paw is from the spot at most, in metres, and for those who don't duck, whose heads are out of reach
const TOUCHES := 0.07
# For how much of the time it may be a little further away, as it only follows so quickly when a brim ends, and how far
const SLIPS := 0.1
const SLIPS_TO := 0.1
const TOUCHES_LYING := 0.16
const LONGEST := 0.26
# The furthest a paw and a head get in a frame, in metres
const PAW_JUMP := 0.085
const HEAD_JUMP := 0.037
# When one of them does something else in the middle of it: how fast that one runs, in m/s, and how far a body and a paw get in a frame
const RUNS := 4.0
# How high above the ground whoever jumps is, in metres
const HOP := 0.3
const BODY_JUMP := 0.045
const RUSHES := 0.11
# How much later than the first one the second one begins, in frames
const LATER := 24
# How far apart their heads stay while it pats, in metres
const AIR := 0.01
# How far glasses may be in the other one's head, as they end right at it, in metres
const TOUCHES_GLASSES := 0.002
# How long it takes to make room for a new hat, in seconds
const ROOM_AFTER := 0.6
# How far they can be in each other for a moment while one of them only begins to pat back
const GRAZES := 0.04
# How many pairs of hats may be so wide that only another angle works
const FEW := 4
# How far off a head a paw can get while that one turns around, in metres, at whatever moment of its breathing and bobbing
const STRAYS := 0.092
# How far up on the head the paw is at least, in radians from its middle: at its side, and not under its chin
const UP := -0.1
# How far anybody's shape may change, as nobody is pressed flat for a pat, and how high up feet may be, in metres
const KEEPS_SHAPE := 0.03
const ON_TOES := 0.03

# How far apart two with rings are at least, in metres, so that those only touch
const RINGS := { "whom": 0.5, "one": 0.5, "both": 0.67 }

# How many moments those with rings begin at, and how far apart those are, in seconds, for what they do by themselves to be different in each
const MOMENTS := 8
const MOMENT := 1.37

# How much later than usual it is for those who are made
var _later := 0.0

func run() -> void:
	var n := 0
	var around: Array[String] = []
	for hat: String in Looks.HATS: for angle: float in [Pats.SIDE, -Pats.SIDE]: for sits: bool in [false, true]:
		n += 1
		_pat({ hat = hat, angle = angle, how = &"sit" if sits else &"", style = n % 4, species = Looks.SPECIES[n % Looks.SPECIES.size()] })
	for own_hat: String in Looks.HATS: _pat({ own_hat = own_hat, angle = Pats.SIDE, style = 1 })
	# Every kind with every other
	for one in Looks.SPECIES.size(): for other in Looks.SPECIES.size():
		n += 1
		_pat({ own_species = Looks.SPECIES[one], species = Looks.SPECIES[other], hat = Looks.HATS[n % Looks.HATS.size()], angle = Pats.SIDE if n % 2 else -Pats.SIDE, style = n % 4 })
	for up: float in [-0.12, 0.12, 0.3, 0.45]: for how: StringName in [&"", &"sit"]: if Pats.gets_there(Pats.SIDE, how == &"sit", "none", "none", -up): _pat({ up = up, how = how })
	# Every head and hat is within reach from its side, or for few of them from a little further around, as long as they stand on the same level
	for hat: String in CharacterShapes.info.crowns: for own_hat: String in CharacterShapes.info.crowns: for sits: bool in [false, true]:
		if not Pats.gets_there(Pats.SIDE, sits, hat, own_hat, 0.0): around.append(hat)
		is_true([Pats.SIDE, Pats.SIDE - PI / 4.0, Pats.SIDE + PI / 4.0].any(func(angle: float) -> bool: return Pats.gets_there(angle, sits, hat, own_hat, 0.0)), "%s with %s%s: out of reach" % [hat, own_hat, " sitting" if sits else ""])
	is_true(around.size() <= FEW, "%d are out of reach from their side" % around.size())
	# On top of a log there's not always room at someone's side
	for angle: float in [0.0, 0.7, PI / 2.0, 2.2, PI]: for how: StringName in [&"", &"sit"]: _pat({ angle = angle, how = how })
	for style in 4: for how: StringName in [&"lie", &"sleep"]: _pat({ how = how, style = style })
	# In swim rings, on land and in the water
	for ring: String in ["whom", "one", "both"]: for floats: bool in [false, true]: for angle: float in [Pats.SIDE, -Pats.SIDE, 0.0, PI]:
		_pat({ ring = ring, floats = floats, angle = angle })
	for floats: bool in [false, true]: for hat: String in ["straw", "mushroom"]: _pat({ ring = "both", floats = floats, hat = hat, angle = Pats.SIDE })
	for how: StringName in [&"dance", &"cheer"]: _pat({ how = how, angle = Pats.SIDE })
	# Someone in the browser game stands further away, and turned to one side
	for turned: float in [-1.35, 1.35]: _pat({ angle = 0.9, apart = 0.85, turned = turned })
	_pat({ angle = Pats.SIDE, leaves = true })
	_pat({ angle = Pats.SIDE, slow = true })
	# The free paw, wherever there's room
	for angle: float in [-Pats.SIDE, Pats.SIDE]: _pat({ angle = angle, lamp = true })
	for what: StringName in [&"sits", &"lies", &"gets up", &"runs off", &"jumps", &"is left"]: for when: float in [0.5, 1.6]: _changes(what, when)
	for hats: Array in [["none", "mushroom"], ["mushroom", "none"], ["witch", "straw"]]: for sits: bool in [false, true]: _new_hat(hats[0], hats[1], sits)
	# And two who pat each other, at once or one after the other. Whoever does that later than this walks to a place of their own first.
	for late: float in [0.0, 0.4, 1.0, 1.6, 2.5]: for hats: Array in [["none", "none"], ["straw", "none"], ["mushroom", "witch"]]: for angle: float in [Pats.SIDE, -Pats.SIDE]: _each_other(late, hats, angle)
	for when: float in [0.6, 1.0, 1.8]: for hats: Array in [["none", "none"], ["straw", "none"], ["none", "witch"]]: for angle: float in [Pats.SIDE, -Pats.SIDE]: _sits_instead(when, hats, angle)
	for i in MOMENTS:
		_later = i * MOMENT
		for late: float in [0.0, 1.0]: for rings: int in [1, 2]: for floats: bool in [false, true]: _each_other(late, ["none", "none"], Pats.SIDE, rings, floats)
	_later = 0.0
	# With things on their faces, from where those aren't in the way
	for glasses: String in Looks.GLASSES: if glasses != "none": _faces({ glasses = glasses })
	for face: String in Looks.FACES: if face != "none": _faces({ face = face })
	# Two from either side of the same one, whoever is looked at first
	for late: float in [0.0, 0.6]: for sits: bool in [false, true]: for first in 2: _two_sides(late, sits, first)
	# Everyone sees the same way, also from a little off
	for angle: float in [0.45, 0.55, 1.4, -1.5]: is_equal(Pats.side_of(angle + 0.02, false), Pats.side_of(angle - 0.02, false), "%.2f: the same paw for everyone" % angle)

func _pat(how: Dictionary) -> void:
	var pose: StringName = how.get("how", &"")
	var lies := Animal.is_lying(pose)
	var ducks := not lies
	var frame := FRAME * (2.0 if how.has("slow") else 1.0)
	var states: Array[Animal.State] = []
	for i in 2:
		var state := Animal.State.new()
		state.grounded = true
		states.append(state)
	var other := _make(how.get("species", "cat"), how.get("hat", "none"), "other")
	other.rotation.y = 0.0 if lies else 0.5
	if how.get("ring") in ["whom", "both"]:
		other.has_floatie = true
		states[1].floating = how.floats
	if pose: other.play(pose, Choreography.new(3, 0) if pose == &"dance" else null)
	for i in 40: other.update(states[1], 0.03)
	var one := _make(how.get("own_species", "bear"), how.get("own_hat", "none"), "someone")
	var angle: float = how.get("angle", Pats.SIDE)
	var sits := pose == &"sit"
	var up: float = how.get("up", 0.0)
	var way := Vector3.BACK.rotated(Vector3.UP, other.rotation.y + angle)
	if ducks: one.position = way * float(how.get("apart", Pats.stands(angle, sits, other.trunk.hat, one.trunk.hat, -up))) + Vector3.UP * up
	else: one.position = (other.head_top() * Vector3(1, 0, 1)) + way * Errands.APART[&"pat"]
	one.rotation.y = atan2(-way.x, -way.z) + float(how.get("turned", 0.0 if ducks else Errands.PAT_TURN))
	if how.get("ring") in ["one", "both"]:
		one.has_floatie = true
		states[0].floating = how.floats
	var takes := EveryWay.Fixed.new()
	takes.its_style = how.get("style", 0)
	if how.has("lamp"):
		one.has_lamp = true
		one.lamp = Vector3(-EveryWay.HOLDS.x, EveryWay.HOLDS.y, EveryWay.HOLDS.z)
	for i in 30: one.update(states[0], 0.03)
	one._takes = takes
	one.play(&"pat")
	var miss := 0.0
	var missed := 0
	var seen := 0
	var long := 0.0
	var air := INF
	var least_up := INF
	var beside := INF
	var paw_jump := 0.0
	var head_jump := 0.0
	var scaled := 0.0
	var feet := 0.0
	var sides := {}
	var before: Array[Vector3] = []
	for i in ceili(OVER / frame):
		var time := i * frame
		if how.has("leaves") and time > 1.6:
			states[1].speed = 3.0
			other.position += Vector3.BACK.rotated(Vector3.UP, other.rotation.y) * 3.0 * frame
			if other.position.distance_to(one.position) > 1.6: one.stop_looping()
		if one.emote == &"pat":
			one.patting.reach_for_head(other)
			if time < BOWS: other.patted.offer(other.way_to(one.position), one.is_patting())
		other.update(states[1], frame)
		one.update(states[0], frame)
		var is_left := one.patting.side < 0
		var now: Array[Vector3] = [one.to_local(one.paw_spot(true)), one.to_local(one.paw_spot(false)), other.to_local(other.head_place().origin)]
		if before:
			paw_jump = maxf(paw_jump, maxf(now[0].distance_to(before[0]), now[1].distance_to(before[1])))
			head_jump = maxf(head_jump, now[2].distance_to(before[2]))
		before = now
		for left: bool in [true, false]: long = maxf(long, ArmSpots.length(one, left))
		if one.emote == &"pat": sides[one._way_side] = true
		# Not what they do of their own accord before and after it
		if one.pose.right_reach > 0.9 or one.pose.left_reach > 0.9:
			scaled = maxf(scaled, absf(one.trunk.hips_size.y - 1.0))
			if ducks: feet = maxf(feet, one.pose.hop)
		if other.patted.bowed >= 1.0 and other.can_bow():
			scaled = maxf(scaled, absf(other.trunk.hips_size.y - 1.0))
			if not sits: feet = maxf(feet, absf(other.pose.hop))
		if time < THERE or time > GOES: continue
		var off := one.paw_spot(is_left).distance_to(one.patting.reach_for)
		miss = maxf(miss, off)
		missed += int(off > (TOUCHES if ducks else TOUCHES_LYING))
		seen += 1
		if ducks and i % 10 == 0:
			var place := other.head_place().orthonormalized()
			var own := one.head_place().orthonormalized()
			# Beside a thin tip, one of the two finds far too little
			air = minf(air, maxf(Pats.air(own, one.trunk.hat, place, other.trunk.hat), Pats.air(place, other.trunk.hat, own, one.trunk.hat)))
			beside = minf(beside, one.hips_place().origin.slide(Vector3.UP).distance_to(other.hips_place().origin.slide(Vector3.UP)))
			least_up = minf(least_up, asin((place.basis.inverse() * (one.patting.reach_for - place.origin)).normalized().y))
	var named := str(how)
	is_equal(sides.size(), 1, "%s: with how many paws" % named)
	if how.has("lamp"): is_equal(one.patting.side, 1, "%s: with the free paw" % named)
	if not how.has("leaves") and not Animal.is_lying(pose) and pose != &"cheer" and pose != &"dance":
		is_true(scaled <= KEEPS_SHAPE, "%s: somebody is pressed or stretched by %.0f percent" % [named, scaled * 100.0])
		is_true(feet <= ON_TOES, "%s: feet are %.1f cm off the ground" % [named, feet * 100.0])
	is_true(long <= LONGEST, "%s: an arm is %.1f cm long" % [named, long * 100.0])
	# Those who walk away or dance keep moving by themselves
	var slower := 2.0 if how.has("slow") else 1.0
	is_true(paw_jump <= PAW_JUMP * slower, "%s: a paw jumps %.1f cm" % [named, paw_jump * 100.0])
	if not how.has("leaves") and pose != &"cheer": is_true(head_jump <= HEAD_JUMP * slower, "%s: the head jumps %.1f cm" % [named, head_jump * 100.0])
	if not how.has("leaves"): is_true(missed <= seen * SLIPS and miss <= (SLIPS_TO if ducks else TOUCHES_LYING), "%s: the paw is %.1f cm from the head" % [named, miss * 100.0])
	if ducks and not how.has("leaves"):
		is_true(air >= AIR, "%s: their heads are %.1f cm apart" % [named, air * 100.0])
		is_true(least_up >= UP, "%s: the paw is %.2f up on the head" % [named, least_up])
		if how.has("ring"): is_true(beside >= RINGS[how.ring], "%s: they're only %.2f m apart" % [named, beside])
	one.free()
	other.free()

# One of them does something else in the middle of it, `when` in seconds after it began
func _changes(what: StringName, when: float) -> void:
	var states: Array[Animal.State] = []
	for i in 2:
		states.append(Animal.State.new())
		states[i].grounded = true
	var other := _make("cat", "none", "other")
	var sits := what == &"gets up"
	if sits: other.play(&"sit")
	var one := _make("bear", "none", "someone")
	one.position = Vector3.BACK.rotated(Vector3.UP, Pats.SIDE) * Pats.stands(Pats.SIDE, sits, "none", "none", 0.0)
	one.rotation.y = Pats.SIDE + PI
	for i in 60: for k in 2: [one, other][k].update(states[k], FRAME)
	one.play(&"pat")
	var before: Array[Vector3] = []
	var most: Array[float] = [0.0, 0.0]
	var is_done := false
	for i in ceili((when + 2.0) / FRAME):
		if i * FRAME >= when and not is_done:
			is_done = true
			match what:
				&"sits": other.play(&"sit")
				&"lies": other.play(&"sleep")
				&"gets up": other.stop_looping()
				&"runs off":
					one.stop_looping()
					states[0].speed = RUNS
				&"jumps":
					one.stop_looping()
					states[0].grounded = false
					states[0].above = HOP
				&"is left": states[1].speed = RUNS
		one.position -= one.basis.z * states[0].speed * FRAME
		other.position += other.basis.z * states[1].speed * FRAME
		if one.position.distance_to(other.position) > Protocol.TOUCH_REACH: one.stop_looping()
		if one.emote == &"pat":
			one.patting.reach_for_head(other)
			if one.emote_seconds < BOWS: other.patted.offer(other.way_to(one.position), one.is_patting())
		var now: Array[Vector3] = []
		for k in 2:
			var animal: Animal = [one, other][k]
			animal.update(states[k], FRAME)
			now.append_array([animal.to_local(animal.head_place().origin), animal.to_local(animal.hips_place().origin), animal.to_local(animal.paw_spot(true)), animal.to_local(animal.paw_spot(false))])
		for k in before.size(): most[int(k % 4 > 1)] = maxf(most[int(k % 4 > 1)], now[k].distance_to(before[k]))
		before = now
	is_true(most[0] <= BODY_JUMP, "%s after %.1f s: a body jumps %.1f cm" % [what, when, most[0] * 100.0])
	is_true(most[1] <= RUSHES, "%s after %.1f s: a paw jumps %.1f cm" % [what, when, most[1] * 100.0])
	one.free()
	other.free()

# Puts on another hat in the middle of it, which the other one makes room for
func _new_hat(before: String, after: String, sits: bool) -> void:
	var one := _make("bear", "none", "one")
	var whom := _make("cat", before, "whom")
	if sits: whom.play(&"sit")
	var state := Animal.State.new()
	state.grounded = true
	one.position = Vector3.BACK.rotated(Vector3.UP, Pats.SIDE) * Pats.stands(Pats.SIDE, sits, before, "none", 0.0)
	one.rotation.y = Pats.SIDE + PI
	for i in 60: for animal: Animal in [one, whom]: animal.update(state, FRAME)
	one.play(&"pat")
	var air := INF
	var miss := 0.0
	for i in ceili(GOES / FRAME):
		if i == ceili(THERE / FRAME): whom.set_look(whom.look.merged({ hat = after }, true))
		one.patting.reach_for_head(whom)
		whom.patted.offer(whom.way_to(one.position), one.is_patting())
		for animal: Animal in [one, whom]: animal.update(state, FRAME)
		if i * FRAME < THERE + ROOM_AFTER: continue
		air = minf(air, Pats.air(whom.head_place().orthonormalized(), whom.trunk.hat, one.head_place().orthonormalized(), one.trunk.hat))
		miss = maxf(miss, one.paw_spot(one.patting.side < 0).distance_to(one.patting.reach_for))
	var named := "%s instead of %s%s" % [after, before, " sitting" if sits else ""]
	is_true(air >= 0.0, "%s: their heads are %.1f cm apart" % [named, air * 100.0])
	is_true(miss <= SLIPS_TO, "%s: the paw is %.1f cm from the head" % [named, miss * 100.0])
	one.free()
	whom.free()

func _each_other(late: float, hats: Array, angle: float, rings := 0, floats := false) -> void:
	var both: Array[Animal] = [_make("bear", hats[0], "someone"), _make("bunny", hats[1], "other")]
	var states: Array[Animal.State] = []
	for i in 2:
		states.append(Animal.State.new())
		states[i].grounded = true
		both[i].has_floatie = i < rings
		states[i].floating = floats and i < rings
	both[0].position = Vector3.BACK.rotated(Vector3.UP, angle) * Pats.stands(angle, false, both[1].trunk.hat, both[0].trunk.hat, 0.0)
	both[0].rotation.y = angle + PI
	for i in 60: for k in 2: both[k].update(states[k], FRAME)
	both[0].play(&"pat")
	var air := INF
	var miss := 0.0
	var strays := 0.0
	var is_seen := false
	var beside := INF
	var body_jump := 0.0
	var paw_jump := 0.0
	var before: Array[Vector3] = []
	for i in ceili((late + 4.0) / FRAME):
		if i == roundi(late / FRAME): both[1].play(&"pat")
		var is_mutual := both[0].patting.can_be_mutual(both[1])
		var now: Array[Vector3] = []
		for k in 2:
			var one := both[k]
			var other := both[1 - k]
			if one.emote == &"pat":
				one.rotation.y += clampf(one.way_to(other.position) * Player.CALM_SLOWS, -Player.CALM_SPEED, Player.CALM_SPEED) * FRAME
				one.patting.reach_for_head(other, is_mutual)
				if one.emote_seconds < BOWS: other.patted.offer(other.way_to(one.position), one.is_patting())
		for k in 2:
			both[k].update(states[k], FRAME)
			now.append_array([both[k].head_place().origin, both[k].hips_place().origin, both[k].paw_spot(true), both[k].paw_spot(false)])
		for k in before.size():
			if k % 4 > 1: paw_jump = maxf(paw_jump, now[k].distance_to(before[k]))
			else: body_jump = maxf(body_jump, now[k].distance_to(before[k]))
		before = now
		beside = minf(beside, both[0].hips_place().origin.slide(Vector3.UP).distance_to(both[1].hips_place().origin.slide(Vector3.UP)))
		# Before and after it they do as they like
		if i % 4 or both.all(func(one: Animal) -> bool: return one.patted.bowed < 0.3 and maxf(one.pose.left_reach, one.pose.right_reach) < 0.1): continue
		var places: Array[Transform3D] = [both[0].head_place().orthonormalized(), both[1].head_place().orthonormalized()]
		air = minf(air, maxf(Pats.air(places[0], both[0].trunk.hat, places[1], both[1].trunk.hat), Pats.air(places[1], both[1].trunk.hat, places[0], both[0].trunk.hat)))
		# The first one's paw stays on that head while it turns around
		if both[1].trunk.hat == "none" and both[0].emote == &"pat" and both[0].pose.left_reach + both[0].pose.right_reach > 0.98:
			var spot := places[1].affine_inverse() * both[0].paw_spot(both[0].patting.side < 0)
			strays = maxf(strays, absf(spot.length() - CharacterShapes.on_head(spot.normalized(), both[1].trunk.hat).length()))
		if not is_mutual or late > 1.0 or both[1].emote_seconds < 1.0 or both[0].emote_seconds > GOES: continue
		is_seen = true
		for one in both: miss = maxf(miss, one.paw_spot(one.patting.side < 0).distance_to(one.patting.reach_for))
	var named := "each other, %.1f s later, %s, %.2f%s" % [late, hats, angle, ", %d rings%s" % [rings, " in the water" if floats else ""] if rings else ""]
	if rings: is_true(beside >= RINGS.both if rings == 2 else beside >= RINGS.one, "%s: they're only %.2f m apart" % [named, beside])
	is_true(air >= -GRAZES, "%s: their heads are %.1f cm apart" % [named, air * 100.0])
	if is_seen: is_true(miss <= SLIPS_TO, "%s: a paw is %.1f cm from the head" % [named, miss * 100.0])
	is_true(strays <= STRAYS, "%s: a paw is %.1f cm off the head meanwhile" % [named, strays * 100.0])
	is_true(body_jump <= BODY_JUMP, "%s: a body jumps %.1f cm" % [named, body_jump * 100.0])
	is_true(paw_jump <= RUSHES, "%s: a paw jumps %.1f cm" % [named, paw_jump * 100.0])
	for one in both: one.free()

# Two pat each other, until one of them sits down, `when` in seconds after it began to
func _sits_instead(when: float, hats: Array, angle: float) -> void:
	var both: Array[Animal] = [_make("bear", hats[0], "someone"), _make("bunny", hats[1], "other")]
	var state := Animal.State.new()
	state.grounded = true
	both[0].position = Vector3.BACK.rotated(Vector3.UP, angle) * Pats.stands(angle, false, both[1].trunk.hat, both[0].trunk.hat, 0.0)
	both[0].rotation.y = angle + PI
	for i in 60: for one in both: one.update(state, FRAME)
	both[0].play(&"pat")
	var began := roundi(when / FRAME)
	var air := INF
	var jump := 0.0
	var before: Array[Vector3] = []
	for i in began + 90:
		if i == LATER: both[1].play(&"pat")
		if i == began + LATER: both[1].play(&"sit")
		var is_mutual := both[0].patting.can_be_mutual(both[1])
		var now: Array[Vector3] = []
		for k in 2:
			var one := both[k]
			if one.emote != &"pat": continue
			one.rotation.y += clampf(one.way_to(both[1 - k].position) * Player.CALM_SLOWS, -Player.CALM_SPEED, Player.CALM_SPEED) * FRAME
			one.patting.reach_for_head(both[1 - k], is_mutual)
			if one.emote_seconds < BOWS: both[1 - k].patted.offer(both[1 - k].way_to(one.position), one.is_patting())
		for one in both:
			one.update(state, FRAME)
			now.append_array([one.paw_spot(true), one.paw_spot(false)])
		for k in before.size(): jump = maxf(jump, now[k].distance_to(before[k]))
		before = now
		if i < began + LATER: continue
		var places: Array[Transform3D] = [both[0].head_place().orthonormalized(), both[1].head_place().orthonormalized()]
		air = minf(air, maxf(Pats.air(places[0], both[0].trunk.hat, places[1], both[1].trunk.hat), Pats.air(places[1], both[1].trunk.hat, places[0], both[0].trunk.hat)))
	var named := "sits down %.1f s after patting back, %s, %.2f" % [when, hats, angle]
	is_equal(both[0].emote, &"", "%s: the other one is done as well" % named)
	is_true(air >= 0.0, "%s: their heads are %.1f cm apart" % [named, air * 100.0])
	is_true(jump <= RUSHES, "%s: a paw jumps %.1f cm" % [named, jump * 100.0])
	for one in both: one.free()

func _faces(wears: Dictionary) -> void:
	var free := 0
	for angle: float in [Pats.SIDE, -Pats.SIDE]: for is_mutual: bool in [false, true]:
		if wears.has("face") and Pats.is_in_the_way(wears.face, angle, false, "none", "none", 0.0): continue
		free += 1
		var both: Array[Animal] = [_make("bear", "none", "someone"), _make("bunny", "none", "other")]
		for one in both: one.set_look(one.look.merged({ glasses = "none", face = "none" }, true).merged(wears, true))
		var state := Animal.State.new()
		state.grounded = true
		both[0].position = Vector3.BACK.rotated(Vector3.UP, angle) * Pats.stands(angle, false, "none", "none", 0.0)
		both[0].rotation.y = angle + PI
		for i in 60: for one in both: one.update(state, FRAME)
		both[0].play(&"pat")
		var most := -INF
		var tangled := 0
		var miss := 0.0
		for i in ceili(GOES / FRAME):
			if i == LATER and is_mutual: both[1].play(&"pat")
			for k in 2:
				var one := both[k]
				var other := both[1 - k]
				if one.emote != &"pat": continue
				one.rotation.y += clampf(one.way_to(other.position) * Player.CALM_SLOWS, -Player.CALM_SPEED, Player.CALM_SPEED) * FRAME
				one.patting.reach_for_head(other, one.patting.can_be_mutual(other))
				other.patted.offer(other.way_to(one.position), one.is_patting())
			for one in both: one.update(state, FRAME)
			if i * FRAME < THERE + (FRAME * LATER * 2.0 if is_mutual else 0.0) or i % 6: continue
			most = maxf(most, maxf(Worn.in_head(both[0], both[1]), Worn.in_head(both[1], both[0])))
			tangled = maxi(tangled, Worn.tangled(both[0], both[1]))
			miss = maxf(miss, both[0].paw_spot(both[0].patting.side < 0).distance_to(both[0].patting.reach_for))
		var named := "%s at %.1f%s" % [wears, angle, ", both" if is_mutual else ""]
		is_true(most <= TOUCHES_GLASSES, "%s: %.1f cm of it are in the other one's head" % [named, most * 100.0])
		is_equal(tangled, 0, "%s: tangled" % named)
		is_true(miss <= SLIPS_TO, "%s: the paw is %.1f cm from the head" % [named, miss * 100.0])
		for one in both: one.free()
	is_true(free >= 2, "%s: there's a side to pat them from" % wears)
	# Whoever puts that on in the middle of it, where it gets in the way
	if free == 4: return
	var one := _make("bear", "none", "one")
	var whom := _make("cat", "none", "whom")
	var stands := Animal.State.new()
	stands.grounded = true
	one.position = Vector3.BACK.rotated(Vector3.UP, Pats.SIDE) * Pats.stands(Pats.SIDE, false, "none", "none", 0.0)
	one.rotation.y = Pats.SIDE + PI
	one.play(&"pat")
	for i in 90:
		if i == 60: whom.set_look(whom.look.merged(wears, true))
		if one.emote == &"pat":
			one.patting.reach_for_head(whom)
			whom.patted.offer(whom.way_to(one.position), one.is_patting())
		for animal: Animal in [one, whom]: animal.update(stands, FRAME)
	is_equal(one.emote, &"", "%s put on in the middle of it" % wears)
	for animal: Animal in [one, whom]: animal.free()

func _two_sides(late: float, sits: bool, first: int) -> void:
	var whom := _make("cat", "none", "whom")
	if sits: whom.play(&"sit")
	var both: Array[Animal] = [_make("bear", "none", "one"), _make("bunny", "none", "another")]
	var states: Array[Animal.State] = [Animal.State.new(), Animal.State.new(), Animal.State.new()]
	for state in states: state.grounded = true
	for i in 2:
		var angle := Pats.SIDE * (1.0 - 2.0 * i)
		both[i].position = Vector3.BACK.rotated(Vector3.UP, angle) * Pats.stands(angle, sits, "none", "none", 0.0)
		both[i].rotation.y = angle + PI
	var all: Array[Animal] = [whom, both[0], both[1]]
	for i in 60: for k in 3: all[k].update(states[k], FRAME)
	both[0].play(&"pat")
	var miss := 0.0
	var air := INF
	var jump := 0.0
	var before: Array[Vector3] = []
	for i in ceili((late + OVER) / FRAME):
		if i == roundi(late / FRAME): both[1].play(&"pat")
		for k in 2:
			var one := both[(first + k) % 2]
			if one.emote != &"pat": continue
			one.patting.reach_for_head(whom)
			if one.emote_seconds < BOWS: whom.patted.offer(whom.way_to(one.position), one.is_patting())
		for k in 3: all[k].update(states[k], FRAME)
		var now: Array[Vector3] = [whom.head_place().origin]
		for one in both: now.append_array([one.paw_spot(true), one.paw_spot(false)])
		for k in before.size(): jump = maxf(jump, now[k].distance_to(before[k]))
		before = now
		var time := i * FRAME
		if time < late + 1.0 or time > GOES: continue
		for one in both:
			miss = maxf(miss, one.paw_spot(one.patting.side < 0).distance_to(one.patting.reach_for))
			air = minf(air, Pats.air(one.head_place().orthonormalized(), one.trunk.hat, whom.head_place().orthonormalized(), whom.trunk.hat))
	var named := "from two sides, %.1f s later%s, the %d. first" % [late, " sitting" if sits else "", first + 1]
	is_true(miss <= SLIPS_TO, "%s: a paw is %.1f cm from the head" % [named, miss * 100.0])
	is_true(air >= 0.0, "%s: their heads are %.1f cm apart" % [named, air * 100.0])
	is_true(jump <= RUSHES, "%s: something jumps %.1f cm" % [named, jump * 100.0])
	for one in all: one.free()

func _make(species: String, hat: String, who: String) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(4).next).merged({ species = species, hat = hat, clothes = "none", neck = "none" }, true))
	root.add_child(animal)
	animal.set_who(who)
	animal._time += _later
	return animal
