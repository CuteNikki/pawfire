class_name Joints
extends RefCounted
## Everything that moves, as one set of numbers, so any pose can blend into any other.

var hop := 0.0
## Of the hips, from here on, and how far they are to the left of the feet, in metres.
var lean := 0.0
var sway := 0.0
var twist := 0.0
var shift := 0.0
## How far the whole cat is ahead of where it would be at an even speed, in metres.
var surge := 0.0
## Of the chest against the hips. The head and the arms go along.
var chest_lean := 0.0
var chest_sway := 0.0
var chest_twist := 0.0
var squash := 0.0
var nod := 0.0
var tilt := 0.0
var left_arm := 0.45
var right_arm := 0.45
var left_arm_swing := 0.0
var right_arm_swing := 0.0
## How far the lower part of an arm is folded at its elbow, in radians: 0 for a straight arm, whose upper part always goes where the
## numbers above say. And which way it folds, while it hangs down: ahead at 0, out to its own side at a quarter turn, which is up for
## an arm that's held out, and in at a quarter turn back.
var left_elbow := 0.0
var right_elbow := 0.0
var left_elbow_way := 0.0
var right_elbow_way := 0.0
## An arm turned around its own length, inwards: a palm faces ahead at 0 while it hangs down, or up where it's held out ahead, and the
## other way at 1, as for a paw that's put on something.
var left_palm := 0.0
var right_palm := 0.0
## 1 for a paw that goes to the spot the cat reaches for, whatever its arm does otherwise.
var left_reach := 0.0
var right_reach := 0.0
## How much longer both arms get, to fit around someone. 1 for twice as long.
var stretch := 0.0
## The same, but only for an arm that's up, to get past such a big head.
var raised_stretch := 0.0
## How far beside and above that spot, in metres.
var reach_side := 0.0
var reach_up := 0.0
## 1 for a paw on its own head, and how high up there it is: 0 at its mouth, and 1 on top.
var left_head := 0.0
var right_head := 0.0
var paw_height := 0.0
## How far back a leg swings, in radians, and how far out both are: that turns the toes of one that hangs down.
var left_leg := 0.0
var right_leg := 0.0
var leg_spread := 0.0
## How far a leg goes out to its own side, or in front of the other one below 0: up to 0.35 its sole stays on the ground, and more lifts it.
var left_leg_out := 0.0
var right_leg_out := 0.0
## A leg turned around its own length: toes out, or in below 0.
var left_leg_turn := 0.0
var right_leg_turn := 0.0
## How far the lower part of a leg folds back at its knee.
var left_knee := 0.0
var right_knee := 0.0
## A foot that's tipped by itself: up on its heel, or below 0 on its toes.
var left_toes := 0.0
var right_toes := 0.0
## How far a foot is drawn straight up, in metres.
var left_lift := 0.0
var right_lift := 0.0
## How far the body is above where it stands, in metres, while its feet stay on the ground: below 0 for bent knees.
var rise := 0.0
## 1 for legs that hang over an edge.
var dangle := 0.0
## Every part of the tail further up than the one before, or to the left.
var tail_lift := 0.0
var tail_wag := 0.0
## Around its root instead of to the side, for lying down.
var tail_roll := 0.0
## The tip ahead, over the back, or below 0 away from it.
var tail_curl := 0.0
## All of it around to one side, and only the tip.
var tail_swing := 0.0
var tail_tip := 0.0
## 1 for straight out behind instead of curved up.
var tail_flat := 0.0
## How far it shakes from side to side, too fast for anything but a tail.
var tail_shake := 0.0
## 1 for all its fur on end.
var tail_puff := 0.0
## How far the head is off the middle of the shoulders, to the left, in metres.
var head_shift := 0.0
## The same, to the front.
var head_ahead := 0.0
## How far the head presses into what it lies on, in metres.
var head_sink := 0.0
## The head turned to its left, for shaking it.
var head_turn := 0.0
var look_turn := 0.0
var look_tilt := 0.0
var look_nod := 0.0
## Around its own length, for lying on something else than the belly.
var roll := 0.0
## 1 to press the bell against the neck, where there's no room for it to hang.
var bell_tuck := 0.0
## 1 for legs that go along with the hips in the air, instead of standing on the ground.
var loose := 0.0
## 1 to rest on whatever part of it is lowest, 0 to stand on its feet.
var rest := 0.0
## Whether a foot is on the ground, for those who take steps. That has nothing in between, so it stays out of blending.
var left_down := true
var right_down := true


