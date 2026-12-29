extends "res://tests/checks.gd"
# In which way someone walks: another one each time they set off, the same one after a stop that hardly was one, and the same one on every
# screen, however late and unevenly others hear of it

const FRAME := 1000.0 / 60
const PEOPLE := 40
const STARTS := 10
const SPEEDS: Array[float] = [3.6, 6.4]
# How long it takes until the server has heard of a move, in ms, and how much that varies
const LATE := 60.0
const JITTER := 45.0
# Where they turn back, in metres
const EDGE := 80.0
const TICK := RemoteMotion.INTERVAL
# How long everyone may see something else after someone set off, in ms, as others are shown a while later. For those whose game doesn't say
# how they walk, a stop that's just as long as a short one may be one for some and not for others: the share of the time that's so at most
const SETTLES := 700.0
const APART := 0.03
# And until when nearly everyone who came later sees what the others do, in ms, and how many don't at most
const CAUGHT_UP := 60000.0
const BEHIND := 8

# What all of them saw together
var _apart := 0.0
var _whole := 0.0
var _late := 0

func run() -> void:
	for who in PEOPLE:
		for weather: StringName in [&"", &"rain", &"storm", &"blizzard"]: _mixes(who, weather)
		_keeps(who)
		_goes_on(who)
	_runs_alike()
	for tells: bool in [true, false]:
		_apart = 0.0
		_whole = 0.0
		_late = 0
		for who in PEOPLE: _is_the_same(who, tells)
		print("  %s: others saw something else for %.2f%% of the time, and %d of %d who came later for a while" % ["they say how they walk" if tells else "they don't", _apart / _whole * 100.0, _late, PEOPLE])
		if tells: is_true(_apart == 0.0 and _late == 0, "others see something else")
		else: is_true(_apart / _whole < APART and _late <= BEHIND, "others see something else for too long")

static func _pose(x: float, speed: float) -> Pose: return Pose.at(Vector3(x, 0, x * 0.37), 0.0, speed)

# Moves for `on` ms and stands for `off` ms, from `time` and `x` on. Returns when and where that ended.
static func _walk(outings: Outings, time: float, x: float, on: float, off: float, speed := 3.6) -> Vector2:
	var until := time + on
	while time < until:
		time += FRAME
		x += speed * FRAME / 1000.0
		outings.add(time, _pose(x, speed))
	until += off
	while time < until:
		time += FRAME
		outings.add(time, _pose(x, 0.0))
	return Vector2(time, x)

static func _tracker(who: int) -> Outings:
	var outings := Outings.new()
	outings.who = Rounds.seed_of(["someone", who])
	outings.species = Looks.SPECIES[who % Looks.SPECIES.size()]
	outings.add(1000.0, _pose(who * 1.7, 0.0))
	return outings

func _mixes(who: int, weather: StringName) -> void:
	var outings := _tracker(who)
	outings.weather = weather
	var own: Array[StringName] = [Gaits.of(&"walk", outings.species), Gaits.of(&"run", outings.species)]
	var sets: Array = own + Outings.OTHERS
	if weather: own.append_array([StringName("walk " + weather), StringName("run " + weather)])
	var again := 0
	var at := Vector2(5000.0, who * 1.7)
	var last: Dictionary[StringName, int] = {}
	var seen: Dictionary[StringName, Dictionary] = {}
	for i in STARTS * 3:
		at = _walk(outings, at.x, at.y, 700.0 + i * 130.0, 500.0 + i * 100.0)
		for named: StringName in sets:
			var way := outings.outing.way(named)
			if i and named in own: is_true(way != last[named], "%s: %d comes twice in a row" % [named, way])
			elif i and way == last[named]: again += 1
			last[named] = way
			seen.get_or_add(named, {})[way] = true
	# There are only few for bad weather
	is_true(again < STARTS * 3 * Outings.OTHERS.size() / 5.0, "%d ways in bad weather come twice in a row" % again)
	for named: StringName in sets: is_true(seen[named].size() >= mini(3 if weather else 4, Poses.ways_of(named).size()), "%s: only %d ways in %d starts" % [named, seen[named].size(), STARTS * 3])

func _keeps(who: int) -> void:
	var outings := _tracker(who)
	var at := _walk(outings, 5000.0, who * 1.7, 2000.0, 300.0)
	var was := outings.outing
	at = _walk(outings, at.x, at.y, 1500.0, 300.0)
	at = _walk(outings, at.x, at.y, 1500.0, 1000.0, 6.4)
	is_true(outings.outing == was, "a stop of 0.3 s is a new start")
	_walk(outings, at.x, at.y, 500.0, 0.0)
	is_true(outings.outing != was, "a stop of a second isn't one")

