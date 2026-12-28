class_name Expressions
extends RefCounted
## Decides which face a cat makes, one little scene after another: the same one on every screen.

static var CALM := Beat.new(&"open", &"smile", 0.0)
static var LOOK_AROUND: Array = [Beat.new(&"left", &"smile", 1.3, 0.32), Beat.new(&"right", &"smile", 1.3, -0.32)]
static var LOOK_BACK: Array = [Beat.new(&"right", &"smile", 1.1, -0.32), Beat.new(&"left", &"blep", 1.5, 0.28)]
static var YAWN: Array = [Beat.new(&"sleepy", &"smile", 1.1, 0.0, 0.0, 0.06), Beat.new(&"closed", &"yawn", 1.3, 0.0, 0.0, -0.16), Beat.new(&"sleepy", &"smile", 0.9)]
static var BLEP: Array = [Beat.new(&"open", &"blep", 1.9, 0.0, 0.12)]
static var GLAD: Array = [Beat.new(&"happy", &"smile", 1.6, 0.0, -0.1)]

static var FACES := {
	&"idle": {"pause": Vector2(3, 7), "acts": [
		LOOK_AROUND,
		LOOK_BACK,
		YAWN,
		BLEP,
		GLAD,
		[Beat.new(&"cozy", &"smile", 1.5)],
		[Beat.new(&"open", &"grin", 1.4, 0.0, 0.1)],
		[Beat.new(&"winkLeft", &"smile", 0.8, 0.0, 0.1)],
		[Beat.new(&"open", &"pout", 1.5, 0.0, -0.12)],
	]},
	# A butterfly on its head
	&"guest": {"pause": Vector2(1.5, 4), "acts": [
		[Beat.new(&"up", &"oh", 1.7, 0.0, 0.0, -0.24), Beat.new(&"happy", &"grin", 1.8, 0.0, 0.1, -0.08)],
		# Trying to see it from one side, and then from the other
		[Beat.new(&"up", &"smile", 1.3, 0.0, 0.24, -0.18), Beat.new(&"up", &"smile", 1.3, 0.0, -0.24, -0.18), Beat.new(&"cozy", &"smile", 1.5)],
		# It tickles
		[Beat.new(&"up", &"pout", 1.0, 0.0, 0.0, -0.14), Beat.new(&"squeezed", &"smile", 1.9, 0.0, 0.22, 0.02, true), Beat.new(&"open", &"blep", 1.3)],
		[Beat.new(&"up", &"grin", 1.5, 0.16, 0.0, -0.2), Beat.new(&"stars", &"grin", 1.5, 0.0, 0.0, -0.1)],
	]},
	&"walk": {"pause": Vector2(3, 6), "acts": [
		[Beat.new(&"happy", &"smile", 1.4)],
		[Beat.new(&"open", &"grin", 1.8)],
		[Beat.new(&"open", &"blep", 1.8)],
	]},
	&"sit": {"pause": Vector2(1, 2.8), "acts": [
		LOOK_AROUND,
		LOOK_BACK,
		YAWN,
		BLEP,
		GLAD,
		[Beat.new(&"cozy", &"smile", 2.2, 0.0, 0.0, 0.05)],
		# Something up in the sky
		[Beat.new(&"wide", &"oh", 1.4, 0.15, 0.0, -0.2), Beat.new(&"stars", &"grin", 1.3, 0.15, 0.0, -0.2)],
		# Nods off, and wakes up with a start
		[Beat.new(&"sleepy", &"smile", 1.2, 0.0, 0.0, 0.05), Beat.new(&"closed", &"smile", 1.7, 0.0, 0.08, 0.16), Beat.new(&"wide", &"oh", 0.7, 0.0, 0.0, -0.05)],
		[Beat.new(&"wink", &"smile", 0.8, 0.0, -0.1)],
		[Beat.new(&"open", &"pout", 1.6, 0.0, 0.12), Beat.new(&"happy", &"grin", 1.2)],
	]},
	&"lie": {"pause": Vector2(0.6, 2), "acts": [
		YAWN,
		BLEP,
		GLAD,
		[Beat.new(&"left", &"smile", 1.6, 0.35), Beat.new(&"sleepy", &"smile", 1.4, 0.2)],
		[Beat.new(&"cozy", &"smile", 3.2, 0.0, 0.12)],
		# A nap
		[Beat.new(&"sleepy", &"smile", 1.6), Beat.new(&"closed", &"smile", 5.0, 0.0, 0.1, 0.12), Beat.new(&"sleepy", &"smile", 1.0)],
		[Beat.new(&"sleepy", &"blep", 1.4), Beat.new(&"closed", &"blep", 3.4, 0.0, -0.1, 0.1)],
		[Beat.new(&"open", &"pout", 1.4, 0.0, -0.15)],
	]},
	&"dance": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"happy", &"grin", 1.6)],
		[Beat.new(&"open", &"laugh", 1.4)],
		[Beat.new(&"stars", &"grin", 1.6)],
		[Beat.new(&"squeezed", &"laugh", 1.2)],
		[Beat.new(&"wink", &"grin", 0.7), Beat.new(&"winkLeft", &"grin", 0.7)],
		[Beat.new(&"left", &"smile", 0.6), Beat.new(&"right", &"smile", 0.6), Beat.new(&"happy", &"laugh", 1.0)],
		[Beat.new(&"open", &"blep", 1.3)],
	]},
	# What others do makes them feel
	&"curious": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"open", &"smile", 2.4), Beat.new(&"happy", &"smile", 1.2)],
		[Beat.new(&"open", &"smile", 1.6, 0.0, 0.12), Beat.new(&"open", &"grin", 1.6)],
		[Beat.new(&"open", &"oh", 0.5), Beat.new(&"open", &"smile", 2.2, 0.0, -0.1)],
	]},
	&"glad": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"happy", &"smile", 2.0), Beat.new(&"open", &"grin", 1.4)],
		[Beat.new(&"open", &"grin", 1.2), Beat.new(&"happy", &"grin", 1.8)],
		[Beat.new(&"cozy", &"smile", 1.4, 0.0, 0.1), Beat.new(&"happy", &"smile", 1.6)],
	]},
	&"delighted": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"oh", 0.35), Beat.new(&"happy", &"laugh", 1.7), Beat.new(&"happy", &"smile", 1.4)],
		[Beat.new(&"stars", &"grin", 1.4), Beat.new(&"happy", &"laugh", 1.6)],
		[Beat.new(&"open", &"laugh", 1.2), Beat.new(&"happy", &"grin", 2.0)],
	]},
	&"thrilled": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"oh", 0.6), Beat.new(&"stars", &"laugh", 2.6)],
		[Beat.new(&"stars", &"laugh", 1.8), Beat.new(&"squeezed", &"laugh", 1.0), Beat.new(&"stars", &"grin", 1.4)],
	]},
	&"amused": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"oh", 0.4), Beat.new(&"squeezed", &"laugh", 1.8), Beat.new(&"happy", &"grin", 1.4)],
		[Beat.new(&"happy", &"laugh", 1.5), Beat.new(&"wink", &"grin", 0.8), Beat.new(&"happy", &"smile", 1.2)],
	]},
	&"hopeful": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"smile", 1.4), Beat.new(&"open", &"oh", 0.9)],
		[Beat.new(&"open", &"oh", 0.8), Beat.new(&"wide", &"grin", 1.4)],
	]},
	&"hungry": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"stars", &"grin", 1.6), Beat.new(&"open", &"blep", 1.2)],
		[Beat.new(&"wide", &"oh", 0.4), Beat.new(&"stars", &"smile", 1.6), Beat.new(&"happy", &"blep", 1.2)],
		[Beat.new(&"open", &"blep", 1.0), Beat.new(&"stars", &"laugh", 1.6)],
	]},
	&"worried": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"oh", 1.4), Beat.new(&"teary", &"pout", 1.6)],
		[Beat.new(&"scared", &"oh", 1.2), Beat.new(&"wide", &"pout", 1.6)],
	]},
	&"sorry": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"teary", &"pout", 1.4, 0.0, 0.14), Beat.new(&"cozy", &"smile", 1.6)],
		[Beat.new(&"open", &"pout", 1.3, 0.0, -0.14), Beat.new(&"happy", &"smile", 1.6)],
	]},
	# What happens around them
	&"wonder": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"oh", 1.1), Beat.new(&"stars", &"grin", 2.2), Beat.new(&"happy", &"smile", 1.6)],
		[Beat.new(&"open", &"oh", 1.8), Beat.new(&"open", &"smile", 2.0, 0.0, 0.08)],
		[Beat.new(&"stars", &"oh", 1.6), Beat.new(&"stars", &"smile", 2.4)],
	]},
	&"spooked": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"scared", &"oh", 0.8), Beat.new(&"squeezed", &"ouch", 1.2), Beat.new(&"scared", &"pout", 2.0)],
		[Beat.new(&"squeezed", &"pout", 1.6), Beat.new(&"wide", &"oh", 0.7), Beat.new(&"squeezed", &"ouch", 1.4)],
	]},
	&"grumbles": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"open", &"pout", 1.3), Beat.new(&"squeezed", &"pout", 0.9), Beat.new(&"open", &"pout", 1.6, 0.0, -0.1)],
		[Beat.new(&"squeezed", &"oh", 0.6), Beat.new(&"open", &"pout", 2.6)],
	]},
	&"startled": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"scared", &"oh", 0.7), Beat.new(&"squeezed", &"ouch", 0.6), Beat.new(&"wide", &"smile", 1.0)],
		[Beat.new(&"wide", &"yawn", 0.8), Beat.new(&"scared", &"oh", 1.2)],
	]},
	# Out of the fire, tail first
	&"hurt": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"oh", 0.25), Beat.new(&"squeezed", &"ouch", 3.0), Beat.new(&"teary", &"pout", 2.5, 0.0, 0.0, 0.08)],
		[Beat.new(&"squeezed", &"yawn", 0.8, 0.0, 0.0, -0.15), Beat.new(&"squeezed", &"ouch", 1.4), Beat.new(&"wide", &"oh", 0.5), Beat.new(&"squeezed", &"ouch", 0.7), Beat.new(&"teary", &"ouch", 2.5)],
		[Beat.new(&"wide", &"yawn", 0.6), Beat.new(&"squeezed", &"ouch", 2.7), Beat.new(&"teary", &"pout", 2.5, 0.0, 0.12)],
	]},
	&"pat": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"happy", &"smile", 1.6), Beat.new(&"open", &"grin", 1.6)],
		[Beat.new(&"cozy", &"smile", 1.8), Beat.new(&"happy", &"grin", 1.4)],
		[Beat.new(&"open", &"grin", 1.2), Beat.new(&"wink", &"smile", 0.8), Beat.new(&"happy", &"smile", 1.2)],
	]},
	&"patted": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"happy", &"smile", 1.8), Beat.new(&"squeezed", &"grin", 1.4)],
		[Beat.new(&"cozy", &"smile", 1.5), Beat.new(&"happy", &"blep", 1.8)],
		[Beat.new(&"squeezed", &"smile", 1.4), Beat.new(&"happy", &"grin", 1.8)],
	]},
	&"openArms": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"grin", 1.6), Beat.new(&"happy", &"smile", 1.2)],
		[Beat.new(&"open", &"smile", 1.4), Beat.new(&"stars", &"grin", 1.6)],
		[Beat.new(&"happy", &"grin", 1.4), Beat.new(&"teary", &"smile", 1.6)],
	]},
	&"hug": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"happy", &"smile", 2.6), Beat.new(&"squeezed", &"smile", 1.8)],
		[Beat.new(&"cozy", &"smile", 2.0), Beat.new(&"happy", &"grin", 2.4)],
		[Beat.new(&"squeezed", &"grin", 1.4), Beat.new(&"happy", &"smile", 3.0)],
	]},
	&"wave": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"open", &"grin", 0.8), Beat.new(&"wink", &"grin", 1.6)],
		[Beat.new(&"happy", &"grin", 2.4)],
		[Beat.new(&"wide", &"oh", 0.4), Beat.new(&"happy", &"laugh", 2.0)],
		[Beat.new(&"winkLeft", &"smile", 0.9), Beat.new(&"open", &"grin", 1.5)],
	]},
	&"cheer": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"stars", &"laugh", 2.4)],
		[Beat.new(&"squeezed", &"laugh", 1.1), Beat.new(&"stars", &"grin", 1.3)],
		[Beat.new(&"wide", &"oh", 0.4), Beat.new(&"stars", &"laugh", 2.0)],
		[Beat.new(&"happy", &"laugh", 1.2), Beat.new(&"open", &"laugh", 1.2)],
	]},
	&"bow": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"closed", &"smile", 2.2)],
		[Beat.new(&"cozy", &"smile", 1.5), Beat.new(&"wink", &"smile", 0.9)],
	]},
	&"yes": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"happy", &"grin", 1.8)],
		[Beat.new(&"open", &"grin", 0.8), Beat.new(&"happy", &"smile", 1.0)],
	]},
	&"no": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"closed", &"pout", 2.0)],
		[Beat.new(&"open", &"pout", 1.0), Beat.new(&"squeezed", &"pout", 1.0)],
	]},
	&"shrug": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"up", &"pout", 1.9)],
		[Beat.new(&"left", &"pout", 0.9), Beat.new(&"right", &"smile", 1.0)],
	]},
	&"kiss": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"closed", &"oh", 0.85), Beat.new(&"wink", &"grin", 1.4)],
		[Beat.new(&"happy", &"oh", 0.85), Beat.new(&"winkLeft", &"smile", 1.4)],
	]},
	&"love": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"stars", &"grin", 2.8)],
		[Beat.new(&"happy", &"smile", 1.5), Beat.new(&"stars", &"laugh", 1.4)],
		[Beat.new(&"cozy", &"smile", 1.3), Beat.new(&"happy", &"grin", 1.6)],
	]},
	&"shy": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"left", &"smile", 1.0), Beat.new(&"happy", &"smile", 0.9), Beat.new(&"right", &"smile", 1.0)],
		[Beat.new(&"squeezed", &"smile", 1.1), Beat.new(&"wide", &"smile", 0.8), Beat.new(&"happy", &"smile", 1.0)],
	]},
	&"gasp": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"wide", &"oh", 2.0)],
		[Beat.new(&"wide", &"yawn", 1.1), Beat.new(&"wide", &"oh", 0.9)],
	]},
	&"cry": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"teary", &"wail", 1.2), Beat.new(&"squeezed", &"wail", 2.1)],
		[Beat.new(&"squeezed", &"wail", 1.6), Beat.new(&"teary", &"pout", 0.6), Beat.new(&"teary", &"wail", 1.1)],
	]},
	&"grumpy": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"squeezed", &"pout", 1.2), Beat.new(&"open", &"pout", 1.5)],
		[Beat.new(&"closed", &"pout", 1.4), Beat.new(&"left", &"pout", 1.3)],
	]},
	&"stretch": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"sleepy", &"smile", 0.7), Beat.new(&"closed", &"yawn", 1.4), Beat.new(&"happy", &"smile", 0.8)],
		[Beat.new(&"squeezed", &"smile", 1.9), Beat.new(&"cozy", &"smile", 1.0)],
	]},
	&"sleep": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"closed", &"smile", 9.0)],
		[Beat.new(&"closed", &"smile", 6.0), Beat.new(&"closed", &"blep", 5.0)],
		# Something to eat, in its dream
		[Beat.new(&"closed", &"smile", 5.0), Beat.new(&"closed", &"grin", 1.2), Beat.new(&"happy", &"smile", 2.0)],
	]},
	&"laugh": {"pause": Vector2.ZERO, "acts": [
		[Beat.new(&"squeezed", &"laugh", 2.6)],
		[Beat.new(&"happy", &"laugh", 1.2), Beat.new(&"squeezed", &"laugh", 1.4)],
		[Beat.new(&"squeezed", &"laugh", 1.5), Beat.new(&"open", &"grin", 0.4), Beat.new(&"squeezed", &"laugh", 0.7)],
	]},
}

