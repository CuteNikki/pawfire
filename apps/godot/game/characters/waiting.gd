class_name Waiting
extends RefCounted
## What someone does while they wait with something in their paws: for a fish to bite, for a marshmallow to brown, for somebody to throw
## a snowball at, or just with a rod or a lantern along. Each changes a pose, `time` seconds after it began, and none moves the paw that
## holds something. What the right paw does here is done with whichever is free.

## The set for each thing, standing and sitting. What it is comes from `Doing.waits`.
static var SETS: Dictionary[StringName, Array] = {
	&"idle lamp": [Fidgets._still, Fidgets._shifts, Fidgets._taps, _peers, _looks_round, _hip, _behind, Fidgets._scratches, Fidgets._looks_out, Fidgets._yawns, Fidgets._draws, Fidgets._hums, Fidgets._looks_at_tail, Fidgets._hops],
	&"idle rod": [Fidgets._still, Fidgets._shifts, _watches, _taps_foot, _toes, _gazes, _draws_with_foot, Fidgets._nods_off, _sways, _stretches_neck],
	&"idle stick": [Fidgets._still, Fidgets._shifts, _sniffs, _cannot_wait, _hip, _toes, _sways, Fidgets._scratches, _rubs_belly],
	&"idle ball": [Fidgets._still, _springs, _looks_round, _hip, _behind, _toes, Fidgets._looks_out, _plots],
	&"idle carry": [Fidgets._still, Fidgets._shifts, _hip, _behind, _looks_round, Fidgets._scratches, Fidgets._looks_out, Fidgets._draws, Fidgets._yawns, _sways, _gazes],
	&"sit rod": [Fidgets._sits, _swings_feet, _watches_seated, _gazes_seated, Fidgets._nods_off_seated, _wiggles_feet, _sways_seated, _stretches_neck_seated],
	&"sit stick": [Fidgets._sits, _swings_feet, _sniffs_seated, _wiggles_feet, _sways_seated, _rubs_belly_seated, Fidgets._scratches_seated],
	&"sit ball": [Fidgets._sits, _swings_feet, _looks_round_seated, _sways_seated, Fidgets._scratches_seated, _plots_seated],
	&"sit carry": [Fidgets._sits, _swings_feet, _looks_round_seated, _gazes_seated, _wiggles_feet, Fidgets._scratches_seated, Fidgets._rubs_eye_seated, _sways_seated],
	&"sit lamp": [Fidgets._sits, _swings_feet, _looks_round_seated, _gazes_seated, _wiggles_feet, Fidgets._scratches_seated, Fidgets._yawns_seated, _sways_seated],
}
## The names of those, by what it is.
const STANDING: Dictionary[StringName, StringName] = {&"lamp": &"idle lamp", &"rod": &"idle rod", &"stick": &"idle stick", &"ball": &"idle ball", &"carry": &"idle carry"}
const SITTING: Dictionary[StringName, StringName] = {&"lamp": &"sit lamp", &"rod": &"sit rod", &"stick": &"sit stick", &"ball": &"sit ball", &"carry": &"sit carry"}

## The faces that go with some of them, as in `Fidgets.FACES`.
static var FACES: Dictionary[StringName, Array] = {
	&"_peers": [_beat(&"open", &"pout", 1.2), _beat(&"open", &"oh", 1.2), _beat(&"open", &"smile", 1.4)],
	&"_looks_round": [_beat(&"open", &"smile", 1.8), _beat(&"open", &"oh", 1.0), _beat(&"open", &"smile", 1.2)],
	&"_watches": [_beat(&"open", &"pout", 1.8), _beat(&"open", &"oh", 1.0), _beat(&"open", &"smile", 1.2)],
	&"_gazes": [_beat(&"up", &"smile", 1.8), _beat(&"cozy", &"smile", 2.0)],
	&"_taps_foot": [_beat(&"open", &"pout", 2.0), _beat(&"up", &"pout", 1.4)],
	&"_stretches_neck": [_beat(&"closed", &"smile", 2.8)],
	&"_sniffs": [_beat(&"open", &"smile", 0.6), _beat(&"closed", &"smile", 1.4), _beat(&"stars", &"blep", 1.6)],
	&"_cannot_wait": [_beat(&"stars", &"grin", 2.6)],
	&"_rubs_belly": [_beat(&"happy", &"blep", 1.8), _beat(&"cozy", &"smile", 1.6)],
	&"_springs": [_beat(&"open", &"grin", 3.0)],
	&"_plots": [_beat(&"left", &"grin", 1.2), _beat(&"right", &"grin", 1.2), _beat(&"squeezed", &"laugh", 1.2)],
	&"_sways": [_beat(&"cozy", &"smile", 2.2), _beat(&"happy", &"smile", 1.4)],
	&"_wiggles_feet": [_beat(&"open", &"smile", 1.8), _beat(&"happy", &"grin", 1.6)],
}


