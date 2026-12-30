extends "res://tests/checks.gd"
# A bell rings when it can be seen to swing, and only then

const FRAME := 1.0 / 60
# How far it has to have moved around the moment in which it rings, in radians, and how much longer than that it's looked at, in frames
const SEEN := 0.05
const AROUND := 8
# How much two of the pauses between its rings may differ on someone who keeps going, in frames, and how long the longest may be, in
# seconds
const EVEN := 3
const SELDOM := 1.2

var _animal: Animal
var _state := Animal.State.new()
var _now := Audible.new()
var _last := Audible.new()

func run() -> void:
	_make("cat")
	# The little jump of someone new is over first
	_rings(1.0)
	is_true(_rings(2.0).size() < 2, "hardly anything rings on someone who only stands there")
	for speed: float in [3.6, 6.4]:
		_state.speed = speed
		_rings(1.0)
		var steps := _animal.steps()
		var rang := _rings(4.0).size()
		steps = _animal.steps() - steps
		is_true(rang >= steps / 4.0 and rang <= ceili(steps / 2.0), "at %.1f m/s it rings %d times in %d steps" % [speed, rang, steps])
	_state.speed = 0.0
	is_true(not _rings(1.5).is_empty(), "and when they stop")
	_rings(2.0)
	is_true(_rings(1.0).is_empty(), "but not for long")
	for high: float in [0.8, 1.36]:
		_fall(high)
		is_true(not _rings(0.4).is_empty(), "it rings after a fall from %.1f m" % high)
		_rings(3.0)
	# Leaning back it lies on the chest, and there's nothing to hear of it
	for emote: StringName in [&"lieBack", &"sleep", &"sit"]:
		_animal.emote = emote
		_animal.emote_seconds = 0.0
		_rings(3.0)
		is_true(_rings(3.0).size() < 2, "it's quiet for %s" % emote)
		_animal.emote = &""
		_rings(3.0)
	for species: String in Looks.SPECIES: _walks(species)

# It hangs on someone who walks, so it rings as evenly as they do
func _walks(species: String) -> void:
	_animal.free()
	_make(species)
	_state = Animal.State.new()
	_last = Audible.new()
	for speed: float in [1.6, 3.6, 6.4]:
		_state.speed = speed
		_rings(2.0)
		var rang := _rings(6.0)
		var pauses: Array[int] = []
		for i in range(1, rang.size()): pauses.append(rang[i] - rang[i - 1])
		is_true(pauses.size() > 1 and pauses.max() - pauses.min() <= EVEN and pauses.max() * FRAME <= SELDOM, "the bell of a %s at %.1f m/s rings evenly, with pauses of %s frames" % [species, speed, pauses])

func _make(species: String) -> void:
	_animal = Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ species = species, clothes = "none", back = "none", neck = "collar" }, true))
	root.add_child(_animal)
	_animal.set_who("someone")

func _fall(high: float) -> void:
	var falls := 0.0
	_state.grounded = false
	_animal.position.y = high
	while _animal.position.y > 0.0:
		falls += Movement.GRAVITY * FRAME
		_animal.position.y = maxf(0.0, _animal.position.y - falls * FRAME)
		_state.above = _animal.position.y
		if _animal.position.y: _animal.update(_state, FRAME)
	_state.grounded = true

# When it rang in the next seconds, as `Noises` finds that out. Each time it has to be seen to swing.
func _rings(seconds: float) -> Array[int]:
	var rang: Array[int] = []
	var hung: Array[Vector2] = []
	for i in int(seconds / FRAME):
		_animal.update(_state, FRAME)
		hung.append(Vector2(_animal.bell.back, _animal.bell.aside))
		_now.bell = _animal.bell.speed
		_now.steps = _animal.steps()
		_now.hops = not _animal.step_side()
		_now.speed = _state.speed
		if Noises.rings(_now, _last, FRAME): rang.append(i)
		_last.copy(_now)
	for i in rang:
		var most := 0.0
		for k in range(maxi(0, i - AROUND), mini(hung.size(), i + AROUND)): most = maxf(most, hung[k].distance_to(hung[i]))
		is_true(most > SEEN, "at %.1f m/s it only moves by %.3f radians when it rings" % [_state.speed, most])
	return rang