## Everything as it is in a new one, which takes half as long as a copy of one.
func reset() -> Joints:
	hop = 0.0
	lean = 0.0
	sway = 0.0
	twist = 0.0
	shift = 0.0
	surge = 0.0
	chest_lean = 0.0
	chest_sway = 0.0
	chest_twist = 0.0
	squash = 0.0
	nod = 0.0
	tilt = 0.0
	left_arm = 0.45
	right_arm = 0.45
	left_arm_swing = 0.0
	right_arm_swing = 0.0
	left_elbow = 0.0
	right_elbow = 0.0
	left_elbow_way = 0.0
	right_elbow_way = 0.0
	left_palm = 0.0
	right_palm = 0.0
	left_reach = 0.0
	right_reach = 0.0
	stretch = 0.0
	raised_stretch = 0.0
	reach_side = 0.0
	reach_up = 0.0
	left_head = 0.0
	right_head = 0.0
	paw_height = 0.0
	left_leg = 0.0
	right_leg = 0.0
	leg_spread = 0.0
	left_leg_out = 0.0
	right_leg_out = 0.0
	left_leg_turn = 0.0
	right_leg_turn = 0.0
	left_knee = 0.0
	right_knee = 0.0
	left_toes = 0.0
	right_toes = 0.0
	left_lift = 0.0
	right_lift = 0.0
	rise = 0.0
	dangle = 0.0
	tail_lift = 0.0
	tail_wag = 0.0
	tail_roll = 0.0
	tail_curl = 0.0
	tail_swing = 0.0
	tail_tip = 0.0
	tail_flat = 0.0
	tail_shake = 0.0
	tail_puff = 0.0
	head_shift = 0.0
	head_ahead = 0.0
	head_sink = 0.0
	head_turn = 0.0
	look_turn = 0.0
	look_tilt = 0.0
	look_nod = 0.0
	roll = 0.0
	bell_tuck = 0.0
	loose = 0.0
	rest = 0.0
	left_down = true
	right_down = true
	return self


func copy(from: Joints) -> Joints:
	hop = from.hop
	lean = from.lean
	sway = from.sway
	twist = from.twist
	shift = from.shift
	surge = from.surge
	chest_lean = from.chest_lean
	chest_sway = from.chest_sway
	chest_twist = from.chest_twist
	squash = from.squash
	nod = from.nod
	tilt = from.tilt
	left_arm = from.left_arm
	right_arm = from.right_arm
	left_arm_swing = from.left_arm_swing
	right_arm_swing = from.right_arm_swing
	left_elbow = from.left_elbow
	right_elbow = from.right_elbow
	left_elbow_way = from.left_elbow_way
	right_elbow_way = from.right_elbow_way
	left_palm = from.left_palm
	right_palm = from.right_palm
	left_reach = from.left_reach
	right_reach = from.right_reach
	stretch = from.stretch
	raised_stretch = from.raised_stretch
	reach_side = from.reach_side
	reach_up = from.reach_up
	left_head = from.left_head
	right_head = from.right_head
	paw_height = from.paw_height
	left_leg = from.left_leg
	right_leg = from.right_leg
	leg_spread = from.leg_spread
	left_leg_out = from.left_leg_out
	right_leg_out = from.right_leg_out
	left_leg_turn = from.left_leg_turn
	right_leg_turn = from.right_leg_turn
	left_knee = from.left_knee
	right_knee = from.right_knee
	left_toes = from.left_toes
	right_toes = from.right_toes
	left_lift = from.left_lift
	right_lift = from.right_lift
	rise = from.rise
	dangle = from.dangle
	tail_lift = from.tail_lift
	tail_wag = from.tail_wag
	tail_roll = from.tail_roll
	tail_curl = from.tail_curl
	tail_swing = from.tail_swing
	tail_tip = from.tail_tip
	tail_flat = from.tail_flat
	tail_shake = from.tail_shake
	tail_puff = from.tail_puff
	head_shift = from.head_shift
	head_ahead = from.head_ahead
	head_sink = from.head_sink
	head_turn = from.head_turn
	look_turn = from.look_turn
	look_tilt = from.look_tilt
	look_nod = from.look_nod
	roll = from.roll
	bell_tuck = from.bell_tuck
	loose = from.loose
	rest = from.rest
	return self