static func _beat(eyes: StringName, mouth: StringName, seconds: float) -> Expressions.Beat: return Expressions.Beat.new(eyes, mouth, seconds)


# --- With a paw that's free

static func _hip(pose: Joints, time: float, _effort: float) -> void:
	Arms.right(pose, Arms.HIP)
	Fidgets.rests_leg(pose, false, 1.0)
	pose.right_elbow += sin(time * 1.1 - 0.9) * 0.05
	pose.shift = 0.025
	pose.sway = 0.05
	pose.chest_sway = -0.08
	pose.tilt = sin(time * 1.1) * 0.07


static func _behind(pose: Joints, time: float, _effort: float) -> void:
	Arms.right(pose, Arms.BEHIND)
	_toes(pose, time, 0.0)


# Into the dark, first this way and then that way, a bit ducked
static func _peers(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 3.8, time, 0.4)
	var way := Poses.smooth(0.3, 0.9, time) - 2.0 * Poses.smooth(1.8, 2.6, time)
	pose.chest_lean = much * 0.14
	pose.squash = much * -0.04
	pose.nod = much * -0.08
	pose.chest_twist = much * way * 0.22
	pose.look_turn = much * way * 0.45
	pose.right_leg = much * 0.16
	pose.right_arm = 0.45 + much * 0.35
	pose.right_elbow = much * 0.9


# Good things take time, but a belly knows no time
static func _rubs_belly(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 3.2, time, 0.4)
	Arms.right(pose, Arms.BELLY, much)
	pose.right_arm += much * sin(time * 7.0) * 0.1
	pose.right_elbow_way += much * cos(time * 7.0) * 0.2
	pose.tilt = much * -0.08
	pose.nod = much * 0.06


# --- With only the rest of it

# Weight from side to side, and the head along
static func _sways(pose: Joints, time: float, _effort: float) -> void:
	var beat := sin(time * 1.9)
	pose.sway = beat * 0.05
	pose.shift = beat * 0.028
	pose.tilt = beat * 0.12
	Fidgets.rests_leg(pose, beat < 0.0, absf(beat))


# From its heels up onto its toes
static func _toes(pose: Joints, time: float, _effort: float) -> void:
	var rock := sin(time * 2.3)
	pose.lean = rock * 0.05
	pose.chest_lean = rock * -0.05
	Fidgets.rock_feet(pose, rock)
	pose.tail_wag = sin(time * 3.0) * 0.3


static func _taps_foot(pose: Joints, time: float, _effort: float) -> void:
	var taps := Poses.held(0.2, 2.2, time, 0.2) + Poses.held(2.9, 4.4, time, 0.2)
	Fidgets.taps_toes(pose, false, maxf(0.0, sin(time * 10.0)) * taps)
	pose.right_leg_turn = 0.2
	pose.shift = 0.025
	pose.sway = 0.04
	pose.tilt = 0.1


static func _draws_with_foot(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.2, 3.6, time, 0.4)
	pose.right_leg = much * (-0.32 + sin(time * 3.2) * 0.22)
	pose.leg_spread = much * (0.12 + cos(time * 3.2) * 0.12)
	pose.shift = much * 0.03
	pose.sway = much * 0.04
	pose.look_nod = much * 0.22
	pose.look_turn = much * -0.16


# Is it moving?
static func _watches(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 3.4, time, 0.5)
	pose.lean = much * 0.06
	pose.head_ahead = much * 0.03
	pose.look_nod = much * 0.1
	pose.tilt = much * sin(time * 1.8) * 0.14
	Fidgets.rests_leg(pose, true, much)


static func _gazes(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.2, 3.8, time, 0.6)
	pose.nod = up * -0.22
	pose.look_turn = sin(time * 1.1) * 0.25 * up
	pose.tilt = up * 0.08
	pose.shift = up * 0.02
	pose.sway = up * 0.03
	Fidgets.rests_leg(pose, false, up)


