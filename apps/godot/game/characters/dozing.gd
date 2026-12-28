class_name Dozing
extends RefCounted
## Whoever does nothing for a while dozes off where they stand, sit or lie: blinks get long, a yawn, the head sinks and comes up once more, and
## then they're off, until something wakes them. How far they are is up to when it began, and all else to the server's clock, so it
## looks the same to everyone, also to those who come later.

## When it begins, in seconds after they dozed off: the yawn, the nod, and from when to when they sink into it for good.
const YAWNS := 2.2
const NODS := 6.4
const NODDED := 9.9
const SINKS := Vector2(9.6, 12.2)
## When Zs begin to float up, and whoever lies there already is asleep sooner, as there's nothing to sink.
const SNORES := 12.8
const LIES_ASLEEP := 7.0
## How fast they breathe, in radians a second, and how much taller they get by that.
const BREATHES := 1.3
const DEEP := 0.022
## How long each of the ways to wake up takes, in seconds.
const WAKES: Array[float] = [1.8, 3.1]

## What they do in a dream now and then, for how long, and how long it's quiet in between, in seconds.
enum Dream { SMILES, MUMBLES, TIPS, WAGS }
const DREAMS: Array[float] = [3.2, 2.2, 2.8, 1.8]
const QUIET := Vector2(5, 13)
## When whoever nearly tips over notices, and is back.
const TIPS_AT := 1.75
const TIPPED := 2.2

static var SETS: Dictionary[StringName, Array] = {
	&"doze": [_droops, _leans_head, _snores],
	&"doze sit": [_droops_seated, _tilts_seated, _snores_seated],
	&"doze spring": [_snores_soaked],
	&"doze springSit": [_snores_soaked_seated],
	&"wake": [_starts, Fidgets._stretches],
	&"wake sit": [_starts_seated, Fidgets._stretches_seated],
}

static var _DOZES_OFF: Array = [
	_beat(&"sleepy", 0.5), _beat(&"closed", 0.6), _beat(&"sleepy", 0.8), _beat(&"closed", 0.8), _beat(&"closed", 1.7, &"yawn"), _beat(&"sleepy", 1.0),
	_beat(&"closed", 0.7), _beat(&"sleepy", 1.2), _beat(&"closed", 1.7), _beat(&"wide", 0.6, &"oh"), _beat(&"sleepy", 0.7),
]
static var _LIES_DOWN: Array = [
	_beat(&"sleepy", 0.5), _beat(&"closed", 0.6), _beat(&"sleepy", 0.8), _beat(&"closed", 0.8), _beat(&"closed", 1.7, &"yawn"), _beat(&"sleepy", 1.0),
]
static var _WAKES_UP: Array = [
	[_beat(&"wide", 0.7, &"oh"), _beat(&"left", 0.4, &"oh"), _beat(&"right", 0.4, &"oh"), _beat(&"open", 0.3)],
	[_beat(&"sleepy", 0.5), _beat(&"closed", 1.3, &"yawn"), _beat(&"happy", 1.3)],
]
static var _SLEEPS := _beat(&"closed", 1.0)
static var _BREATHES_IN := _beat(&"closed", 1.0, &"oh")
static var _GLAD := _beat(&"closed", 1.0, &"grin")
static var _MUMBLES := _beat(&"closed", 1.0, &"talk")
static var _HALF_AWAKE := _beat(&"sleepy", 1.0, &"oh")

## For how long it has dozed, in seconds, or below 0 once it's awake, and for how long it has been that.
var dozed := -1.0
var awake := INF
## When it woke up, on the clock of whoever asks, for the way it does that.
var woke_at := 0

var _dreams := Rounds.new(PackedFloat64Array(DREAMS), QUIET)


static func _beat(eyes: StringName, seconds: float, mouth := &"smile") -> Expressions.Beat: return Expressions.Beat.new(eyes, mouth, seconds)


## It dozes, for so many seconds by now.
func sleep(so_long: float) -> void:
	dozed = so_long
	awake = INF


## It doesn't anymore. Whoever wasn't asleep yet only goes on.
func wake(now: int) -> void:
	awake = 0.0 if dozed > SINKS.x else INF
	woke_at = now
	dozed = -1.0


func is_dozing() -> bool: return dozed >= 0.0


