extends "res://tests/checks.gd"
# Turning around while sitting or lying: in pushes, there in the end, and nothing of a body gets into the ground or jumps

const FRAME := 1.0 / 60
const LONGEST := 2.5
# How far a paw, a foot and a head may get in a frame, in metres, for a turn that is as fast as it gets
const PAW := 0.085
const HEAD := 0.06

func run() -> void:
	for lies: bool in [false, true]:
		for by: float in [Scoots.WORTH + 0.0005, 0.1, -0.5, 1.2, PI / 2.0, -2.2, PI - 0.01]: for frame: float in [1.0 / 30, FRAME, 1.0 / 144]: _gets_there(lies, by, frame)
	is_near(Scoots.push(0.1), 0.0, "breathing is no push")
	is_near(Scoots.push(-Scoots.FASTEST), 1.0, "either way")
	for does: StringName in [&"sit", &"lie", &"lieLeft", &"lieBack", &"lieRight"]: for by: float in [PI, -PI / 2.0]: _looks_right(does, by)

func _gets_there(lies: bool, by: float, frame: float) -> void:
	var scoots := Scoots.new()
	var yaw := 0.4
	var time := 0.0
	var fastest := 0.0
	while time < LONGEST and absf(angle_difference(yaw, 0.4 + by)) > 0.001:
		var next := scoots.turn(yaw, 0.4 + by, frame, lies)
		var way := angle_difference(yaw, next)
		if way: is_true(signf(way) == signf(by), "never back, by %.2f" % by)
		fastest = maxf(fastest, absf(way) / frame)
		yaw = next
		time += frame
	is_true(time < LONGEST, "by %.2f it gets there, %s" % [by, "lying" if lies else "sitting"])
	is_true(fastest < Scoots.FASTEST * 1.4, "no faster than a push, but %.1f" % fastest)

func _looks_right(does: StringName, by: float) -> void:
	var one := EveryWay.new({ species = "cat", back = "none", hat = "none", clothes = "none" })
	var animal := one.animal
	animal.play(does, null, "", 0)
	for i in 90: animal.update(one.state, FRAME)
	var scoots := Scoots.new()
	var before: Array[Vector3] = []
	var most := [0.0, 0.0, 0.0]
	var up := 0.0
	var still := animal.trunk.hips.origin.y
	for i in 150:
		animal.rotation.y = scoots.turn(animal.rotation.y, by, FRAME, does != &"sit")
		animal.update(one.state, FRAME)
		var now: Array[Vector3] = [animal.paw_spot(true), animal.paw_spot(false), animal.global_transform * (animal.trunk.head * Vector3.ZERO)]
		if before: for part in 3: most[part] = maxf(most[part], now[part].distance_to(before[part]))
		before = now
		up = maxf(up, animal.trunk.hips.origin.y - still)
	animal.free()
	var name_ := "%s by %.1f" % [does, by]
	is_true(most[0] <= PAW and most[1] <= PAW, "%s: a paw jumps %.1f cm" % [name_, maxf(most[0], most[1]) * 100.0])
	is_true(most[2] <= HEAD, "%s: the head jumps %.1f cm" % [name_, most[2] * 100.0])
	if does == &"sit": is_true(up > 0.015, "%s: what it sits on only gets up by %.1f cm" % [name_, up * 100.0])