## Only what comes after the rest of the body in `Poses.perform`, which needs this several times for everyone who does something.
func copy_followers(from: Joints) -> Joints:
	chest_lean = from.chest_lean
	chest_sway = from.chest_sway
	chest_twist = from.chest_twist
	left_arm = from.left_arm
	right_arm = from.right_arm
	nod = from.nod
	tilt = from.tilt
	head_turn = from.head_turn
	left_arm_swing = from.left_arm_swing
	right_arm_swing = from.right_arm_swing
	left_elbow = from.left_elbow
	right_elbow = from.right_elbow
	left_elbow_way = from.left_elbow_way
	right_elbow_way = from.right_elbow_way
	left_palm = from.left_palm
	right_palm = from.right_palm
	tail_wag = from.tail_wag
	tail_lift = from.tail_lift
	tail_swing = from.tail_swing
	return self


## What legs do in steps, and the body over them, for whoever has to be exact about that. How far one is from another.
func legs_between(from: Joints, to: Joints) -> void:
	hop = to.hop - from.hop
	surge = to.surge - from.surge
	rise = to.rise - from.rise
	left_leg = to.left_leg - from.left_leg
	right_leg = to.right_leg - from.right_leg
	leg_spread = to.leg_spread - from.leg_spread
	left_leg_out = to.left_leg_out - from.left_leg_out
	right_leg_out = to.right_leg_out - from.right_leg_out
	left_leg_turn = to.left_leg_turn - from.left_leg_turn
	right_leg_turn = to.right_leg_turn - from.right_leg_turn
	left_knee = to.left_knee - from.left_knee
	right_knee = to.right_knee - from.right_knee
	left_toes = to.left_toes - from.left_toes
	right_toes = to.right_toes - from.right_toes
	left_lift = to.left_lift - from.left_lift
	right_lift = to.right_lift - from.right_lift


## All of that as another one has it, but so far off.
func legs_beside(to: Joints, off: Joints) -> void:
	hop = to.hop + off.hop
	surge = to.surge + off.surge
	rise = to.rise + off.rise
	left_leg = to.left_leg + off.left_leg
	right_leg = to.right_leg + off.right_leg
	leg_spread = to.leg_spread + off.leg_spread
	left_leg_out = to.left_leg_out + off.left_leg_out
	right_leg_out = to.right_leg_out + off.right_leg_out
	left_leg_turn = to.left_leg_turn + off.left_leg_turn
	right_leg_turn = to.right_leg_turn + off.right_leg_turn
	left_knee = to.left_knee + off.left_knee
	right_knee = to.right_knee + off.right_knee
	left_toes = to.left_toes + off.left_toes
	right_toes = to.right_toes + off.right_toes
	left_lift = to.left_lift + off.left_lift
	right_lift = to.right_lift + off.right_lift


func legs_fade(left: float) -> void:
	hop *= left
	surge *= left
	rise *= left
	left_leg *= left
	right_leg *= left
	leg_spread *= left
	left_leg_out *= left
	right_leg_out *= left
	left_leg_turn *= left
	right_leg_turn *= left
	left_knee *= left
	right_knee *= left
	left_toes *= left
	right_toes *= left
	left_lift *= left
	right_lift *= left


