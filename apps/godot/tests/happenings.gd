extends "res://tests/checks.gd"
# What happens around people, and that they react to it in the same way on every screen, each in their own way and time, some not at
# all, and nobody who is on their way

# How much a hop in metres counts next to an arm that turns, in radians
const HOPS := 10.0
const PEOPLE := 40
# When it is, on the server's clock in seconds
const BEGINS := 1790000000.0
const LASTS := 14.0
# At least so many of all those react to something
const SOME := 3
# In how many crowds, one after the other, they are counted, and how many of them do something about it at once, at most: a share of
# all, and more than that only if it's this few
const CROWDS := 8
const COUNTED: Array[int] = [2, 10, 30, 60]
const AT_ONCE := 9
const FEW := 3
const A_THIRD := 0.45
# While they're in the middle of it, as frames: whoever leans over and stays there doesn't tremble
const MIDDLE := Vector2i(36, 84)
# How closely the times have to agree when both were told about it at another moment, in seconds
const CLOSE := 0.05

var look := Looks.random_look(func() -> float: return 0.3)

# One of two that look at the same people
class Watcher:
	var awareness := Awareness.new()
	var people: Dictionary = {}
	var step := 0.0
	# When it hears of something, in seconds after it was
	var late := 0.0
	# For each one: what they did, and when that began
	var seen: Dictionary[String, Array] = {}

	func go(now: float) -> void:
		# They only think of anything when they move, which they do in every frame here
		for one: Avatar in people.values(): one.changes += 1
		awareness.update(step, now * 1000.0, people, func(_id: String) -> Variant: return null)
		for id: String in people:
			var notice: Notice = people[id].animal.notice
			# Not what they make of each other
			if not notice or not notice.lasts or id in seen: continue
			seen[id] = [notice.manner, notice.feeling, notice.at, now - notice.time, notice.lasts]

func run() -> void:
	Here.land = FlatLand.new(0.3, Vector2(0.0, 1.3), 20.0)
	for kind: StringName in Happenings.KINDS:
		var ways: Array = Happenings.KINDS[kind].ways
		is_near(ways.reduce(func(sum: float, way: Array) -> float: return sum + way[0], 0.0), 1.0, "the ways to react to %s add up" % kind, 1e-6)
		for way: Array in ways: is_true(way[2] in Expressions.FACES, "there's a face for %s" % way[2])
	for kind: StringName in [&"lightning", &"bird", &"rain", &"arrives"]: _happens(kind)
	for kind: StringName in [&"ghost", &"fireworks", &"aurora"]: _shows(kind)
	_moves()
	_is_in_order()
	_gets_to_know()
	_is_crowded()
	_is_calm()
	_is_busy()
	_bobs()

func _watcher(step: float, late: float, count := PEOPLE) -> Watcher:
	var one := Watcher.new()
	one.step = step
	one.late = late
	for i in count:
		var avatar := Avatar.new(look, "someone")
		root.add_child(avatar)
		avatar.animal.set_who("person %d" % i)
		# All around it, out of the way of each other
		var turn := TAU * i / count
		avatar.pose.x = sin(turn) * 5.0
		avatar.pose.z = cos(turn) * 5.0
		avatar.pose.grounded = true
		avatar.animal.position = avatar.pose.place()
		one.people["person %d" % i] = avatar
	return one

func _free(watchers: Array[Watcher]) -> void: for one in watchers: for avatar: Avatar in one.people.values(): avatar.free()

func _go(watchers: Array[Watcher], seconds: float, each: Callable) -> void:
	for one in watchers:
		var told := false
		for i in ceili(seconds / one.step):
			var now := BEGINS + i * one.step
			if not told and now >= BEGINS + one.late:
				told = true
				each.call(one, now)
			one.go(now)

static func _find(_one: Avatar) -> Variant: return Vector3(0, 3, 0)

func _agree(what: StringName, watchers: Array[Watcher]) -> void:
	var a := watchers[0].seen
	var b := watchers[1].seen
	is_equal(a.keys().size(), b.keys().size(), "%s: as many react on both screens" % what)
	var begins: Array[float] = []
	var ways: Dictionary[String, bool] = {}
	for id: String in a:
		if not is_same(id in b, true):
			is_true(false, "%s: %s reacts on both" % [what, id])
			continue
		for part in 3: is_equal(b[id][part], a[id][part], "%s: %s does the same on both" % [what, id])
		is_near(b[id][3], a[id][3], "%s: %s begins at the same time on both" % [what, id], CLOSE)
		is_near(b[id][4], a[id][4], "%s: %s does it for as long on both" % [what, id], 1e-6)
		begins.append(a[id][3])
		ways["%s %s" % [a[id][0], a[id][1]]] = true
	is_true(a.size() >= SOME, "%s: some react, %d of %d" % [what, a.size(), PEOPLE])
	is_true(a.size() < PEOPLE, "%s: some don't, %d of %d" % [what, a.size(), PEOPLE])
	is_true(ways.size() > 1 or a.size() <= FEW + 1, "%s: they don't all do the same" % what)
	begins.sort()
	is_true(begins and begins[-1] - begins[0] > 0.2, "%s: they don't begin at once" % what)