## Whether it's still waking up, in that way.
func is_waking(style: int) -> bool: return awake < WAKES[style % WAKES.size()]


## Those that breathe through their mouth, with their head back.
static var SNORING: Array[Callable] = [_snores, _snores_seated, _snores_soaked, _snores_soaked_seated]


## What it looks like. `style` is the way in which it does that, and `time` the clock that all of them have.
func face(style: int, lies: bool, snores: bool, seed_: int, time: float) -> Expressions.Beat:
	if dozed < 0.0: return _at(_WAKES_UP[style % _WAKES_UP.size()], awake, _SLEEPS)
	if dozed < (LIES_ASLEEP if lies else SINKS.x): return _at(_LIES_DOWN if lies else _DOZES_OFF, dozed, _SLEEPS)
	if dozed > SINKS.y:
		var dream := _dreams.at(seed_, time)
		if dream.since < DREAMS[dream.which]: match dream.which:
			Dream.SMILES: return _GLAD
			Dream.MUMBLES: return _MUMBLES if sin(dream.since * 15.0) > 0.0 else _SLEEPS
			Dream.TIPS: if not lies and dream.since > TIPS_AT and dream.since < TIPPED + 0.3: return _HALF_AWAKE
	return _BREATHES_IN if not lies and snores and cos(time * BREATHES) > 0.0 else _SLEEPS

static func _at(beats: Array, time: float, after: Expressions.Beat) -> Expressions.Beat:
	for beat: Expressions.Beat in beats:
		if time < beat.seconds: return beat
		time -= beat.seconds
	return after


## What a dream does to the pose of someone who's asleep.
func dream(pose: Joints, lies: bool, seed_: int, time: float) -> void:
	if dozed <= SINKS.y: return
	var its := _dreams.at(seed_, time)
	var since := its.since
	if its.which == Dream.WAGS:
		pose.tail_wag += sin(since * 13.0) * 0.22 * Poses.held(0.0, DREAMS[Dream.WAGS], since, 0.3)
	elif its.which == Dream.TIPS and not lies:
		var tips := Poses.smooth(0.0, TIPS_AT, since) * (1.0 - Poses.smooth(TIPS_AT, TIPS_AT + 0.22, since))
		var start := Poses.during(TIPS_AT, TIPPED + 0.2, since)
		pose.lean += tips * 0.05
		pose.chest_lean += tips * 0.15 - start * 0.12
		pose.nod += tips * 0.12 - start * 0.16
		pose.left_arm += start * 0.3
		pose.right_arm += start * 0.3
		pose.tail_lift += start * 0.25


## Slow and deep. `much` is how far asleep it is.
static func breathe(pose: Joints, time: float, much: float) -> float:
	var breath := sin(time * BREATHES)
	pose.squash += breath * DEEP * much
	return breath


## How far asleep someone who lies there is.
static func lies(dozed_for: float) -> float: return Poses.smooth(YAWNS, LIES_ASLEEP, dozed_for)


# All that comes before they're off, and how far off they are
static func _falls(pose: Joints, dozed_for: float) -> float:
	if dozed_for < YAWNS:
		var tired := Poses.during(0.4, YAWNS, dozed_for)
		pose.nod += tired * 0.08
	elif dozed_for < NODS: Fidgets._yawns(pose, dozed_for - YAWNS, 0.0)
	elif dozed_for < NODDED: Fidgets._nods_off(pose, dozed_for - NODS, 0.0)
	var much := Poses.smooth(SINKS.x, SINKS.y, dozed_for)
	pose.tail_lift += much * -0.2
	return much


# --- Standing. Each gets the clock, and for how long it has dozed.

# Head down, all of it hanging, and swaying a little
static func _droops(pose: Joints, time: float, dozed_for: float) -> void:
	var much := _falls(pose, dozed_for)
	var breath := breathe(pose, time, much)
	var sways := sin(time * 0.7)
	pose.chest_lean += much * (0.18 - breath * 0.02)
	pose.nod += much * (0.3 + sin(time * 0.55) * 0.05)
	pose.sway += much * sways * 0.035
	pose.tilt += much * (0.07 + sin(time * 0.7 - 0.6) * 0.06)
	pose.left_arm = lerpf(pose.left_arm, 0.38, much)
	pose.right_arm = lerpf(pose.right_arm, 0.38, much)
	pose.left_arm_swing += much * -0.15
	pose.right_arm_swing += much * -0.15