## Goes a part of the way to another one, and another part of it with where it looks.
func blend(to: Joints, share: float, look_share: float) -> void:
	hop += (to.hop - hop) * share
	lean += (to.lean - lean) * share
	sway += (to.sway - sway) * share
	twist += (to.twist - twist) * share
	shift += (to.shift - shift) * share
	surge += (to.surge - surge) * share
	chest_lean += (to.chest_lean - chest_lean) * share
	chest_sway += (to.chest_sway - chest_sway) * share
	chest_twist += (to.chest_twist - chest_twist) * share
	squash += (to.squash - squash) * share
	nod += (to.nod - nod) * share
	tilt += (to.tilt - tilt) * share
	left_arm += (to.left_arm - left_arm) * share
	right_arm += (to.right_arm - right_arm) * share
	left_arm_swing += (to.left_arm_swing - left_arm_swing) * share
	right_arm_swing += (to.right_arm_swing - right_arm_swing) * share
	left_elbow += (to.left_elbow - left_elbow) * share
	right_elbow += (to.right_elbow - right_elbow) * share
	left_elbow_way += (to.left_elbow_way - left_elbow_way) * share
	right_elbow_way += (to.right_elbow_way - right_elbow_way) * share
	left_palm += (to.left_palm - left_palm) * share
	right_palm += (to.right_palm - right_palm) * share
	left_reach += (to.left_reach - left_reach) * share
	right_reach += (to.right_reach - right_reach) * share
	stretch += (to.stretch - stretch) * share
	raised_stretch += (to.raised_stretch - raised_stretch) * share
	reach_side += (to.reach_side - reach_side) * share
	reach_up += (to.reach_up - reach_up) * share
	left_head += (to.left_head - left_head) * share
	right_head += (to.right_head - right_head) * share
	# A paw that's on its way there, or on its way back, goes straight to it
	if to.left_head > 0.0 or to.right_head > 0.0: paw_height += (to.paw_height - paw_height) * share
	left_leg += (to.left_leg - left_leg) * share
	right_leg += (to.right_leg - right_leg) * share
	leg_spread += (to.leg_spread - leg_spread) * share
	left_leg_out += (to.left_leg_out - left_leg_out) * share
	right_leg_out += (to.right_leg_out - right_leg_out) * share
	left_leg_turn += (to.left_leg_turn - left_leg_turn) * share
	right_leg_turn += (to.right_leg_turn - right_leg_turn) * share
	left_knee += (to.left_knee - left_knee) * share
	right_knee += (to.right_knee - right_knee) * share
	left_toes += (to.left_toes - left_toes) * share
	right_toes += (to.right_toes - right_toes) * share
	left_lift += (to.left_lift - left_lift) * share
	right_lift += (to.right_lift - right_lift) * share
	rise += (to.rise - rise) * share
	dangle += (to.dangle - dangle) * share
	tail_lift += (to.tail_lift - tail_lift) * share
	tail_wag += (to.tail_wag - tail_wag) * share
	tail_roll += (to.tail_roll - tail_roll) * share
	tail_curl += (to.tail_curl - tail_curl) * share
	tail_swing += (to.tail_swing - tail_swing) * share
	tail_tip += (to.tail_tip - tail_tip) * share
	tail_flat += (to.tail_flat - tail_flat) * share
	tail_shake += (to.tail_shake - tail_shake) * share
	tail_puff += (to.tail_puff - tail_puff) * share
	head_shift += (to.head_shift - head_shift) * share
	head_ahead += (to.head_ahead - head_ahead) * share
	head_sink += (to.head_sink - head_sink) * share
	head_turn += (to.head_turn - head_turn) * share
	roll += (to.roll - roll) * share
	bell_tuck += (to.bell_tuck - bell_tuck) * share
	loose += (to.loose - loose) * share
	rest += (to.rest - rest) * share
	look_turn += (to.look_turn - look_turn) * look_share
	look_tilt += (to.look_tilt - look_tilt) * look_share
	look_nod += (to.look_nod - look_nod) * look_share


