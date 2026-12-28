extends "res://tests/checks.gd"
# Whether paws that someone puts to their own head stay on it, and never go into it, whatever they do, wear and look at

const ACTIONS: Array[StringName] = [&"idle", &"sit", &"walk", &"run"]
const MANNERS: Array[StringName] = [&"hides", &"ducks"]
# In metres and seconds
const OUTSIDE := Animal.PAW_OUT - 0.002
const FRAME := 1.0 / 30
const LASTS := 4.0
# How much of the way to the head is there already when it counts
const THERE := 0.5
# The furthest a paw moves in a frame of a 60th of a second, which is as quick as those of someone who begins to wave are, and the
# furthest from the head that it still touches, as below a wide brim, in metres
const JUMP := 0.09
const TOUCHES := 0.11
# How deep the middle of an arm gets into the head on its way around it, in metres
const ARM_IN := -0.015
# How far below the middle of a head its chin is, as a direction, and how far ahead of the chest the middle of a paw is on a belly
const CHIN := -0.6
const BELLY := 0.09
# From this chance on someone lands like a hero
const HERO := 0.8
# In radians, as an arm has to go around the head for what's high up
const POINTS_OFF := 0.65
# For how many frames someone changes from one thing into another, at most, and how far a head gets in one of them, in metres
const CHANGE := 40
const HEAD_JUMP := 0.055

# Does only one of all things, and that from its beginning
class Fixed extends Takes:
	var its_style := 0
	var _first := -1.0

	func update(action: StringName, _seed: int, time: float, _count: int) -> void:
		if _first < 0.0: _first = time
		style = its_style % Poses.ways_of(action).size()
		since = time - _first

func run() -> void:
	var done: Dictionary[StringName, bool] = {}
	for action in ACTIONS:
		for place in Fidgets.PLACES:
			var its := String(action) if not place else "%s %s" % [action, place]
			if action in [&"walk", &"run"] and its not in Poses.POSES: continue
			var all := Poses.ways_of(its)
			for style in all.size():
				var method: StringName = all[style].get_method()
				if done.get(method): continue
				done[method] = true
				_stay_out(action, place, style, method, &"")
	for manner in MANNERS: for action: StringName in [&"idle", &"sit"]: _stay_out(action, &"", 0, manner, manner)
	_jump()
	_chin()
	_belly()
	_landings()
	_points()
	_head_turns()
	_swims()

func _stay_out(action: StringName, place: StringName, style: int, what: StringName, manner: StringName) -> void:
	var is_at_head := false
	for hat in Looks.HATS:
		var animal := _make(hat, action, style)
		var state := _state(action, place)
		var least := INF
		var arm := INF
		var most := 0.0
		for i in int(LASTS / FRAME):
			# The head turns all over, as for whoever looks at something
			var time := i * FRAME
			animal.notice = _notice(Vector3(sin(time * 2.0) * 3.0, 1.0 + cos(time * 1.3) * 2.0, 2.0), time, manner) if manner or i % 60 > 30 else null
			animal.update(state, FRAME)
			for is_left: bool in [true, false]:
				if (animal.pose.left_head if is_left else animal.pose.right_head) < THERE: continue
				var out := _out_of_head(animal, is_left, hat)
				least = minf(least, out)
				arm = minf(arm, _arm_out_of_head(animal, is_left))
				if (animal.pose.left_head if is_left else animal.pose.right_head) > 0.98: most = maxf(most, out)
		animal.free()
		if least == INF: break
		is_at_head = true
		is_true(least >= OUTSIDE, "%s with %s: the middle of a paw is %.1f cm out of the head" % [what, hat, least * 100.0])
		is_true(arm >= ARM_IN, "%s with %s: an arm is %.1f cm in the head" % [what, hat, arm * -100.0])
		is_true(most <= TOUCHES, "%s with %s: a paw is %.1f cm away from the head" % [what, hat, most * 100.0])
	if manner: is_true(is_at_head, "%s has paws at the head" % what)

