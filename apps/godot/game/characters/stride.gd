class_name Stride
extends RefCounted
## What feet do while someone gets along: each lands on its heel, stays where it is on the ground while the body goes over it, rolls onto
## its toes and is lifted ahead. How long it's down comes from how fast they are, so no foot slides. The body falls and is caught in between.

## How quickly the steps go: so many radians a second for someone who stands, and more for each m/s.
const PACE := 5.0
const PACE_MORE := 1.7
## A foot is down for this much of a whole round at most, however slow it goes.
const MOST_DOWN := 0.62
## Below this much of a round in the air there's no real jump from foot to foot, but a body that goes up and down over them, by so far.
const HARDLY_AIR := 0.12
const VAULT := 0.014
## Knees are never quite straight, by so many metres, and give by this much at most.
const SOFT := 0.014
const MOST_DIP := 0.03
## A foot that leaves the ground goes on a little to the back, and one that comes down is on its way back already, in metres a round.
const GOES_ON := 0.16
const COMES_BACK := 0.22
## When a foot is flat after it landed, and when its heel comes up, as a share of how long it's down.
const FLAT_FROM := 0.3
const HEEL_UP_FROM := 0.45
## A leg that's so far behind, in radians, can bend as far as it likes at its knee and ankle, and one that's so far ahead only this much, or
## its fur would be in a sharp fold.
const BENDS_BEHIND := 0.25
const BENDS_AHEAD := -0.15
const BENDS := Vector2(1.6, 0.36)
## From when on a foot in the air gets ready for the ground, as a share of how long it's up.
const READY_FROM := 0.6
## How much flatter a body is over the foot that's on the ground, for each metre that it jumps, and at most, and how much of that it's taller in the air.
const GIVES := 0.36
const GIVES_MOST := 0.03
const STRETCHES := 0.3
## How much of its jump a foot in the air goes along with.
const GOES_ALONG := 0.85

## How far ahead of its hip a foot lands, and how far behind it leaves the ground, in metres.
var front: float
var back: float
## How far its toes are up when it lands, and its heel when it leaves, in radians.
var lands: float
var pushes: float
## How high it's lifted in between, in metres, and how far its knee folds.
var lifts: float
var folds: float
## How high the body jumps from one foot to the other, in metres.
var hops: float
## How far it slows down and speeds up again with each step, in metres.
var surges: float
## How many rounds it does for one of the usual ones.
var rate: float
## How much later the right foot does all of that than the left one, in rounds: a half for steps, and nothing for jumps with both.
var later: float
## How far its heels stay up, in radians.
var toes := 0.0


func _init(front_: float, back_: float, lands_: float, pushes_: float, lifts_: float, folds_: float, hops_: float, surges_ := 0.02, rate_ := 1.0, later_ := 0.5) -> void:
	front = front_
	back = back_
	lands = lands_
	pushes = pushes_
	lifts = lifts_
	folds = folds_
	hops = hops_
	surges = surges_
	rate = rate_
	later = later_


func on_toes(far: float) -> Stride:
	toes = far
	return self


## How far a leg that's so far back can bend at its knee and ankle together, in radians.
static func most_bent(back_by: float) -> float: return lerpf(BENDS.x, BENDS.y, smoothstep(BENDS_BEHIND, BENDS_AHEAD, back_by))


## How many radians of steps someone does in a second at a speed in m/s.
static func pace(speed: float) -> float: return PACE + speed * PACE_MORE


## How much of a round a foot is on the ground.
func down(speed: float) -> float:
	var ahead := _ahead(speed)
	# The body is slower meanwhile, which gives it longer
	var much := (front + back + 2.0 * surges * sin(minf((front + back) / ahead * TAU, PI / 2.0))) / ahead
	return minf(much, MOST_DOWN if later == 0.5 else 0.5)


# How far it gets in a whole round, in metres
func _ahead(speed: float) -> float: return maxf(speed, 0.01) * TAU / (pace(speed) * rate)


