extends "res://tests/checks.gd"
# A bell rings when it can be seen to swing, and only then

const FRAME := 1.0 / 60
# How far it has to have moved around the moment in which it rings, in radians, and how much longer than that it's looked at, in frames
const SEEN := 0.05
const AROUND := 8

var _animal: Animal
var _state := Animal.State.new()
var _last := Audible.new()

func run() -> void:
	_make()
	# The little jump of someone new is over first
	_rings(1.0)
	is_true(_rings(2.0).size() < 2, "hardly anything rings on someone who only stands there")
	_state.speed = 3.6
	is_true(_rings(3.0).size() >= 5, "it rings while they walk")
	_state.speed = 0.0
	is_true(not _rings(0.6).is_empty(), "and when they stop")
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

func _make() -> void:
	_animal = Animal.new(Looks.random_look(PawRandom.new(7).next).merged({ species = "cat", clothes = "none", back = "none", neck = "collar" }, true))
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
	var speeds: Array[float] = [0.0]
	var silent := 0.0
	for i in int(seconds / FRAME):
		_animal.update(_state, FRAME)
		silent -= FRAME
		hung.append(Vector2(_animal._bell_x, _animal._bell_z))
		speeds.append(_animal.bell_speed)
		var last := speeds.size() - 2
		if last > 0 and speeds[last] > speeds[last - 1] and speeds[last + 1] <= speeds[last] and speeds[last] >= Noises.BELL_FROM and silent <= 0.0:
			silent = Noises.BELL_APART
			rang.append(i)
	for i in rang:
		var most := 0.0
		for k in range(maxi(0, i - AROUND), mini(hung.size(), i + AROUND)): most = maxf(most, hung[k].distance_to(hung[i]))
		is_true(most > SEEN, "it only moves by %.3f radians when it rings" % most)
	return rang