# Below the eyes they would look like tears are wiped off
func _chin() -> void:
	var animal := _make("none", &"sit", Fidgets.SEATED.size() + Fidgets.SEATED_MOMENTS.find(Fidgets._chin_in_paws))
	for i in 60: animal.update(_state(&"sit", &""), FRAME)
	for is_left: bool in [true, false]:
		var on := animal._head.affine_inverse() * (animal._chest * _paw(animal, is_left))
		is_true(on.normalized().y < CHIN, "a chin in paws has them below it, not at %.2f" % on.normalized().y)
	animal.free()

# Dusting off its belly is done from outside
func _belly() -> void:
	for clothes in Looks.CLOTHES:
		var animal := _make("none", &"idle", Fidgets.CALM.size() + Fidgets.MOMENTS.find(Fidgets._dusts), clothes)
		var least := INF
		for i in int(LASTS / FRAME):
			animal.update(_state(&"idle", &""), FRAME)
			if i * FRAME < 0.7 or i * FRAME > 2.0: continue
			for is_left: bool in [true, false]: least = minf(least, (Transform3D(Basis(animal._chest_turn), Vector3.ZERO) * _paw(animal, is_left)).z)
		is_true(least > BELLY, "a paw that dusts off %s is %.1f cm ahead" % [clothes, least * 100.0])
		animal.free()

# Whoever falls from high up may land with a paw on the ground, but those who flew down there don't fall at all
func _landings() -> void:
	for flies: bool in [true, false]:
		var animal := _make("none", &"idle", 0)
		var state := _state(&"idle", &"")
		state.grounded = false
		state.flies = flies
		state.above = 2.0
		for i in int(LASTS / FRAME): animal.update(state, FRAME)
		state.grounded = true
		state.flies = false
		state.above = 0.0
		while Rounds.chance_of([animal._seed, animal._jumped, "lands"]) < HERO: animal._jumped += 1
		var lowest := INF
		for i in int(1.0 / FRAME):
			animal.update(state, FRAME)
			lowest = minf(lowest, animal.paw_spot(false).y)
		is_true(lowest > 0.1 if flies else absf(lowest) < 0.03, "%s: the lowest paw is %.1f cm up" % ["after flying" if flies else "after a fall", lowest * 100.0])
		is_near(animal._fell, 0.0 if flies else 1.0, "how hard it is %s" % ("after flying" if flies else "after a fall"))
		animal.free()

# At what's up in the sky, and at what's on the ground, past the head
func _points() -> void:
	for at: Vector3 in [Vector3(1.0, 5.0, 4.0), Vector3(-4.0, 6.0, 1.0), Vector3(2.0, 0.6, 3.0), Vector3(-3.0, 0.3, 1.0)]:
		var animal := _make("none", &"idle", 0)
		for i in 40:
			animal.notice = _notice(at, i * FRAME, &"points")
			animal.update(_state(&"idle", &""), FRAME)
		var is_left := at.x > 0.0
		var shoulder := animal._chest * (animal._left_at if is_left else animal._right_at)
		var arm := (animal._chest * _paw(animal, is_left) - shoulder).normalized()
		var off := arm.angle_to(at - shoulder)
		is_true(off < POINTS_OFF, "pointing at %s is %.2f rad off" % [at, off])
		is_true(_out_of_head(animal, is_left, "none") > 0.03, "a paw that points at %s is %.1f cm out of the head" % [at, _out_of_head(animal, is_left, "none") * 100.0])
		animal.free()

# Looking somewhere at any moment while what it does changes: the head turns there without a start
func _head_turns() -> void:
	for place: StringName in [&"", &"sun"]:
		var worst := 0.0
		for wait in CHANGE:
			var animal := _make("none", &"sit", 3)
			var state := _state(&"sit", place)
			var takes: Fixed = animal._takes
			var before := Vector3.ZERO
			for i in 180:
				if i == 60: takes.its_style = 0
				animal.notice = _notice(Vector3(3.0, 2.0, 3.0), (i - 60 - wait) / 60.0, &"feels") if i >= 60 + wait and i < 120 + wait else null
				animal.update(state, 1.0 / 60)
				var now := animal.head_place() * Vector3(0.0, 0.2, 0.2)
				if i > 50: worst = maxf(worst, now.distance_to(before))
				before = now
			animal.free()
		is_true(worst < HEAD_JUMP, "a head jumps %.1f cm %s" % [worst * 100.0, place])

