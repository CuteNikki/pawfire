class_name Fishing
extends Doing
# What someone with a rod does with the rest of their body, and which face they make: `fish` and `fishingFace` in fishing.ts of
# Pawfire. `Angler` keeps one.

var phase := &""
# Seconds since that began
var time := 0.0
# How far the rod is out, from 0 to 1, and how much something pulls on it, up to about 1
var drawn := 0.0
var pulled := 0.0
var caught := {}

# What a pull does to whoever holds the rod, in radians
const PULLED_CHEST := 0.16
const PULLED_LEAN := 0.06


func play(pose: Joints, free: bool) -> void:
	if drawn < 1.0:
		# Reaching behind its back, and swinging it to the front
		var back := Poses.during(0.0, 0.6, drawn)
		var ahead := Poses.during(0.45, 1.0, drawn)
		pose.chest_twist += ahead * 0.16 - back * 0.42
		pose.chest_lean += ahead * 0.12 - back * 0.06
		pose.look_turn += back * 0.12
		if free: pose.squash += ahead * 0.04 - back * 0.03
		return
	pose.chest_lean += pulled * PULLED_CHEST
	if free: pose.lean += pulled * PULLED_LEAN
	match phase:
		&"cast":
			var back := Poses.smooth(0.0, 0.28, time) * (1.0 - Poses.smooth(0.32, 0.46, time))
			var ahead := Poses.during(0.32, 1.0, time)
			pose.chest_lean += ahead * 0.22 - back * 0.2
			pose.chest_twist += ahead * 0.14 - back * 0.38
			pose.look_turn += back * 0.3
			if free: pose.squash += ahead * 0.05 - back * 0.05
		&"wait": pose.chest_lean -= 0.03
		&"bite":
			pose.chest_lean += sin(time * 31.0) * 0.02 - 0.12
			pose.chest_twist += sin(time * 23.0) * 0.04
			pose.look_turn = 0.0
			pose.look_nod = 0.06
		&"reel", &"pull":
			var pull := Poses.smooth(0.0, Angler.SECONDS.reel, time) if phase == &"reel" else 1.0 - Poses.smooth(0.2, Angler.SECONDS.pull, time)
			pose.chest_lean -= 0.34 * pull
			if free: pose.lean -= 0.1 * pull
			pose.look_turn = 0.0
		&"carry":
			var proud := Poses.smooth(0.0, 0.3, time) * (1.0 - Poses.smooth(Angler.PROUD - 0.5, Angler.PROUD, time))
			pose.look_turn += (-0.15 - pose.look_turn) * proud
			pose.look_nod *= 1.0 - proud
			if not free: return
			# Away from the weight
			pose.chest_sway -= 0.05
			pose.sway -= 0.03
			pose.look_tilt += sin(time * 3.0) * 0.12 * proud
			pose.left_arm += (1.5 + sin(time * 9.0) * 0.25 - pose.left_arm) * proud
			pose.hop += absf(sin(time * 7.0)) * 0.05 * (1.0 - Poses.smooth(1.1, 1.5, time))
			if proud == 0.0: return
			pose.tail_lift = 0.34
			pose.tail_wag = sin(time * 8.0) * 0.25
		&"toss":
			var swing := Poses.during(0.0, Angler.SECONDS.toss, time)
			pose.chest_twist += swing * 0.3
			pose.chest_lean += swing * 0.16


func waits() -> StringName:
	if drawn < 1.0: return &""
	if phase == &"wait": return &"rod"
	return &"carry" if phase == &"" or (phase == &"carry" and time > Angler.PROUD) else &""


func face() -> Array[StringName]:
	match phase:
		&"cast": return [&"open", &"grin"]
		&"bite": return [&"wide", &"oh"]
		&"reel", &"pull": return [&"squeezed", &"smile"]
		&"toss": return [&"happy", &"grin"]
		&"carry":
			if time > Angler.PROUD: return []
			if caught.get("kind") == "boot": return [&"sleepy", &"pout"]
			if caught and Fish.CATCH_INFO[caught.kind].rare: return [&"stars", &"laugh"]
			return [&"happy", &"laugh"]
	return []