# On a long way it stays the same for a good while, and then only changes into what has the same steps
func _goes_on(who: int) -> void:
	var outings := _tracker(who)
	var time := 5000.0 + who * 977.0
	var x := 0.0
	var began := time
	var was: Outing
	var changes := 0
	while time < began + 180000.0:
		time += FRAME
		x += 0.06
		var now := outings.add(time, _pose(x, 3.6))
		if was and now != was:
			is_true(time - began >= Outings.LONG, "changes after %.1f s" % ((time - began) / 1000.0))
			changes += 1
			is_true(now.goes_on, "a change on the way is a new start")
			for named: StringName in [Gaits.of(&"walk", outings.species), Gaits.of(&"run", outings.species)]:
				var ways := Poses.ways_of(named)
				var from: StringName = ways[was.way(named)].get_method()
				var to: StringName = ways[now.way(named)].get_method()
				if from in Outing.OTHER_STEPS or to in Outing.OTHER_STEPS: is_equal(to, from, "%s: gets out of step" % named)
				else: is_true(from != to, "%s: a change into the same" % named)
		was = now
	# Those that hop or skip go on doing so
	var hops := Outing.name_of(Gaits.of(&"walk", outings.species), was.number) in Outing.OTHER_STEPS or Outing.name_of(Gaits.of(&"run", outings.species), was.number) in Outing.OTHER_STEPS
	is_true(changes == 0 if hops else (changes >= 3 and changes <= 6), "%d changes in three minutes" % changes)

# A run is like the walk before it, if there is one like that
func _runs_alike() -> void:
	var alike := 0
	var all := 0
	for who in PEOPLE:
		var outings := _tracker(who)
		_walk(outings, 5000.0, who * 1.7, 500.0, 0.0)
		for kind: String in Gaits.KINDS.values():
			var walk: Callable = Poses.ways_of(StringName("walk " + kind))[outings.outing.way(StringName("walk " + kind))]
			var runs: Callable = Poses.ways_of(StringName("run " + kind))[outings.outing.way(StringName("run " + kind))]
			all += 1
			if runs.get_method() in Outing.RUNS_LIKE[walk.get_method()]: alike += 1
	is_true(alike > all * 0.8, "only %d of %d runs are like the walk before them" % [alike, all])

# Someone who plays, and three who see them: close by, far away and one who comes later. All that gets to the others comes from the server,
# as it sends it: packed, once in a while, and a while later.
func _is_the_same(who: int, tells: bool) -> void:
	var chance := Rounds.Chance.new(who + 7)
	var name_ := "player %d" % who
	var own := Outings.new()
	own.who = Rounds.seed_of([name_])
	var species := Looks.SPECIES[who % Looks.SPECIES.size()]
	own.species = species
	var x := chance.next() * 60.0 - 30.0
	var time := 10000.0
	var shown: Array[Outing] = []
	var seen: Array[Array] = [[], [], []]
	var heard: Array[RemoteMotion] = [null, null, null]
	var every: Array[int] = [1, 4, 1]
	var heard_at := [-99, -99, -99]
	var joins := 60000.0
	# What's on its way to the server, as [when, pose]
	var sent: Array = []
	var last_sent := {}
	var told := 0.0
	var known := _pose(x, 0.0)
	var moved_at := 0
	var tick := 0
	var speed := 0.0
	var until := 12000.0
	var arrives := 0.0
	var goes := 1.0
	while time < 240000.0:
		time += FRAME
		if time >= until:
			if speed: speed = 0.0
			else: speed = SPEEDS[int(chance.next() * 2.0)]
			# Many short stops, and longer ones, and once in a while a long way
			until = time + (chance.next() * 9000.0 + 300.0 if speed else (100.0 + chance.next() * 250.0 if chance.next() < 0.4 else 700.0 + chance.next() * 4000.0))
			if speed and chance.next() < 0.1: until += 40000.0
		if absf(x) > EDGE: goes = -signf(x)
		x += goes * speed * FRAME / 1000.0
		var pose := _pose(x, speed)
		shown.append(own.add(time, pose))
		if tells: pose.gait = shown[-1].number
		# As `Session.tell_pose`
		var message := pose.to_message()
		if time - told >= TICK and message != last_sent:
			last_sent = message
			told = time
			arrives = maxf(arrives, time + LATE + chance.next() * JITTER)
			sent.append([arrives, Pose.from(message)])
		while sent and sent[0][0] <= time:
			known = sent.pop_front()[1]
			moved_at = tick
		if floori(time / TICK) == tick: continue
		tick = floori(time / TICK)
		for i in 3:
			if i == 2 and time < joins: continue
			if not heard[i]:
				heard[i] = RemoteMotion.new(Pose.from(known.to_message()), name_, species)
				heard_at[i] = tick
				continue
			if moved_at <= heard_at[i] - 1 or (known.speed > 0 and tick - heard_at[i] < every[i]): continue
			heard_at[i] = tick
			var move: Array = MovePackets.read_moves(MovePackets.pack_moves(time, [[1, known]])).moves[0]
			heard[i].add(time, move[1])
			seen[i].append([time, heard[i]._outings[-1]])
	for i in 3:
		var apart := 0.0
		var whole := 0.0
		var k := 0
		var differs := 0.0
		var settled := i < 2
		for f in shown.size():
			var now := 10000.0 + (f + 1) * FRAME
			while k + 1 < seen[i].size() and seen[i][k + 1][0] <= now: k += 1
			if seen[i].is_empty() or seen[i][k][0] > now: continue
			var alike := true
			for gait: StringName in Outings.GAITS: alike = alike and shown[f].way(Gaits.of(gait, species)) == (seen[i][k][1] as Outing).way(Gaits.of(gait, species))
			# Who comes later doesn't know how someone set off before that
			if not settled:
				settled = alike and now > joins
				if not settled and now > joins + (SETTLES if tells else CAUGHT_UP):
					_late += 1
					break
				continue
			whole += FRAME
			differs = 0.0 if alike else differs + FRAME
			if differs > SETTLES: apart += FRAME
		_apart += apart
		_whole += whole