## The same with one part after the other: hips and legs first, then the chest, then arms and head, and elbows and the tail last.
func blend_by_parts(to: Joints, hips: float, chest: float, arms: float, last: float) -> void:
	hop += (to.hop - hop) * hips
	lean += (to.lean - lean) * hips
	sway += (to.sway - sway) * hips
	twist += (to.twist - twist) * hips
	shift += (to.shift - shift) * hips
	surge += (to.surge - surge) * hips
	squash += (to.squash - squash) * hips
	rise += (to.rise - rise) * hips
	dangle += (to.dangle - dangle) * hips
	roll += (to.roll - roll) * hips
	bell_tuck += (to.bell_tuck - bell_tuck) * hips
	loose += (to.loose - loose) * hips
	rest += (to.rest - rest) * hips
	left_leg += (to.left_leg - left_leg) * hips
	right_leg += (to.right_leg - right_leg) * hips
	leg_spread += (to.leg_spread - leg_spread) * hips
	left_leg_out += (to.left_leg_out - left_leg_out) * hips
	right_leg_out += (to.right_leg_out - right_leg_out) * hips
	left_leg_turn += (to.left_leg_turn - left_leg_turn) * hips
	right_leg_turn += (to.right_leg_turn - right_leg_turn) * hips
	left_knee += (to.left_knee - left_knee) * hips
	right_knee += (to.right_knee - right_knee) * hips
	left_toes += (to.left_toes - left_toes) * hips
	right_toes += (to.right_toes - right_toes) * hips
	left_lift += (to.left_lift - left_lift) * hips
	right_lift += (to.right_lift - right_lift) * hips
	chest_lean += (to.chest_lean - chest_lean) * chest
	chest_sway += (to.chest_sway - chest_sway) * chest
	chest_twist += (to.chest_twist - chest_twist) * chest
	left_arm += (to.left_arm - left_arm) * arms
	right_arm += (to.right_arm - right_arm) * arms
	left_arm_swing += (to.left_arm_swing - left_arm_swing) * arms
	right_arm_swing += (to.right_arm_swing - right_arm_swing) * arms
	left_reach += (to.left_reach - left_reach) * arms
	right_reach += (to.right_reach - right_reach) * arms
	stretch += (to.stretch - stretch) * arms
	raised_stretch += (to.raised_stretch - raised_stretch) * arms
	reach_side += (to.reach_side - reach_side) * arms
	reach_up += (to.reach_up - reach_up) * arms
	left_head += (to.left_head - left_head) * arms
	right_head += (to.right_head - right_head) * arms
	nod += (to.nod - nod) * arms
	tilt += (to.tilt - tilt) * arms
	head_shift += (to.head_shift - head_shift) * arms
	head_ahead += (to.head_ahead - head_ahead) * arms
	head_sink += (to.head_sink - head_sink) * arms
	head_turn += (to.head_turn - head_turn) * arms
	look_turn += (to.look_turn - look_turn) * arms
	look_tilt += (to.look_tilt - look_tilt) * arms
	look_nod += (to.look_nod - look_nod) * arms
	left_elbow += (to.left_elbow - left_elbow) * last
	right_elbow += (to.right_elbow - right_elbow) * last
	left_elbow_way += (to.left_elbow_way - left_elbow_way) * last
	right_elbow_way += (to.right_elbow_way - right_elbow_way) * last
	left_palm += (to.left_palm - left_palm) * last
	right_palm += (to.right_palm - right_palm) * last
	tail_wag += (to.tail_wag - tail_wag) * last
	tail_curl += (to.tail_curl - tail_curl) * last
	tail_swing += (to.tail_swing - tail_swing) * last
	tail_tip += (to.tail_tip - tail_tip) * last
	tail_lift += (to.tail_lift - tail_lift) * last
	tail_roll += (to.tail_roll - tail_roll) * last
	tail_flat += (to.tail_flat - tail_flat) * last
	tail_shake += (to.tail_shake - tail_shake) * last
	tail_puff += (to.tail_puff - tail_puff) * last
	if to.left_head > 0.0 or to.right_head > 0.0: paw_height += (to.paw_height - paw_height) * arms


