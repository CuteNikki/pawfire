class_name EveryWay
extends RefCounted
# Somebody who does one thing in one way for as long as it takes, for tests that go through all of them

const FRAME := 1.0 / 60
# How long what goes on is watched, in seconds
const LASTS := 4.8
# From standing there until long after someone is asleep
const DOZES := 20.0
# What others do about what happens, and where that is: which way in radians, how high and how far away, in metres
const MANNERS: Array[StringName] = [&"leans", &"points", &"waves", &"hides", &"backs off", &"ducks", &"feels", &"hops", &"sniffs", &"dips", &"braces", &"bobs"]
const WAYS: Array[float] = [-1.2, 0.0, 1.2]
const HIGH: Array[float] = [0.5, 4.0]
const FAR := 4.0
# What holds a paw while they wait with something, seen from the chest
const HOLDS := Vector3(-0.16, 0.05, 0.27)
const IN_THE_AIR: Array[StringName] = [&"hover", &"fly", &"soar", &"fall", &"jump"]
const WALKS := 1.5
const RUNS := 6.0
const SNEAKS := 1.4
const CRAWLS := 0.8

class Fixed extends Takes:
	var its_style := 0

	func update(action: StringName, _seed: int, time: float, _count: int) -> void:
		style = its_style % Poses.ways_of(action).size()
		since = time

	func go(action: StringName, _outing: Outing) -> void: style = its_style % Poses.ways_of(action).size()

class Forced extends Thinking:
	var way := Callable()
	# From the first time on, as there's nothing between two ways here
	var side := 0
	var began := 0.0

	func update(seconds: float, kind: StringName, seed_: int, time: float) -> void:
		super(seconds, kind, seed_, time)
		if not _now: return
		if not side:
			side = _now.side
			began = _now.began
		_now.does = way
		_now.side = side
		_now.began = began
		_changed = 1.0

class Waits extends Doing:
	var its := &""

	func waits() -> StringName: return its

var animal: Animal
var state := Animal.State.new()
# What it is, for whoever reads what's wrong
var title := ""
var action := &""
var lasts := LASTS

func _init(wears: Dictionary) -> void:
	animal = Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ hat = "none", clothes = "none" }, true).merged(wears, true))
	(Engine.get_main_loop() as SceneTree).root.add_child(animal)
	animal.set_who("someone")
	# Or each run would begin somewhere else, and a test would only fail sometimes
	animal._time = 0.0
	state.grounded = true
	state.rain = &"none"

# The names of all sets of ways, as `Poses.ways_of` has them
static func sets() -> Array: return Poses.POSES.keys() + [&"dance"] + Gaits.SETS.keys() + Airs.SETS.keys() + Emotes.SETS.keys() + Fidgets.SETS.keys() + Sneaks.SETS.keys() + Dozing.SETS.keys()

# Those of a set, but for ways to walk and run that some animals share with everyone else
static func styles(named: StringName) -> Array[int]:
	var found: Array[int] = []
	var ways := Poses.ways_of(named)
	var is_own := named in Gaits.SETS and String(named).get_slice(" ", 1) in Gaits.KINDS.values()
	var all: Array = Gaits.SETS[StringName(String(named).get_slice(" ", 0))] if is_own else []
	for i in ways.size(): if ways[i] not in all: found.append(i)
	return found

func does(named: StringName, style: int) -> EveryWay:
	action = StringName(String(named).get_slice(" ", 0))
	var what := StringName(String(named).get_slice(" ", 1)) if " " in named else &""
	var takes := Fixed.new()
	takes.its_style = style
	animal._takes = takes
	if action == &"walk": state.speed = WALKS
	elif action == &"run": state.speed = RUNS
	elif Sneaks.SETS.has(action):
		state.low = Sneaks.CRAWLS if action in [&"fours", &"crawl"] else Sneaks.CROUCHES
		state.speed = { &"sneak": SNEAKS, &"crawl": CRAWLS }.get(action, 0.0)
	elif action in IN_THE_AIR:
		state.grounded = false
		state.above = 2.0
		state.flies = action in [&"hover", &"fly", &"soar"]
		if action == &"fly": state.speed = RUNS
		if action == &"jump" and what in [&"walking", &"running"]:
			state.speed = WALKS if what == &"walking" else RUNS
			animal._usual_speed = state.speed
	elif action == &"doze" or action == &"wake":
		if what in [&"sit", &"springSit"]: animal.play(&"sit")
		if what in [&"spring", &"springSit"]: state.place = &"spring"
		if action == &"wake":
			animal._dozing = Dozing.new()
			animal._dozing.sleep(INF)
		else: state.dozes = true
	elif action != &"idle": animal.play(action, Choreography.new(style, 0) if action in [&"dance", &"hug"] else null, "", style)
	if named in Waiting.SETS: holds(what)
	elif what in Gaits.KINDS.values(): animal.set_look(animal.look.merged({ species = Gaits.KINDS.find_key(what) }, true))
	elif action not in [&"jump", &"doze", &"wake"]: state.place = what
	lasts = DOZES if action == &"doze" else Animal.EMOTE_SECONDS.get(action, LASTS)
	title = "%s: %s" % [named, (Poses.ways_of(named)[style] as Callable).get_method()]
	return self

func holds(what: StringName) -> void:
	if what == &"lamp": animal.has_lamp = true
	else:
		var doing := Waits.new()
		doing.its = what
		doing.has_right = true
		doing.right = HOLDS
		animal.fishing = doing
	animal.lamp = Vector3(-HOLDS.x, HOLDS.y, HOLDS.z)

# About something that happens there, or claps if that's all
func reacts(manner: StringName, at: Vector3) -> EveryWay:
	var notice := Notice.new()
	notice.manner = manner
	notice.feeling = &"wonder"
	notice.at = at
	notice.lasts = LASTS
	notice.joy = float(manner == &"")
	animal.notice = notice
	title = "%s: %s at %s" % [action, manner if manner else &"claps", at.round()]
	return self

func thinks(way: Callable) -> EveryWay:
	var thinking := Forced.new()
	thinking.way = way
	animal._thinking = thinking
	state.is_typing = true
	title = "thinking: %s" % way.get_method()
	return self

func step(i: int, seconds := FRAME) -> void:
	if animal.notice: animal.notice.time = i * seconds
	if state.dozes: state.dozed += seconds
	animal.update(state, seconds)

# Ready for the next thing, in the middle of this one
func again() -> void:
	animal.emote = &""
	animal.has_lamp = false
	animal.fishing = null
	state = Animal.State.new()
	state.grounded = true
	state.rain = &"none"

# Every spot that's looked at for each manner
static func spots() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for way in WAYS: for up in HIGH: found.append(Vector3(sin(way) * FAR, up, cos(way) * FAR))
	return found