## What goes on for long enough for others to come along in the middle of it.
const ONGOING: Array[StringName] = [&"idle", &"walk", &"sit", &"lie", &"sleep", &"openArms", &"pat", &"patted"]

var _rounds: Dictionary[StringName, Rounds] = {}
## What `at` was asked for the last time, the answer, and from when to when it stays the same.
var _mood := &""
var _seed := 0
var _beat: Beat
var _starts := 0.0
var _ends := 0.0


## Whether the face for a mood goes by the clock, or else by when the mood began.
static func is_ongoing(mood: StringName) -> bool:
	return mood in ONGOING


## `seed_` is whose face it is, or which time it is that they do this, and `time` goes on by itself, in seconds.
func at(mood: StringName, seed_: int, time: float) -> Beat:
	if mood == _mood and seed_ == _seed and time >= _starts and time < _ends: return _beat
	var acts: Array = FACES[mood].acts
	var rounds: Rounds = _rounds.get(mood)
	if not rounds:
		rounds = Rounds.new(PackedFloat64Array(acts.map(_seconds_of)), FACES[mood].pause)
		_rounds[mood] = rounds
	rounds.at(seed_, time)
	_mood = mood
	_seed = seed_
	_ends = rounds.starts
	for beat: Beat in acts[rounds.which]:
		_starts = _ends
		_ends += beat.seconds
		_beat = beat
		if time < _ends: return beat
	_starts = _ends
	_ends = rounds.ends
	_beat = CALM
	return CALM


static func _seconds_of(act: Array) -> float:
	return act.reduce(func(sum: float, beat: Beat) -> float: return sum + beat.seconds, 0.0)


## One face, for a while, and how the head moves along with it, in radians: left, to its side and down.
class Beat:
	var eyes: StringName
	var mouth: StringName
	var seconds: float
	var turn: float
	var tilt: float
	var nod: float
	## Scratches its cheek, if it has a paw free.
	var scratch: bool

	func _init(eyes_: StringName, mouth_: StringName, seconds_: float, turn_ := 0.0, tilt_ := 0.0, nod_ := 0.0, scratch_ := false) -> void:
		eyes = eyes_
		mouth = mouth_
		seconds = seconds_
		turn = turn_
		tilt = tilt_
		nod = nod_
		scratch = scratch_