# On one leg, with its paws together and its head on its shoulder
static func _leans_head(pose: Joints, time: float, dozed_for: float) -> void:
	var much := _falls(pose, dozed_for)
	var breath := breathe(pose, time, much)
	var sways := sin(time * 0.6)
	Arms.both(pose, Arms.CLASPED, much)
	Fidgets.rests_leg(pose, false, much)
	pose.shift += much * 0.025
	pose.sway += much * (0.05 + sways * 0.02)
	pose.chest_sway += much * -0.05
	pose.chest_lean += much * (0.07 - breath * 0.02)
	pose.tilt += much * (0.24 + sin(time * 0.6 - 0.7) * 0.05)
	pose.nod += much * 0.14


# Head back and mouth open, rocking with every breath
static func _snores(pose: Joints, time: float, dozed_for: float) -> void:
	var much := _falls(pose, dozed_for)
	var breath := breathe(pose, time, much * 1.4)
	pose.chest_lean += much * (-0.08 - breath * 0.035)
	pose.nod += much * (-0.14 - breath * 0.06)
	pose.tilt += much * sin(time * 0.5) * 0.08
	pose.sway += much * sin(time * 0.5 + 0.8) * 0.025
	pose.left_arm = lerpf(pose.left_arm, 0.5 + breath * 0.04, much)
	pose.right_arm = lerpf(pose.right_arm, 0.5 + breath * 0.04, much)


# --- Sitting

static func _droops_seated(pose: Joints, time: float, dozed_for: float) -> void:
	_droops(pose, time, dozed_for)
	Fidgets._seat(pose, time)


# Slowly over to one side, and back before it falls
static func _tilts_seated(pose: Joints, time: float, dozed_for: float) -> void:
	var much := _falls(pose, dozed_for)
	var breath := breathe(pose, time, much)
	var over := 0.6 + sin(time * 0.45) * 0.4
	Fidgets._seat(pose, time)
	pose.chest_sway += much * over * 0.14
	pose.tilt += much * over * 0.24
	pose.chest_lean += much * (0.08 - breath * 0.02)
	pose.nod += much * 0.16


static func _snores_seated(pose: Joints, time: float, dozed_for: float) -> void:
	_snores(pose, time, dozed_for)
	Fidgets._seat(pose, time)
	var much := Poses.smooth(SINKS.x, SINKS.y, dozed_for)
	pose.lean += much * -0.1
	pose.left_arm = lerpf(pose.left_arm, 0.55, much)
	pose.right_arm = lerpf(pose.right_arm, 0.55, much)
	pose.left_arm_swing = lerpf(pose.left_arm_swing, 0.6, much)
	pose.right_arm_swing = lerpf(pose.right_arm_swing, 0.6, much)


# --- In a hot spring, where heads have to stay up

static func _snores_soaked(pose: Joints, time: float, dozed_for: float) -> void:
	_snores(pose, time, dozed_for)
	pose.rise -= smoothstep(0.0, 1.4, dozed_for) * 0.035


static func _snores_soaked_seated(pose: Joints, time: float, dozed_for: float) -> void: Fidgets._in_there(pose, time, dozed_for, _snores)


# --- Waking up. These only get for how long they have been awake.

# With a start: where was it again?
static func _starts(pose: Joints, _time: float, woken_for: float) -> void:
	var start := Poses.during(0.0, 0.5, woken_for)
	var stiff := Poses.held(0.0, 1.5, woken_for, 0.15)
	pose.hop = Poses.during(0.02, 0.3, woken_for) * 0.03
	pose.squash = start * 0.04
	pose.chest_lean = stiff * -0.06
	pose.nod = stiff * -0.08
	pose.look_turn += Poses.during(0.5, 1.05, woken_for) * 0.4 - Poses.during(1.0, 1.6, woken_for) * 0.4
	pose.left_arm = 0.45 + stiff * 0.3
	pose.right_arm = pose.left_arm
	pose.left_elbow = stiff * 0.7
	pose.right_elbow = pose.left_elbow
	pose.tail_lift = stiff * 0.3


static func _starts_seated(pose: Joints, time: float, woken_for: float) -> void:
	_starts(pose, time, woken_for)
	Fidgets._seat(pose, time)