func _happens(kind: StringName) -> void:
	var watchers: Array[Watcher] = [_watcher(1.0 / 75, 0.0), _watcher(1.0 / 30, 0.02)]
	_go(watchers, LASTS, func(one: Watcher, _now: float) -> void: one.awareness.happenings.happen(kind, "it 1", BEGINS, _find, one.people))
	_agree(kind, watchers)
	_free(watchers)

func _shows(kind: StringName) -> void:
	var watchers: Array[Watcher] = [_watcher(1.0 / 75, 0.0), _watcher(1.0 / 30, 0.0)]
	var find := func(_one: Avatar, _at: float) -> Happenings.Sight: return Happenings.Sight.new(Vector3(0, 3, 0))
	_go(watchers, Happenings.KINDS[kind].every * 2.0, func(one: Watcher, _now: float) -> void: one.awareness.happenings.show(kind, find))
	_agree(kind, watchers)
	_free(watchers)

func _moves() -> void:
	var watcher := _watcher(1.0 / 60, 0.0)
	var happenings := watcher.awareness.happenings
	for avatar: Avatar in watcher.people.values(): avatar.pose.speed = 2.0
	happenings.happen(&"lightning", "it 2", BEGINS, _find, watcher.people)
	for i in 60: watcher.go(BEGINS + 0.01 + i / 60.0)
	is_equal(watcher.seen.size(), 0, "nobody who walks reacts")
	# Whoever stops afterwards doesn't begin in the middle of it
	for avatar: Avatar in watcher.people.values(): avatar.pose.speed = 0.0
	for i in 60: watcher.go(BEGINS + 1.02 + i / 60.0)
	is_equal(watcher.seen.size(), 0, "nor those who stop a moment later")
	happenings.happen(&"lightning", "it 3", BEGINS + 3.0, _find, watcher.people)
	for i in 40: watcher.go(BEGINS + 3.0 + i / 60.0)
	is_true(watcher.seen.size() > 0, "those who stand there do")
	for avatar: Avatar in watcher.people.values(): avatar.pose.speed = 2.0
	watcher.go(BEGINS + 3.7)
	is_true(watcher.people.values().all(func(avatar: Avatar) -> bool: return not avatar.animal.notice), "and stop as soon as they move")
	_free([watcher] as Array[Watcher])

# Never all of them at once, however many there are
func _is_crowded() -> void:
	for count in COUNTED:
		for kind: StringName in Happenings.KINDS:
			var watcher := _watcher(0.1, 0.0, count)
			var most := 0
			for crowd in CROWDS:
				watcher.awareness = Awareness.new()
				var happenings := watcher.awareness.happenings
				var begins := BEGINS + crowd * 731.0
				if "every" in Happenings.KINDS[kind]: happenings.show(kind, func(_one: Avatar, _at: float) -> Happenings.Sight: return Happenings.Sight.new(Vector3(0, 1, 0)))
				else: happenings.happen(kind, "it %d" % crowd, begins, _find, watcher.people)
				for i in int(LASTS / watcher.step):
					watcher.go(begins + i * watcher.step)
					most = maxi(most, watcher.people.values().filter(func(one: Avatar) -> bool: return one.animal.notice and one.animal.notice.lasts > 0.0).size())
			is_true(most <= AT_ONCE and most <= maxf(FEW, ceilf(count * A_THIRD)), "%s: %d of %d at once" % [kind, most, count])
			_free([watcher] as Array[Watcher])

# Whoever cooks or plays has no eye for little things, but still for what matters
func _is_busy() -> void:
	for kind: StringName in [&"sea", &"fireworks"]:
		var watcher := _watcher(0.1, 0.0)
		for one: Avatar in watcher.people.values(): one.skewer.phase = &"hold"
		watcher.awareness.happenings.show(kind, func(_one: Avatar, _at: float) -> Happenings.Sight: return Happenings.Sight.new(Vector3(0, 1, 0)))
		for i in int(Happenings.KINDS[kind].every * 3.0 / watcher.step): watcher.go(BEGINS + i * watcher.step)
		is_equal(watcher.seen.is_empty(), "little" in Happenings.KINDS[kind], "%s while they hold food" % kind)
		_free([watcher] as Array[Watcher])