static func _looks_round(pose: Joints, time: float, _effort: float) -> void:
	var way := Poses.held(0.2, 1.8, time, 0.5) - Poses.held(2.0, 3.8, time, 0.5)
	pose.look_turn = way * 0.6
	pose.twist = way * 0.1
	pose.shift = way * 0.02
	pose.nod = absf(way) * -0.05


# Stiff from all that waiting: the head to one shoulder, and to the other
static func _stretches_neck(pose: Joints, time: float, _effort: float) -> void:
	var way := Poses.held(0.2, 1.5, time, 0.5) - Poses.held(1.6, 3.0, time, 0.5)
	pose.tilt = way * 0.24
	pose.squash = absf(way) * 0.025
	pose.nod = Poses.during(3.0, 3.8, time) * -0.1


# --- With something to eat over the fire

static func _sniffs(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.2, 3.2, time, 0.4)
	pose.lean = much * 0.05
	pose.head_ahead = much * 0.035
	pose.nod = much * -0.12 + sin(time * 14.0) * 0.02 * Poses.held(0.7, 1.9, time, 0.2)
	pose.tilt = much * 0.06


static func _cannot_wait(pose: Joints, time: float, _effort: float) -> void:
	var much := Poses.held(0.1, 2.7, time, 0.3)
	var step := sin(time * 8.0) * much
	pose.left_leg = maxf(0.0, step) * -0.3
	pose.right_leg = maxf(0.0, -step) * -0.3
	pose.shift = step * 0.012
	pose.hop = absf(step) * 0.012 * Reactions.liveliness()
	pose.tilt = sin(time * 4.0) * 0.06 * much
	pose.tail_wag = sin(time * 9.0) * 0.4 * much


# --- With a snowball

# Ready to get away, or after somebody
static func _springs(pose: Joints, time: float, _effort: float) -> void:
	var beat := sin(time * 5.0)
	pose.squash = -0.03 - absf(beat) * 0.02
	pose.lean = 0.05
	pose.shift = beat * 0.025
	pose.sway = beat * 0.03
	pose.leg_spread = 0.12
	pose.look_turn = sin(time * 1.6) * 0.3
	pose.right_arm = 0.7
	pose.right_elbow = 0.8
	pose.tail_wag = sin(time * 5.0) * 0.3


# Whom could it hit? With a paw over the grin
static func _plots(pose: Joints, time: float, _effort: float) -> void:
	var up := Poses.held(0.1, 3.4, time, 0.4)
	Fidgets.touch_head(pose, 0.0, up, Fidgets.MOUTH)
	var giggles := sin(time * 16.0) * Poses.held(2.2, 3.4, time, 0.2) * Reactions.liveliness()
	pose.squash = up * -0.03 + giggles * 0.01
	pose.nod = up * 0.06 + giggles * 0.02
	pose.chest_lean = up * 0.06


# --- Sitting

static func _swings_feet(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	pose.left_leg += sin(time * 3.6) * 0.14 - 0.16
	pose.right_leg -= sin(time * 3.6) * 0.14 + 0.16
	pose.tilt = sin(time * 1.8) * 0.06


static func _wiggles_feet(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	var much := Poses.held(0.2, 3.4, time, 0.3)
	pose.leg_spread = 0.3 + sin(time * 6.0) * 0.18 * much
	pose.look_nod = much * 0.16


static func _sways_seated(pose: Joints, time: float, _effort: float) -> void:
	Poses.sit(pose, time, 0.0)
	var beat := sin(time * 1.9)
	pose.sway = beat * 0.04
	pose.tilt = beat * 0.13


static func _watches_seated(pose: Joints, time: float, _effort: float) -> void: _seat(_watches, pose, time)
static func _gazes_seated(pose: Joints, time: float, _effort: float) -> void: _seat(_gazes, pose, time)
static func _looks_round_seated(pose: Joints, time: float, _effort: float) -> void: _seat(_looks_round, pose, time)
static func _stretches_neck_seated(pose: Joints, time: float, _effort: float) -> void: _seat(_stretches_neck, pose, time)
static func _sniffs_seated(pose: Joints, time: float, _effort: float) -> void: _seat(_sniffs, pose, time)
static func _rubs_belly_seated(pose: Joints, time: float, _effort: float) -> void: _seat(_rubs_belly, pose, time)
static func _plots_seated(pose: Joints, time: float, _effort: float) -> void: _seat(_plots, pose, time)


static func _seat(way: Callable, pose: Joints, time: float) -> void:
	way.call(pose, time, 0.0)
	Fidgets._seat(pose, time)
