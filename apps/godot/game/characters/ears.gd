class_name Ears
extends RefCounted
## Ears that move by themselves, with a mood, and with everything the head does.

## What ears do along with each pair of eyes: 1 for hanging all the way down, and how far they lean back, in radians. Below 0
## they go up, and ahead.
const WITH_EYES: Dictionary[StringName, Vector2] = {
	&"open": Vector2(0, 0), &"wide": Vector2(-0.14, -0.14), &"stars": Vector2(-0.14, -0.1), &"up": Vector2(-0.06, -0.16),
	&"left": Vector2(0, -0.08), &"right": Vector2(0, -0.08), &"wink": Vector2(0.06, 0), &"winkLeft": Vector2(0.06, 0),
	&"happy": Vector2(0.16, 0.1), &"cozy": Vector2(0.28, 0.14), &"closed": Vector2(0.34, 0.1), &"sleepy": Vector2(0.34, 0.1),
	&"squeezed": Vector2(0.4, 0.24), &"teary": Vector2(0.85, 0.1), &"scared": Vector2(0.7, 0.3),
}
## What some mouths add to that.
const WITH_MOUTH: Dictionary[StringName, Vector2] = {
	&"pout": Vector2(0.34, 0.04), &"ouch": Vector2(0.22, 0.1), &"wail": Vector2(0.16, 0.1), &"yawn": Vector2(0.1, 0.26), &"oh": Vector2(-0.04, -0.06),
}
## How firmly each part of an ear follows the one before, and how soon it stops swinging. The tip is the loosest.
const FIRM_ROOT := 210.0
const FIRM_TIP := 115.0
const DAMPING := 0.4
## What a wind of 8 m/s does: from ahead it lays them back, and from the side it swings them over. How much they flutter in it,
## how fast in radians a second, how much later the tip does, and the most wind they feel.
const BLOWN_BACK := 0.42
const BLOWN_ASIDE := 0.36
const FLUTTER := 0.13
const FLUTTER_SPEED := 23.0
const FLUTTER_DELAY := 0.9
const MOST_BREEZE := 1.6
## Longer steps would make the springs overshoot more and more.
const LONGEST_STEP := 1.0 / 60.0
## How far they trail behind: for each m/s up, and each radian a second the head tilts, nods or turns, and the most of each.
const TRAIL_RISING := 0.07
const TRAIL_TILTING := 0.05
const TRAIL_NODDING := 0.045
const TRAIL_TURNING := 0.02
const MOST := 6.0
const MOST_TURNING := 8.0
## All of that in the order in which `update` takes it: rising, tilting, nodding and turning.
const TRAILS := Vector4(TRAIL_RISING, TRAIL_TILTING, TRAIL_NODDING, TRAIL_TURNING)
const MOST_TRAILS := Vector4(MOST, MOST, MOST, MOST_TURNING)
## The least and the most that an ear hangs down, and how far it swings to each side of that.
const DROOP_LEAST := -0.16
const DROOP_MOST := 1.0
const SWING_IN := -0.25
const SWING_OUT := 0.9
## How much is left of all that under a hat, and how high up on the head that ends.
const UNDER_HAT_SHARE := 0.35
const UNDER_HAT_TOP := 0.48
## One ear twitches every few seconds, for this long, and this far, and more often with something between them.
const TWITCH_SECONDS := 0.2
const TWITCH_FAR := 0.42
## Long ears flop over now and then, one or both, for a while in seconds.
const FLOP_CHANCE := 0.6
const FLOP_LEAST := 0.7
## So many of them until their order starts over.
const MANY := 8

## How each part is turned: those of the left ear from the root to the tip, and then those of the right one.
var turns: Array[Quaternion] = []
var under_hat := false:
	set(value):
		under_hat = value
		for joint in _joints: joint.do_only(UNDER_HAT_SHARE if value and joint.height < UNDER_HAT_TOP else 1.0)

## What moves the ears apart from a mood, all by the second.
var rising := 0.0
var tilting := 0.0
var nodding := 0.0
var turning := 0.0
## From 0 to 1: how much they hang down, being wet, how much they're laid back to get under something, how much wind there
## is, and how hard it shakes itself.
var soaked := 0.0
var ducked := 0.0
var wind := 0.0
var shaking := 0.0
## The wind as it feels it: x to its left and y ahead, where 1 is about 8 m/s.
var breeze := Vector2.ZERO
## Whether something sits between them.
var tickled := false

