class_name Wet
extends RefCounted
## How wet a cat is, and how it gets rid of that.

## How deep it has to stand in the water to get wet up to there, in metres, and where it's out again.
const DEPTHS: Dictionary[StringName, float] = {&"feet": 0.05, &"belly": 0.27, &"all": 0.45}
const OUT := 0.03
## What it does after it got out, in seconds: drips, gets ready, shakes itself, calms down, and is dry.
const READY: Dictionary[StringName, float] = {&"feet": 0.15, &"belly": 0.45, &"all": 0.75}
const SHAKE: Dictionary[StringName, float] = {&"feet": 0.35, &"belly": 0.7, &"all": 1.05}
const CALM: Dictionary[StringName, float] = {&"feet": 2.15, &"belly": 1.65, &"all": 2.15}
const FLUFFY: Dictionary[StringName, float] = {&"feet": 2.5, &"belly": 1.95, &"all": 2.5}
## How long one foot takes. The other one comes after it.
const FOOT := 0.9
## Feet that are still busy walking after this many seconds are dry.
const DRY_FEET := 2.0
## A quick step or two in a puddle are fine, but not this many seconds of them. Out of it, they count for less again.
const PUDDLE_SOAKS := 0.9
const PUDDLE_FORGETS := 0.5
## Rain takes this long to get through its fur, in seconds. Once it's over, each cat takes a moment of its own until it
## shakes itself, but under a roof it does so at once, without sulking for the first `SKIPS` seconds. One that's too busy
## for as long as it takes to dry doesn't.
const RAIN_SOAKS := 3.0
const RAIN_WAITS := 0.4
const RAIN_WAITS_MORE := 3.1
const RAIN_DRIES := 40.0
const RAIN_SKIPS := 0.7
## Who is wet all over shakes itself, but this many of them hop on one foot to get it out of an ear, and as many twirl. Hops a
## second as radians, and turns.
const SPECIAL := 0.25
const EAR_HOPS := 10.0
const TWIRLS := 2.0

## The most that got wet since it was dry: feet, belly or all.
var soaked := &"feet"
## Whether nothing about it is wet and no rain or puddle is about to change that, so that nobody has to go through all of this for it.
var is_dry := true
## Gives a number between 0 and 1, the same one on every screen.
var _chance: Callable
## Seconds since it got out of the water, without the ones its feet had no time to be shaken.
var _time := INF
var _busy := 0.0
## Seconds in the rain, up to when it's soaked, since then, and until it shakes itself.
var _rained := 0.0
var _since := 0.0
var _waits := 0.0
## Seconds its feet were in puddles lately.
var _stepped := 0.0
## From 0 to 1, how it does it this time.
var _way := 0.0


func _init(chance: Callable) -> void: _chance = chance


## `depth` is how deep it is in the water, in metres.
func update(depth: float, grounded: bool, walking: bool, seconds: float) -> void:
	if depth > DEPTHS[&"feet"] or (_time == 0.0 and depth > OUT):
		var now := &"all" if depth > DEPTHS[&"all"] else (&"belly" if depth > DEPTHS[&"belly"] else &"feet")
		if not _is_wet() or DEPTHS[now] > DEPTHS[soaked]: soaked = now
		_time = 0.0
		_busy = 0.0
		# Rain runs off into the sea, but not for those with only their feet in it
		if now != &"feet": _rained = 0.0
		_way = _chance.call()
	elif soaked == &"feet" and walking and _is_wet():
		_busy += seconds
		# Whoever walks off in the middle of shaking them has had enough of it
		_time = INF if _busy > DRY_FEET or _time > SHAKE[&"feet"] else 0.001
	elif grounded or _time > 0.0: _time += seconds


## All of that at once, once a frame: the water it's in, puddles and rain.
func go_on(depth: float, grounded: bool, walking: bool, in_puddle: bool, lands: bool, rain: StringName, free: bool, seconds: float) -> void:
	if is_dry and depth <= OUT and not in_puddle and rain != &"falls": return
	update(depth, grounded, walking, seconds)
	puddle(in_puddle, lands, seconds)
	weather(rain, free, seconds)
	is_dry = not (_is_wet() or _rained or _stepped)


## Its feet get wet in puddles if it keeps walking in them, or `lands` in one from a jump.
func puddle(is_in: bool, lands: bool, seconds: float) -> void:
	if not is_in: _stepped = maxf(0.0, _stepped - seconds * PUDDLE_FORGETS)
	else: _stepped = PUDDLE_SOAKS if lands else minf(PUDDLE_SOAKS, _stepped + seconds)
	# Whoever is about to shake all of it off doesn't mind
	if not is_in or _stepped < PUDDLE_SOAKS or (_is_wet() and soaked != &"feet"): return
	if _time > 0.0: _way = _chance.call()
	soaked = &"feet"
	_time = 0.0
	_busy = 0.0


