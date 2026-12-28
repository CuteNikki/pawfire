class_name Tail
extends RefCounted
## A tail in four parts that hang together like springs, each trailing behind the one before.

const PARTS := 4
## How much of a curl, a wag and a flick each part does. All four of them are worked on at once, as one of these.
const CURL := Vector4(0.0, 0.3, 0.8, 1.2)
const WAG := Vector4(0.3, 0.5, 0.7, 0.9)
const FLICK := Vector4(0.0, 0.1, 0.6, 1.0)
## How firmly each part follows the one before. The tip is the loosest.
const FIRMNESS := Vector4(260.0, 190.0, 140.0, 105.0)
## How fast it shakes, in radians a second, and how much later each part does.
const SHAKE_SPEED := 29.0
const SHAKE_DELAY := 0.7
## Below 1 it swings past where it should be, and back.
const DAMPING := 0.42
## And in the water, where it's more than that: it only gets there slowly.
const HELD_BACK := 1.7
## How far turning and jumping bend each part, and the most they do.
const TURN_BEND := 0.035
const RISE_BEND := 0.06
const MOST_TURNING := 8.0
const MOST_RISING := 6.0
## How far a wind of 8 m/s pushes each part aside, or down and up when it comes from ahead or behind, how much it sways in it, how
## fast in radians a second, and how much later each part does, as the cosine and the sine of that.
const BLOWN := Vector4(0.1, 0.18, 0.26, 0.34)
const SWAY := 0.3
const SWAY_SPEED := 5.2
const SWAY_DELAY := 0.8
const SWAY_COS := Vector4(1.0, cos(SWAY_DELAY), cos(2.0 * SWAY_DELAY), cos(3.0 * SWAY_DELAY))
const SWAY_SIN := Vector4(0.0, sin(SWAY_DELAY), sin(2.0 * SWAY_DELAY), sin(3.0 * SWAY_DELAY))
const MOST_BREEZE := 1.6
## How much of all that a short tail does.
const SHORT_SHARE := 0.4
## How steeply each part goes up at most to get out below a swim ring and up behind it, in radians: if that's as
## low as it gets, and as high.
const UNDER_LOW: Array[float] = [-0.6, 0.0, 0.75, 1.5]
const UNDER_HIGH: Array[float] = [-0.3, 0.25, 1.0, 1.55]
## The most each part turns to a side there, or all four would lead back into it.
const UNDER_ASIDE := 0.3
## Longer steps would make the springs overshoot more and more.
const LONGEST_STEP := 1.0 / 60.0

## A short one is a single piece, and moves less.
var short := false
## How each part is turned, and how big the first one is.
var turns: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]
var size := Vector3.ONE
## The wind as the animal feels it: x to its left and y ahead, where 1 is about 8 m/s.
var breeze := Vector2.ZERO
## What the swaying in it goes by, in seconds: the same for everyone who sees this tail.
var clock := 0.0
## Whether a swim ring is above it, and how high that is, from 0 to 1.
var has_ring := false
var ring_up := 0.0
## How much the water holds it back, from 0 to 1.
var held_back := 0.0

var _time := 0.0
## How steeply each part goes up while the cat just stands there.
var _steepness := Vector4.ZERO
## How much flatter than the one before it each part is, how steep it is as a sine, and the square root of how firm.
var _flatter := Vector4.ZERO
var _upright := Vector4.ZERO
var _stiffness := Vector4.ZERO
## How far each part is bent and to its side, and how fast it goes there.
var _bent := Vector4.ZERO
var _aside := Vector4.ZERO
var _bending := Vector4.ZERO
var _swinging := Vector4.ZERO


## `line` are the spots from the root to the tip.
func _init(line: Array) -> void:
	for i in PARTS:
		_steepness[i] = atan2(line[i + 1][1] - line[i][1], line[i][2] - line[i + 1][2])
		_flatter[i] = (_steepness[i - 1] if i else 0.0) - _steepness[i]
		_upright[i] = sin(_steepness[i])
		_stiffness[i] = sqrt(FIRMNESS[i])


## `turning_` is in radians a second and `rising_` in m/s.
func update(pose: Joints, turning_: float, rising_: float, seconds: float) -> void:
	# Whoever lies down has the ground right there, so nothing swings about
	var free := 1.0 - pose.rest
	var turning := clampf(turning_, -MOST_TURNING, MOST_TURNING) * TURN_BEND * free
	var rising := clampf(rising_, -MOST_RISING, MOST_RISING) * RISE_BEND * free
	var damping := lerpf(DAMPING + (1.0 - DAMPING) * pose.rest, HELD_BACK, held_back)
	_time += seconds
	var steps := maxi(1, ceili(seconds / LONGEST_STEP))
	var step := seconds / steps
	var lift := pose.tail_lift - rising
	var aside := pose.tail_swing - turning
	var up := Vector4(lift, lift, lift, lift) + pose.tail_curl * CURL
	var out := Vector4(aside, aside, aside, aside) + pose.tail_wag * WAG + pose.tail_tip * FLICK
	if pose.tail_flat: up += pose.tail_flat * _flatter
	if breeze and held_back < 1.0:
		var blown := breeze.limit_length(MOST_BREEZE) * free * (1.0 - held_back)
		var sways := clock * SWAY_SPEED
		var pushed := BLOWN * (Vector4.ONE + SWAY * (sin(sways) * SWAY_COS - cos(sways) * SWAY_SIN))
		up += blown.y * pushed * _upright
		out -= blown.x * pushed
	if short:
		up *= SHORT_SHARE
		out *= SHORT_SHARE
	var slowing := 2.0 * damping * _stiffness
	for n in steps:
		_bending += ((up - _bent) * FIRMNESS - _bending * slowing) * step
		_bent += _bending * step
		_swinging += ((out - _aside) * FIRMNESS - _swinging * slowing) * step
		_aside += _swinging * step
	var bents := _bent
	var asides := _aside
	if has_ring:
		asides = asides.clampf(-UNDER_ASIDE, UNDER_ASIDE)
		# How far up all parts before this one are bent already
		var risen := 0.0
		for i in PARTS:
			bents[i] = minf(bents[i], lerpf(UNDER_LOW[i], UNDER_HIGH[i], ring_up) - _steepness[i] - risen)
			risen += bents[i]
	var slopes := _steepness + bents
	var shakes := pose.tail_shake
	var rolls := pose.tail_roll
	for i in PARTS:
		# To the side of wherever the part points, or the upright ones would only turn around themselves
		var slope := slopes[i]
		var side := asides[i]
		if shakes: side += sin(_time * SHAKE_SPEED - i * SHAKE_DELAY) * shakes
		var turned := Quaternion(Vector3(0.0, cos(slope), sin(slope)), side) * Quaternion(Vector3.RIGHT, bents[i])
		if rolls: turned *= Quaternion(Vector3.BACK, rolls * WAG[i])
		turns[i] = turned
	# Fluffed up to the sides rather than longer
	size = Vector3(1.0 + pose.tail_puff * 0.7, 1.0 + pose.tail_puff * 0.25, 1.0 + pose.tail_puff * 0.25)