var _joints: Array[Joint] = []
## How far each part of the left ear is out and back, and then the same of the right one, and how fast they go there.
var _bent := PackedVector4Array()
var _speeds := PackedVector4Array()
var _flop := Vector2.ZERO
var _twitches: Rounds
var _tickles: Rounds
var _flops: Rounds
var _flopped := -1
## Which one twitches, whose ears they are, whether they were tickled, and from when to when they neither twitch nor flop over anew.
var _twitching := 0
var _seed := 0
var _was_tickled := false
var _quiet_from := 0.0
var _quiet_until := 0.0
## The face they go with, and what they do along with it: how far down and back, how much further back the right one is than the left one,
## which of them winks, if any, and whether it's awake.
var _eyes := &""
var _mouth := &""
var _mood := Vector2.ZERO
var _listening := 0.0
var _winking := -1
var _awake := true


func _init() -> void:
	var twitches := PackedFloat64Array()
	twitches.resize(MANY)
	_flops = Rounds.new(twitches.duplicate(), Vector2(4, 11))
	twitches.fill(TWITCH_SECONDS)
	_twitches = Rounds.new(twitches, Vector2(2.5, 8))
	_tickles = Rounds.new(twitches, Vector2(0.5, 1.6))


## `joints` are those of the left ear.
func become(joints: Array) -> void:
	_joints.clear()
	for i in joints.size(): _joints.append(Joint.new(joints[i], i, joints.size()))
	under_hat = under_hat
	_bent.resize(joints.size())
	_bent.fill(Vector4.ZERO)
	_speeds.resize(joints.size())
	_speeds.fill(Vector4.ZERO)
	turns.resize(joints.size() * 2)
	turns.fill(Quaternion.IDENTITY)


## `rest` is 1 for lying down, where nothing swings about. `seed_` is whose ears they are, and `time` what the things they do
## by themselves go by, in seconds.
func update(eyes: StringName, mouth: StringName, rest: float, seed_: int, time: float, seconds: float) -> void:
	var calm := 1.0 - rest
	if eyes != _eyes or mouth != _mouth: _go_with(eyes, mouth)
	var twitching := 0.0
	if time < _quiet_from or time >= _quiet_until or seed_ != _seed or tickled != _was_tickled: twitching = _twitch(seed_, time)
	var trails := Vector4(rising, tilting, nodding, turning).clamp(-MOST_TRAILS, MOST_TRAILS) * TRAILS * calm
	var down := _mood.x + soaked * 0.7 + ducked
	var back := _mood.y + wind * 0.5 + ducked * 0.5 + trails.z
	var across := trails.y - trails.w
	var blows := 0.0
	if breeze:
		# Laid back to get under something, they're out of it
		var blown := breeze.limit_length(MOST_BREEZE) * calm * (1.0 - ducked)
		blows = blown.length()
		across += blown.x * BLOWN_ASIDE
		back -= blown.y * BLOWN_BACK
	# From here on, x is the left ear and y the right one
	var droops := Vector2(down, down)
	var behind := Vector2(back - _listening, back + _listening)
	var swings := Vector2(trails.x + across, trails.x - across)
	if _winking >= 0: droops[_winking] += 0.3
	if twitching:
		swings[_twitching] += twitching * TWITCH_FAR
		behind[_twitching] += twitching * 0.2
	if shaking: swings += Vector2(sin(time * 42.0 + 1.0), sin(time * 42.0 - 1.0)) * shaking * 0.4
	droops = droops.clampf(DROOP_LEAST, DROOP_MOST)
	swings = swings.clampf(SWING_IN, SWING_OUT)
	var hanging := droops.maxf(0.0)
	# Down already, there's nothing left to flop over
	var flopped := _flop * calm * (Vector2.ONE - hanging) if _awake else Vector2.ZERO
	var hangs := hanging != Vector2.ZERO
	var flops := flopped != Vector2.ZERO
	# Both ears at once, each with how far it's out and back, as that takes as long as one number of one of them
	var leaning := Vector4(droops.x, behind.x, droops.y, behind.y)
	var swinging := Vector4(swings.x, hanging.x, swings.y, hanging.y)
	var flutters := time * FLUTTER_SPEED
	var steps := maxi(1, ceili(seconds / LONGEST_STEP))
	var step := seconds / steps
	var length := _joints.size()
	for i in length:
		var joint := _joints[i]
		var to := leaning * joint.leans + swinging * joint.swings
		if flops: to -= Vector4(0.0, flopped.x, 0.0, flopped.y) * joint.flops
		if blows:
			var late := flutters - joint.later
			to += Vector4(0.0, sin(late + 1.0), 0.0, sin(late - 1.0)) * joint.flutters * blows
		var firmness := joint.firmness
		var slowing := joint.slowing
		var bent := _bent[i]
		var speed := _speeds[i]
		for n in steps:
			speed += ((to - bent) * firmness - speed * slowing) * step
			bent += speed * step
		_bent[i] = bent
		_speeds[i] = speed
		var left := Quaternion(Vector3.BACK, -bent.x)
		var right := Quaternion(Vector3.BACK, bent.z)
		if hangs and joint.twists:
			left *= Quaternion(Vector3.UP, hanging.x * joint.twists)
			right *= Quaternion(Vector3.UP, -hanging.y * joint.twists)
		turns[i] = left * Quaternion(joint.hinge, -bent.y)
		turns[length + i] = right * Quaternion(joint.hinge_right, -bent.w)