# Nobody scratches their head or draws on the ground while they swim
func _swims() -> void:
	for style in Poses.ways_of(&"idle").size():
		var animal := _make("none", &"idle", style)
		animal.has_floatie = true
		var state := _state(&"idle", &"")
		state.floating = true
		state.depth = INF
		var highest := 0.0
		for i in int(LASTS / FRAME):
			animal.update(state, FRAME)
			highest = maxf(highest, maxf(animal.pose.left_head, animal.pose.right_head))
		is_equal(highest, 0.0, "%s in the water, paws at the head" % Poses.ways_of(&"idle")[style].get_method())
		animal.free()

# Waving right after a paw was at the head
func _jump() -> void:
	for its_emote: StringName in [&"wave", &"cheer", &""]:
		for style in Poses.ways_of(&"idle rain").size():
			var animal := _make("none", &"idle", style)
			var state := _state(&"idle", &"rain")
			var before := [Vector3.ZERO, Vector3.ZERO]
			var worst := 0.0
			for i in 180:
				if i == 90 and its_emote: animal.play(its_emote)
				if not its_emote: animal.notice = _notice(Vector3(2.0, 1.0, 2.0), (i - 90) / 60.0, &"waves") if i >= 90 else null
				animal.update(state, 1.0 / 60)
				for which in 2:
					var now := _paw(animal, which == 0)
					if i > 60: worst = maxf(worst, now.distance_to(before[which]))
					before[which] = now
			is_true(worst < JUMP, "%s after way %d in the rain: a paw jumps %.1f cm" % [its_emote if its_emote else &"notices", style, worst * 100.0])
			animal.free()

func _make(hat: String, action: StringName, style: int, clothes := "none") -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ hat = hat, clothes = clothes }, true))
	root.add_child(animal)
	animal.set_who("someone")
	var takes := Fixed.new()
	takes.its_style = style
	animal._takes = takes
	if action == &"sit": animal.play(&"sit")
	return animal

func _state(action: StringName, place: StringName) -> Animal.State:
	var state := Animal.State.new()
	state.grounded = true
	state.rain = &"none"
	state.place = place
	state.speed = { &"walk": 1.5, &"run": 6.0 }.get(action, 0.0)
	return state

func _notice(at: Vector3, time: float, manner: StringName) -> Notice:
	var notice := Notice.new()
	notice.at = at
	notice.time = time
	notice.lasts = LASTS
	notice.manner = manner
	notice.feeling = &"wonder"
	return notice

# The middle of a paw, seen from the chest
func _paw(animal: Animal, is_left: bool) -> Vector3:
	var turn := animal._left_turn if is_left else animal._right_turn
	var longer := animal._left_longer if is_left else animal._right_longer
	return (animal._left_at if is_left else animal._right_at) + turn * Vector3.DOWN * Animal.ARM_LENGTH * (1.0 + longer)

func _out_of_head(animal: Animal, is_left: bool, hat: String) -> float:
	var on := animal._head.affine_inverse() * (animal._chest * _paw(animal, is_left))
	return on.length() - CharacterShapes.on_head(on.normalized(), hat).length()

# The same for the closest spot of its arm between shoulder and wrist, without a hat, as brims are above it
func _arm_out_of_head(animal: Animal, is_left: bool) -> float:
	var turn := animal._left_turn if is_left else animal._right_turn
	var paw := Vector3.DOWN * Animal.ARM_LENGTH * (1.0 + (animal._left_longer if is_left else animal._right_longer))
	var elbow := Animal._elbow(paw, animal._left_bend if is_left else animal._right_bend)
	var wrist := paw + (elbow - paw).normalized() * Animal.WRIST_TO_PAW
	var least := INF
	for i in range(3, 11):
		var spot := (animal._left_at if is_left else animal._right_at) + turn * _along_arm(elbow, wrist, i / 10.0)
		var on := animal._head.affine_inverse() * (animal._chest * spot)
		least = minf(least, on.length() - CharacterShapes.on_head(on.normalized(), "none").length())
	return least

# Where an arm is, from its shoulder at 0 to its wrist at 1: a curve around its elbow
static func _along_arm(elbow: Vector3, wrist: Vector3, along: float) -> Vector3: return elbow * 2.0 * along * (1.0 - along) + wrist * along * along
