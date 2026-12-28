class_name Snacking
extends Doing
# What someone with food on a stick does with the rest of their body, and which face they make: `snack` and `snackingFace` in
# skewer.ts of Pawfire. `Skewer` keeps one.

const AFTER: Dictionary[StringName, Array] = {
	&"raw": [&"sleepy", &"pout"], &"warm": [&"happy", &"smile"], &"golden": [&"stars", &"laugh"],
	&"dark": [&"open", &"pout"], &"burning": [&"squeezed", &"ouch"],
}
# How long the mouth is open before a bite, and the jaw before it closes, in seconds
const YAWN := 0.24
const JAW := 0.13
# When something just right begins to show, in seconds
const DELICIOUS_AFTER := 1.6

var phase := &""
var time := 0.0
var stage := &"raw"


func tell(its_phase: StringName, its_time: float, its_stage: StringName) -> void:
	phase = its_phase
	time = its_time
	stage = its_stage
	hands = phase == &"give" or phase == &"get"
	eats = phase == &"eat" and time < Skewer.DONE
	is_delicious = phase == &"eat" and stage == &"golden" and time > DELICIOUS_AFTER


func play(pose: Joints, free: bool) -> void:
	match phase:
		&"roast":
			pose.look_turn *= 0.4
			pose.look_nod += 0.08
			pose.chest_lean += 0.05 + sin(time * 1.1) * 0.015
			# Out with it!
			if stage == &"burning": pose.chest_twist += sin(time * 23.0) * 0.05
		&"give", &"get":
			var reach := Poses.smooth(0.0, Skewer.HANDS_AT * 0.8, time)
			pose.chest_lean += reach * 0.1
			if free: pose.lean += reach * 0.05
		&"eat":
			var bite := Skewer.biting(time)
			pose.look_turn *= 0.2
			pose.nod += bite * 0.12 - 0.02
			pose.chest_lean += bite * 0.04
			# Its head goes along with the jaw
			var chew := 0.0
			for close in Skewer.CLOSES: chew = maxf(chew, Poses.during(close - JAW, close + JAW, time))
			pose.nod += chew * 0.05
			pose.squash -= chew * 0.012
			if time < Skewer.DONE: return
			var joy := Poses.during(Skewer.DONE, Skewer.EATING, time) if stage == &"golden" else 0.0
			if free: pose.hop += absf(sin(time * 9.0)) * 0.05 * joy
			if stage == &"burning" or stage == &"raw": pose.tilt += sin(time * 17.0) * 0.05


func waits() -> StringName: return &"stick" if phase == &"roast" and stage != &"burning" else &""


func face() -> Array[StringName]:
	match phase:
		&"roast": if stage == &"burning": return [&"wide", &"oh"]
		&"give": return [&"happy", &"smile"]
		&"get": return [&"open", &"laugh"]
		&"eat":
			for bite in Skewer.BITES: if time > bite - YAWN and time < bite: return [&"open", &"yawn"]
			if time > Skewer.DONE: return [AFTER[stage][0], AFTER[stage][1]]
			if time < Skewer.BITES[0]: return [&"open", &"smile"]
			for close in Skewer.CLOSES: if time > close - JAW and time < close: return [&"happy", &"oh"]
			return [&"happy", &"smile"]
	return []