## How fast their tips turn, in radians a second.
func swings() -> float: return _speeds[-1].length() if _speeds else 0.0


## How far one of them twitches, from 0 to 1, and which one, and how each flops over. Remembers from when to when nothing changes about that.
func _twitch(seed_: int, time: float) -> float:
	var twitch := (_tickles if tickled else _twitches).at(seed_, time)
	_flops.at(seed_, time)
	if _flops.count != _flopped:
		_flopped = _flops.count
		for i in 2:
			var chance := Rounds.chance_of([seed_, _flopped, 1 if i == 0 else -1])
			_flop[i] = 0.0 if chance < FLOP_CHANCE else FLOP_LEAST + (1.0 - FLOP_LEAST) * ((chance - FLOP_CHANCE) / (1.0 - FLOP_CHANCE))
	_seed = seed_
	_was_tickled = tickled
	_quiet_from = maxf(twitch.starts + TWITCH_SECONDS, _flops.starts)
	_quiet_until = minf(twitch.ends, _flops.ends)
	_twitching = 0 if twitch.chance < 0.5 else 1
	return sin(twitch.since / TWITCH_SECONDS * PI) if twitch.since < TWITCH_SECONDS else 0.0


func _go_with(eyes: StringName, mouth: StringName) -> void:
	_eyes = eyes
	_mouth = mouth
	_mood = WITH_EYES[eyes] + (WITH_MOUTH[mouth] if mouth in WITH_MOUTH else Vector2.ZERO)
	_awake = eyes != &"closed" and eyes != &"sleepy"
	# The one on the side it looks to is ahead of the other
	_listening = 0.14 if eyes == &"left" else (-0.14 if eyes == &"right" else 0.0)
	_winking = 0 if eyes == &"winkLeft" else (1 if eyes == &"wink" else -1)


## One part of an ear, and how much of everything it does.
class Joint:
	var height: float
	var hinge: Vector3
	## The hinge of the right ear, where it runs the other way.
	var hinge_right: Vector3
	var out: float
	var twist: float
	var fold: float
	var flop: float
	var swing: float
	var lean: float
	var firmness: float
	var slowing: float
	## How much it flutters in the wind, and how much later than the root, in radians.
	var flutter: float
	var later: float
	## The same with only its share of everything, as under a hat, and for both ears at once: how far each is out and back.
	var leans: Vector4
	var swings: Vector4
	var flops: float
	var flutters: float
	var twists: float

	func _init(from: Dictionary, i: int, length: int) -> void:
		height = from.at[1]
		hinge = Vector3(from.hinge[0], from.hinge[1], from.hinge[2]).normalized()
		hinge_right = Vector3(hinge.x, -hinge.y, hinge.z)
		out = from.out
		twist = from.twist
		fold = from.fold
		flop = from.flop
		swing = from.swing
		lean = from.lean
		firmness = lerpf(FIRM_ROOT, FIRM_TIP, float(i) / length)
		slowing = 2.0 * DAMPING * sqrt(firmness)
		flutter = FLUTTER * (i + 1.0) / length
		later = i * FLUTTER_DELAY

	## `share` is how much is left of everything.
	func do_only(share: float) -> void:
		leans = Vector4(out, lean, out, lean) * share
		swings = Vector4(swing, -fold, swing, -fold) * share
		flops = flop * share
		flutters = flutter * share
		twists = twist * share