## Whoever was in the rain shakes it off once it's over, or under a roof, if it's `free` to. `rain` is none, falls or roof.
func weather(rain: StringName, free: bool, seconds: float) -> void:
	if rain == &"falls":
		_rained = minf(RAIN_SOAKS, _rained + seconds)
		_since = 0.0
		_way = _chance.call()
		_waits = RAIN_WAITS + _way * RAIN_WAITS_MORE
		return
	if not _rained: return
	_since += seconds
	if _rained < RAIN_SOAKS or _since > RAIN_DRIES: _rained = maxf(0.0, _rained - seconds)
	elif free and (not _is_wet() or soaked == &"feet") and (rain == &"roof" or _since > _waits):
		soaked = &"all"
		_rained = 0.0
		_busy = 0.0
		_time = RAIN_SKIPS if rain == &"roof" else 0.001


## At once, as in a fire.
func dry() -> void:
	_time = INF
	_rained = 0.0


func _is_wet() -> bool: return _time < FLUFFY[soaked]


## Whether it's out of the water, and not dry yet.
func is_dripping() -> bool: return _time > 0.0 and _is_wet()


## How hard it shakes itself, up to 1.
func shaking() -> float:
	# As good as always
	if not _is_wet(): return 0.0
	if soaked == &"feet": return maxf(_foot(0), _foot(1))
	return Poses.smooth(SHAKE[soaked], SHAKE[soaked] + 0.2, _time) * (1.0 - Poses.smooth(CALM[soaked] - 0.45, CALM[soaked], _time))


## How far up the first or the second foot is, up to 1.
func _foot(which: int) -> float:
	var time := _time - SHAKE[&"feet"] - which * FOOT
	return Poses.smooth(0.0, 0.22, time) * (1.0 - Poses.smooth(FOOT - 0.24, FOOT - 0.02, time))


## Eyes and mouth: not amused, then busy, and then as good as new. Empty for nothing special, as while its feet are busy walking.
func face() -> Array[StringName]:
	if not is_dripping() or _time < 0.01: return []
	if _time > CALM[soaked] - 0.1: return [&"happy", &"grin"]
	if soaked == &"feet": return [&"open", &"oh" if _time < SHAKE[soaked] else &"pout"]
	if shaking() > 0.1: return [&"squeezed", &"smile"]
	return [&"closed", &"oh"]


## Gets the water out of its fur. Changes the pose, and leaves the legs alone when it's `walking`.
func shake_off(pose: Joints, walking: bool) -> void:
	if soaked == &"all": _shake_all(pose, walking)
	elif soaked == &"belly": _shake_hips(pose, walking)
	elif not walking: _shake_feet(pose)


## One foot after the other, up in the air, with its weight on the other one.
func _shake_feet(pose: Joints) -> void:
	var left := _foot(0)
	var right := _foot(1)
	var up := left + right
	var rattle := sin(_time * 40.0) * 0.38
	# Behind it, or else ahead
	var kicks := _way < 0.5
	var way := 1.05 if kicks else -1.15
	pose.left_leg += (way + rattle - pose.left_leg) * left
	pose.right_leg += (way + rattle - pose.right_leg) * right
	pose.shift += (right - left) * 0.05
	pose.sway += (left - right) * 0.16
	pose.chest_sway -= (left - right) * 0.06
	pose.lean += (0.3 if kicks else -0.1) * up
	pose.chest_twist += sin(_time * 40.0 - 1.0) * 0.05 * up
	# Watching what it does, over its shoulder if need be
	pose.look_turn += ((left - right) * (0.75 if kicks else 0.3) - pose.look_turn) * up
	pose.look_nod += (0.2 - pose.look_nod) * up
	pose.left_arm += (1.05 + left * 0.25 - pose.left_arm) * up
	pose.right_arm += (1.05 + right * 0.25 - pose.right_arm) * up
	pose.tail_lift += 0.1 * up