## Changes the pose: both legs, and how high up and how far ahead the body is. `stride` is in radians, where the left foot is right below
## its hip at 0. `more` makes all of it larger, or smaller. Returns how far the body is up in the air, from 0 to 1.
func go(pose: Joints, stride: float, speed: float, more := 1.0) -> float:
	var round_ := stride * rate / TAU
	var is_down := down(speed)
	var steps := 2.0 if later == 0.5 else 1.0
	# Of what's between two landings: how much of it is on the ground, and where in that it is
	var ground := is_down * steps if steps == 2.0 else minf(is_down + later, 0.9)
	var at := fposmod((round_ - (0.0 if steps == 2.0 else later / 2.0)) * steps + ground / 2.0, 1.0)
	var air := smoothstep(0.0, HARDLY_AIR, 1.0 - ground)
	var high := 0.0
	pose.rise -= SOFT
	if at < ground:
		var falls := 4.0 * hops * more / maxf(1.0 - ground, HARDLY_AIR)
		pose.rise -= minf(falls * ground / PI, MOST_DIP) * sin(at / ground * PI) * air
	else:
		var part := (at - ground) / (1.0 - ground)
		high = 4.0 * part * (1.0 - part) * air
	pose.hop = high * hops * more + VAULT * (0.5 + 0.5 * cos(at * TAU - ground * PI)) * (1.0 - air)
	# It takes a body a moment to give, and that's as long after the landing
	var soon := fposmod(at + pace(speed) * rate * steps / TAU * Springy.LATE, 1.0)
	var weighs := minf(hops * more * GIVES, GIVES_MOST)
	if soon < ground: pose.squash -= sin(soon / ground * PI) * weighs
	else: pose.squash += sin((soon - ground) / (1.0 - ground) * PI) * weighs * STRETCHES
	var surge := -sin((at - ground / 2.0) * TAU) * surges
	pose.surge = surge
	var ahead := _ahead(speed)
	_foot(pose, true, fposmod(round_ + is_down / 2.0, 1.0), is_down, ahead, surge, more)
	_foot(pose, false, fposmod(round_ - later + is_down / 2.0, 1.0), is_down, ahead, surge, more)
	return high


# One foot, `part` of a round after it landed, while the body gets `ahead` by so many metres in each
func _foot(pose: Joints, is_left: bool, part: float, is_down: float, ahead: float, surge: float, more: float) -> void:
	var middle := (front - back) / 2.0 * minf(1.0, ahead * is_down / (front + back))
	var far := ahead * is_down / 2.0
	var z: float
	var up := 0.0
	var tip: float
	var knee := 0.0
	if part < is_down:
		var goes := part / is_down
		z = middle + far - ahead * part
		tip = lands * (1.0 - smoothstep(0.0, FLAT_FROM, goes)) - pushes * smoothstep(HEEL_UP_FROM, 1.0, goes)
	else:
		var goes := (part - is_down) / (1.0 - is_down)
		var left := 1.0 - goes
		# From where it left to where it lands, with some speed at both ends
		z = middle + far * (goes * goes * (3.0 - 2.0 * goes) * 2.0 - 1.0) - GOES_ON * goes * left * left + COMES_BACK * goes * goes * left
		tip = lerpf(-pushes, lands, smoothstep(0.1, 0.85, goes))
		var lift := sin(pow(goes, 0.8) * PI)
		up = lifts * more * lift + pose.hop * GOES_ALONG
		knee = folds * sin(pow(goes, 0.7) * PI)
	z -= surge
	up -= pose.hop + pose.rise
	var placed := LegJoints.standing(z, up, tip - toes)
	if part >= is_down:
		var bends := most_bent(placed.x)
		# The ground will have it bent as far as it lands, which it gets to before that. Those who skip are too quick for it, with half as many steps.
		if rate > 0.5: bends = maxf(bends, lerpf(bends, -placed.y, smoothstep(READY_FROM, 1.0, (part - is_down) / (1.0 - is_down))))
		if placed.y < -bends: placed = LegJoints.standing(z, up, -bends - placed.x)
		knee = minf(knee, placed.y + bends)
	if is_left:
		pose.left_down = part < is_down
		pose.left_leg = placed.x
		pose.left_toes = placed.y
		pose.left_lift = placed.z + pose.rise
		pose.left_knee = knee
	else:
		pose.right_down = part < is_down
		pose.right_leg = placed.x
		pose.right_toes = placed.y
		pose.right_lift = placed.z + pose.rise
		pose.right_knee = knee