## How fast each joint of one that follows another one goes, `by` so much of what's still between them, and `look_by` for where it looks.
func speed_of(from: Joints, to: Joints, by: float, look_by: float) -> Joints:
	hop = (to.hop - from.hop) * by
	lean = (to.lean - from.lean) * by
	sway = (to.sway - from.sway) * by
	twist = (to.twist - from.twist) * by
	shift = (to.shift - from.shift) * by
	surge = (to.surge - from.surge) * by
	squash = (to.squash - from.squash) * by
	rise = (to.rise - from.rise) * by
	left_leg = (to.left_leg - from.left_leg) * by
	right_leg = (to.right_leg - from.right_leg) * by
	leg_spread = (to.leg_spread - from.leg_spread) * by
	left_leg_out = (to.left_leg_out - from.left_leg_out) * by
	right_leg_out = (to.right_leg_out - from.right_leg_out) * by
	left_leg_turn = (to.left_leg_turn - from.left_leg_turn) * by
	right_leg_turn = (to.right_leg_turn - from.right_leg_turn) * by
	left_knee = (to.left_knee - from.left_knee) * by
	right_knee = (to.right_knee - from.right_knee) * by
	left_toes = (to.left_toes - from.left_toes) * by
	right_toes = (to.right_toes - from.right_toes) * by
	left_lift = (to.left_lift - from.left_lift) * by
	right_lift = (to.right_lift - from.right_lift) * by
	chest_lean = (to.chest_lean - from.chest_lean) * by
	chest_sway = (to.chest_sway - from.chest_sway) * by
	chest_twist = (to.chest_twist - from.chest_twist) * by
	left_arm = (to.left_arm - from.left_arm) * by
	right_arm = (to.right_arm - from.right_arm) * by
	left_arm_swing = (to.left_arm_swing - from.left_arm_swing) * by
	right_arm_swing = (to.right_arm_swing - from.right_arm_swing) * by
	nod = (to.nod - from.nod) * by
	tilt = (to.tilt - from.tilt) * by
	head_shift = (to.head_shift - from.head_shift) * by
	head_ahead = (to.head_ahead - from.head_ahead) * by
	head_sink = (to.head_sink - from.head_sink) * by
	head_turn = (to.head_turn - from.head_turn) * by
	look_turn = (to.look_turn - from.look_turn) * look_by
	look_tilt = (to.look_tilt - from.look_tilt) * look_by
	look_nod = (to.look_nod - from.look_nod) * look_by
	left_elbow = (to.left_elbow - from.left_elbow) * by
	right_elbow = (to.right_elbow - from.right_elbow) * by
	tail_lift = (to.tail_lift - from.tail_lift) * by
	tail_swing = (to.tail_swing - from.tail_swing) * by
	return self


## Goes on by a part of these speeds.
func go_on(speed: Joints, by: float) -> void:
	hop += speed.hop * by
	lean += speed.lean * by
	sway += speed.sway * by
	twist += speed.twist * by
	shift += speed.shift * by
	surge += speed.surge * by
	squash += speed.squash * by
	rise += speed.rise * by
	left_leg += speed.left_leg * by
	right_leg += speed.right_leg * by
	leg_spread += speed.leg_spread * by
	left_leg_out += speed.left_leg_out * by
	right_leg_out += speed.right_leg_out * by
	left_leg_turn += speed.left_leg_turn * by
	right_leg_turn += speed.right_leg_turn * by
	left_knee += speed.left_knee * by
	right_knee += speed.right_knee * by
	left_toes += speed.left_toes * by
	right_toes += speed.right_toes * by
	left_lift += speed.left_lift * by
	right_lift += speed.right_lift * by
	chest_lean += speed.chest_lean * by
	chest_sway += speed.chest_sway * by
	chest_twist += speed.chest_twist * by
	left_arm += speed.left_arm * by
	right_arm += speed.right_arm * by
	left_arm_swing += speed.left_arm_swing * by
	right_arm_swing += speed.right_arm_swing * by
	nod += speed.nod * by
	tilt += speed.tilt * by
	head_shift += speed.head_shift * by
	head_ahead += speed.head_ahead * by
	head_sink += speed.head_sink * by
	head_turn += speed.head_turn * by
	look_turn += speed.look_turn * by
	look_tilt += speed.look_tilt * by
	look_nod += speed.look_nod * by
	left_elbow += speed.left_elbow * by
	right_elbow += speed.right_elbow * by
	tail_lift += speed.tail_lift * by
	tail_swing += speed.tail_swing * by