## From the belly down: its hips swing from side to side, and everything above them stays where it is.
func _shake_hips(pose: Joints, walking: bool) -> void:
	var shake := SHAKE[&"belly"]
	var drips := 1.0 - Poses.smooth(READY[&"belly"], shake, _time)
	var strength := shaking()
	var swing := sin((_time - shake) * 27.0)
	var busy := maxf(drips, strength)
	pose.twist += swing * 0.38 * strength
	pose.chest_twist -= swing * 0.34 * strength
	pose.sway += sin((_time - shake) * 27.0 - 1.2) * 0.09 * strength
	pose.chest_sway -= sin((_time - shake) * 27.0 - 1.2) * 0.08 * strength
	pose.left_arm += (1.0 + strength * 0.2 - pose.left_arm) * busy
	pose.right_arm += (1.0 + strength * 0.2 - pose.right_arm) * busy
	pose.look_turn *= 1.0 - busy
	# Down at itself
	pose.look_nod += (0.22 * drips - pose.look_nod) * busy
	pose.tail_lift += strength * 0.14 - drips * 0.12
	if strength > 0.1: pose.tail_shake = 0.24 * strength
	if walking: return
	pose.lean += 0.16 * strength
	pose.chest_lean -= 0.1 * strength
	pose.squash += Poses.during(CALM[&"belly"] - 0.1, FLUFFY[&"belly"], _time) * 0.055 - strength * 0.03


## The head starts, and the turns run down through its chest and hips into the tail.
func _shake_all(pose: Joints, walking: bool) -> void:
	var shake := SHAKE[&"all"]
	var strength := shaking()
	var drips := 1.0 - Poses.smooth(READY[&"all"], shake, _time)
	var crouch := Poses.during(READY[&"all"], shake + 0.35, _time)
	# Only for those who stand there
	var is_special := not walking and _way < SPECIAL * 2.0
	var beat := (_time - shake) * 33.0
	# Sulking, with its arms held off its wet belly
	var arms := maxf(maxf(drips * 0.95, crouch * 0.6), strength * 1.15)
	var much := maxf(maxf(drips, crouch), strength)
	pose.left_arm += (arms - pose.left_arm) * much
	pose.right_arm += (arms - pose.right_arm) * much
	pose.nod += drips * 0.2 - crouch * 0.12
	pose.look_turn *= 1.0 - maxf(drips, strength)
	if is_special and _way < SPECIAL: _empty_ear(pose, strength)
	elif is_special: _twirl(pose, strength)
	else:
		pose.tilt += sin(beat) * 0.2 * strength
		# Everything further down turns a little later, and against what's above it
		pose.chest_twist += sin(beat - 0.6) * 0.42 * strength
		pose.twist += sin(beat - 1.5) * 0.3 * strength
		pose.chest_sway += sin(beat - 1.0) * 0.07 * strength
		pose.left_arm_swing += sin(beat - 1.2) * 0.45 * strength
		pose.right_arm_swing -= sin(beat - 1.2) * 0.45 * strength
	pose.tail_lift += strength * 0.12 - drips * 0.14
	if strength > 0.1: pose.tail_shake = 0.26 * strength
	pose.tail_puff = maxf(pose.tail_puff, Poses.smooth(CALM[&"all"] - 0.3, CALM[&"all"], _time) * 0.5)
	if walking: return
	pose.lean += crouch * 0.2 + strength * 0.14
	pose.squash -= crouch * 0.045 + strength * 0.02
	pose.leg_spread += crouch * 0.2
	# And up on its toes, all fluffy
	pose.squash += Poses.during(CALM[&"all"] - 0.1, FLUFFY[&"all"], _time) * 0.06


## Hopping on one foot, with that ear down and a paw against it.
func _empty_ear(pose: Joints, strength: float) -> void:
	var up := absf(sin((_time - SHAKE[&"all"]) * EAR_HOPS)) * Reactions.liveliness()
	pose.tilt += (0.36 + up * 0.1) * strength
	pose.sway += 0.1 * strength
	pose.shift += 0.03 * strength
	pose.hop += up * 0.09 * strength
	pose.squash += (up - 0.5) * 0.06 * strength
	pose.left_leg += (-0.75 - pose.left_leg) * strength
	pose.left_arm += (1.3 - pose.left_arm) * strength
	pose.right_head = strength
	pose.paw_height = Fidgets.EAR


## Around and around, with its arms out: the water can see where it goes.
func _twirl(pose: Joints, strength: float) -> void:
	var done := Poses.smooth(SHAKE[&"all"], CALM[&"all"], _time)
	# Whoever asked for less motion sees it sway instead
	if Reactions.is_calm: pose.twist += sin(done * TAU * TWIRLS) * Reactions.CALM
	else: pose.twist += done * TAU * TWIRLS if done < 1.0 else 0.0
	pose.hop += 0.03 * strength
	pose.left_arm += (1.5 - pose.left_arm) * strength
	pose.right_arm += (1.5 - pose.right_arm) * strength
	pose.chest_lean -= 0.08 * strength
