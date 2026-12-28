class_name Snowing
extends Doing
# What someone who makes and throws a snowball does with the rest of their body, and which face they make: `playInSnow` and
# `snowyFace` in snow.ts of Pawfire. `Thrower` keeps one.

# How far they turn to where it goes at most, in radians
const TURNS := 1.1

var phase := &""
var time := 0.0
# Which way it goes, in radians to their left
var way := 0.0


func play(pose: Joints, free: bool) -> void:
	if phase == &"scoop":
		var part := time / SnowballRules.SCOOP
		var down := Poses.during(-0.1, Thrower.SCOOPED * 2.0, part)
		pose.chest_lean += down * 0.55
		pose.look_nod += (0.25 - pose.look_nod) * maxf(down, 0.6)
		pose.look_turn *= 0.2
		if free:
			pose.lean += down * 0.5
			pose.squash -= down * 0.05
			# One foot ahead, as it bends down that far
			pose.left_leg -= down * 0.5
			pose.right_leg += down * 0.6
		pose.tail_lift += down * 0.12
	if phase != &"throw": return
	var leaves := SnowballRules.WIND_UP
	var ends := leaves + Thrower.FOLLOWS
	var back := Poses.smooth(0.0, leaves * 0.7, time) * (1.0 - Poses.smooth(leaves * 0.8, leaves * 1.3, time))
	var ahead := Poses.during(leaves * 0.8, ends, time)
	var turned := clampf(way, -TURNS, TURNS) * (1.0 - Poses.smooth(leaves + 0.1, ends, time))
	pose.chest_twist += turned - back * 0.45 + ahead * 0.4
	pose.chest_lean += ahead * 0.28 - back * 0.16
	pose.look_turn += back * 0.4 - ahead * 0.3
	if free: pose.lean += ahead * 0.1 - back * 0.06


func waits() -> StringName: return &"ball" if phase == &"hold" else &""


func face() -> Array[StringName]:
	if phase == &"scoop": return [&"open", &"blep"]
	if phase != &"throw": return []
	# Two arrays in one line would lose what's in them
	if time < SnowballRules.WIND_UP: return [&"squeezed", &"grin"]
	return [&"happy", &"grin"]
