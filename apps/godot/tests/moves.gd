extends "res://tests/checks.gd"
# The packets with where everyone is, against Pawfire's (tools/compare/moves.ts)

func run() -> void:
	var wanted: Dictionary = expected("moves")
	for one: Dictionary in wanted.packets:
		var moves: Array = one.moves.map(func(move: Array) -> Array: return [int(move[0]), Pose.from(move[1])])
		is_equal(MovePackets.pack_moves(one.time, moves).hex_encode(), one.bytes, "packed at %s" % one.time)
		var event := Protocol.read(one.bytes.hex_decode(), false)
		is_equal(event.time, one.read.time, "time")
		is_equal(event.moves.size(), one.read.moves.size(), "how many")
		for i: int in event.moves.size():
			var pose: Pose = event.moves[i][1]
			var right: Dictionary = one.read.moves[i][1]
			is_equal(event.moves[i][0], one.read.moves[i][0], "number")
			for part: String in ["x", "y", "z", "yaw", "speed"]: is_near(pose.get(part), right[part], part)
			is_equal(pose.grounded, right.grounded, "grounded")
			is_equal(pose.flies, right.get("flies", false), "flies")
			is_equal(pose.gait, int(right.get("gait", 0)), "gait")
			is_equal(Pose.from(pose.to_message()).gait, pose.gait, "gait in a message")
			is_equal(pose.low, int(right.get("low", 0)), "low")
			is_equal(Pose.from(pose.to_message()).low, pose.low, "low in a message")
			is_equal(pose.dozes, right.get("dozes", false), "dozes")
			is_equal(Pose.from(pose.to_message()).dozes, pose.dozes, "dozes in a message")
	for one: Array in wanted.turns: is_equal(MovePackets.turns_at(one[0]), one[1], "turns at %s" % one[0])
