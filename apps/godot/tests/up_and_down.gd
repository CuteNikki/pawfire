extends "res://tests/checks.gd"
# Whoever flies straight up and then straight down, or the other way around, stays upright on the way from one to the other, however
# they hover otherwise, and hovers that way again once they stay where they are.
#   TELL=1   says where its parts are

const FRAME := 1.0 / 60
# How quickly the player follows the keys, as in player.gd
const FOLLOWS := 7.0
const BEFORE := 120
const TURNS := 60
const RESTS := 300
# How far a body may lean while it turns around, and how far its joints may be from both ends of that, in radians
const UPRIGHT := 0.2
const BEYOND := 0.25
const JOINTS: Array[StringName] = [&"lean", &"nod", &"left_arm", &"right_arm", &"left_leg", &"right_leg", &"left_elbow", &"right_elbow", &"left_knee", &"right_knee"]

var one: EveryWay
var drift := 0.0
var tells := OS.get_environment("TELL") != ""

func run() -> void:
	for style in Poses.ways_of(&"hover").size(): for way: float in [1.0, -1.0]: turns_around(style, way)

func go(way: float) -> void:
	drift = lerpf(drift, way * Wings.SPEED, 1 - exp(-FOLLOWS * FRAME))
	one.animal.position.y += drift * FRAME
	one.animal.update(one.state, FRAME)

func turns_around(style: int, way: float) -> void:
	one = EveryWay.new({})
	one.does(&"hover", style)
	one.animal.position.y = 50.0
	drift = 0.0
	var what := "%s, %s" % [one.title, "up and then down" if way > 0 else "down and then up"]
	var pose := one.animal.pose
	for i in RESTS: go(0.0)
	var hovers := pose.lean
	for i in BEFORE: go(way)
	var from := Joints.new().copy(pose)
	var way_there: Array[Joints] = []
	for i in TURNS:
		go(-way)
		way_there.append(Joints.new().copy(pose))
		if tells and i % 6 == 0: print("%s %.1f s: %s" % [what, i * FRAME, JOINTS.map(func(joint: StringName) -> String: return "%s %.2f" % [joint, pose.get(joint)])])
	for i in BEFORE: go(-way)
	var leans := 0.0
	for there in way_there: leans = maxf(leans, absf(there.lean))
	is_true(leans < UPRIGHT, "%s: leans %.2f on the way" % [what, leans])
	for joint in JOINTS:
		var ends := Vector2(minf(from.get(joint), pose.get(joint)), maxf(from.get(joint), pose.get(joint)))
		var beyond := 0.0
		for there in way_there: beyond = maxf(beyond, maxf(ends.x - there.get(joint), there.get(joint) - ends.y))
		is_true(beyond < BEYOND, "%s: %s goes %.2f beyond where it comes from and goes to" % [what, joint, beyond])
	for i in RESTS: go(0.0)
	is_near(pose.lean, hovers, "%s: hovers as before" % what, 0.1)
	one.animal.free()