## Legs as another one has them, and the body over them.
func copy_legs(from: Joints) -> Joints:
	hop = from.hop
	surge = from.surge
	rise = from.rise
	left_leg = from.left_leg
	right_leg = from.right_leg
	leg_spread = from.leg_spread
	left_leg_out = from.left_leg_out
	right_leg_out = from.right_leg_out
	left_leg_turn = from.left_leg_turn
	right_leg_turn = from.right_leg_turn
	left_knee = from.left_knee
	right_knee = from.right_knee
	left_toes = from.left_toes
	right_toes = from.right_toes
	left_lift = from.left_lift
	right_lift = from.right_lift
	return self


## How fast legs go that were like `from` so many `seconds` ago.
func legs_going(from: Joints, to: Joints, seconds: float) -> Joints:
	legs_between(from, to)
	legs_fade(1.0 / seconds)
	return self


## A part of the way to only some of the numbers.
func lean_to(some: Dictionary[StringName, float], share: float) -> void:
	for key: StringName in some:
		set(key, lerpf(get(key), some[key], share))


## One leg on its way between two poses.
func leg_between(is_left: bool, from: Joints, to: Joints, share: float) -> void:
	if is_left:
		left_leg = lerpf(from.left_leg, to.left_leg, share)
		left_leg_out = lerpf(from.left_leg_out, to.left_leg_out, share)
		left_leg_turn = lerpf(from.left_leg_turn, to.left_leg_turn, share)
		left_toes = lerpf(from.left_toes, to.left_toes, share)
		left_lift = lerpf(from.left_lift, to.left_lift, share)
		left_knee = lerpf(from.left_knee, to.left_knee, share)
	else:
		right_leg = lerpf(from.right_leg, to.right_leg, share)
		right_leg_out = lerpf(from.right_leg_out, to.right_leg_out, share)
		right_leg_turn = lerpf(from.right_leg_turn, to.right_leg_turn, share)
		right_toes = lerpf(from.right_toes, to.right_toes, share)
		right_lift = lerpf(from.right_lift, to.right_lift, share)
		right_knee = lerpf(from.right_knee, to.right_knee, share)


## The same in a mirror.
func mirror() -> void:
	sway = -sway
	roll = -roll
	twist = -twist
	shift = -shift
	chest_sway = -chest_sway
	chest_twist = -chest_twist
	tilt = -tilt
	head_shift = -head_shift
	head_turn = -head_turn
	tail_wag = -tail_wag
	tail_roll = -tail_roll
	tail_swing = -tail_swing
	tail_tip = -tail_tip
	reach_side = -reach_side
	var was_down := left_down
	left_down = right_down
	right_down = was_down
	var kept := 0.0
	kept = left_arm
	left_arm = right_arm
	right_arm = kept
	kept = left_arm_swing
	left_arm_swing = right_arm_swing
	right_arm_swing = kept
	kept = left_elbow
	left_elbow = right_elbow
	right_elbow = kept
	kept = left_elbow_way
	left_elbow_way = right_elbow_way
	right_elbow_way = kept
	kept = left_palm
	left_palm = right_palm
	right_palm = kept
	kept = left_reach
	left_reach = right_reach
	right_reach = kept
	kept = left_head
	left_head = right_head
	right_head = kept
	kept = left_leg
	left_leg = right_leg
	right_leg = kept
	kept = left_leg_out
	left_leg_out = right_leg_out
	right_leg_out = kept
	kept = left_leg_turn
	left_leg_turn = right_leg_turn
	right_leg_turn = kept
	kept = left_knee
	left_knee = right_knee
	right_knee = kept
	kept = left_toes
	left_toes = right_toes
	right_toes = kept
	kept = left_lift
	left_lift = right_lift
	right_lift = kept