# Some of those who watch a dance bob along, the same ones on both screens
func _bobs() -> void:
	var bobs: Array[PackedStringArray] = []
	for step: float in [1.0 / 75, 1.0 / 30]:
		var watcher := _watcher(step, 0.0)
		(watcher.people["person 0"] as Avatar).animal.play(&"dance", Choreography.new(77, BEGINS * 1000.0))
		var found: Dictionary[String, bool] = {}
		for i in ceili(8.0 / step):
			watcher.go(BEGINS + i * step)
			for id: String in watcher.people:
				var notice: Notice = watcher.people[id].animal.notice
				if notice and notice.manner == &"bobs": found[id] = true
		var ids := PackedStringArray(found.keys())
		ids.sort()
		bobs.append(ids)
		_free([watcher] as Array[Watcher])
	is_true(bobs[0].size() > 0 and bobs[0].size() < PEOPLE / 2, "some bob along: %d" % bobs[0].size())
	is_equal(bobs[1], bobs[0], "the same ones on both screens")

# Whoever has just come only gets to know the others one after the other, and sees the same ones react
func _gets_to_know() -> void:
	for kind: StringName in [&"lightning", &"arrives", &"rain"]:
		for number in 6:
			var watcher := _watcher(1.0 / 60, 0.0, 30)
			var all := watcher.people
			var key := "it %d" % (20 + number)
			var some := Happenings.new()
			some.happen(kind, key, BEGINS, _find, all, Vector3.ZERO)
			var late := Happenings.new()
			var known := {}
			for id: String in all:
				known[id] = all[id]
				if known.size() == 1: late.happen(kind, key, BEGINS, _find, known, Vector3.ZERO)
				else: late.update(BEGINS, known)
			is_equal(_ids(late), _ids(some), "%s: the same ones react for someone who has just come" % kind)
			_free([watcher] as Array[Watcher])

func _ids(happenings: Happenings) -> Array:
	var ids := happenings._reactions.keys().filter(func(id: String) -> bool: return happenings._reactions[id].size() > 0)
	ids.sort()
	return ids

# Of two things at once it's the same one on both screens, also when they heard of them the other way round
func _is_in_order() -> void:
	var watchers: Array[Watcher] = [_watcher(1.0 / 75, 0.0), _watcher(1.0 / 75, 0.0)]
	var both: Array[Array] = [[&"arrives", "it 4", 0.0], [&"rain", "it 5", 0.3], [&"arrives", "it 6", 0.6]]
	_go(watchers, LASTS, func(one: Watcher, _now: float) -> void:
		var order := both.duplicate()
		if one == watchers[1]: order.reverse()
		for its: Array in order: one.awareness.happenings.happen(its[0], its[1], BEGINS + its[2], _find, one.people))
	_agree(&"several", watchers)
	_free(watchers)

# Nobody trembles or jumps for those who want less motion
func _is_calm() -> void:
	for manner: StringName in [&"leans", &"points", &"waves", &"hides", &"backs off", &"ducks", &"feels", &"hops", &"sniffs", &"dips", &"braces", &"bobs"]:
		var jumps: Array[float] = []
		var trembles: Array[float] = []
		for calm: bool in [false, true]:
			Reactions.is_calm = calm
			var high := 0.0
			var sways := Vector2(INF, -INF)
			var tilts := sways
			for i in 120:
				var pose := Joints.new()
				Reactions.play(manner, pose, i / 60.0, 2.0, Vector2(0.5, 0.0), true, true)
				high = maxf(high, pose.hop)
				if i >= MIDDLE.x and i < MIDDLE.y:
					sways = Vector2(minf(sways.x, pose.chest_sway), maxf(sways.y, pose.chest_sway))
					tilts = Vector2(minf(tilts.x, pose.tilt), maxf(tilts.y, pose.tilt))
			jumps.append(high)
			trembles.append(maxf(sways.y - sways.x, tilts.y - tilts.x))
		if manner in [&"backs off", &"hops"]:
			is_true(jumps[0] > 0.05, "%s: off the ground" % manner)
			is_equal(jumps[1], 0.0, "%s: stays there with less motion" % manner)
		if manner in [&"hides", &"ducks"]: is_true(trembles[0] > 0.005, "%s: trembles" % manner)
		# Those two lean over and sway slowly
		if manner in [&"braces", &"bobs"]: is_true(trembles[1] < maxf(trembles[0], 0.06), "%s: not more of it with less motion" % manner)
		else: is_equal(trembles[1], 0.0, "%s: doesn't tremble with less motion" % manner)
	for take: Callable in [Fidgets._hops, Fidgets._stamps, Fidgets._shakes_paws]:
		var moves: Array[float] = []
		for calm: bool in [false, true]:
			Reactions.is_calm = calm
			var most := 0.0
			var before := Joints.new()
			for i in 240:
				var pose := Joints.new()
				take.call(pose, i / 60.0, 0.0)
				if i: most = maxf(most, maxf(absf(pose.hop - before.hop) * HOPS, maxf(absf(pose.left_arm_swing - before.left_arm_swing), absf(pose.left_leg - before.left_leg))))
				before = pose
			moves.append(most)
		is_true(moves[1] < moves[0] * 0.45, "%s: calmer with less motion, %.3f instead of %.3f" % [take.get_method(), moves[1], moves[0]])
	Reactions.is_calm = false
