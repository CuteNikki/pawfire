class_name MovePackets
# packages/shared/src/play/moves.ts: where everyone is, which is sent most by far, so it takes up as little as possible

# How far away, in metres, others move as smoothly as they can, or a little less so, and how many turns the rest waits
const EVERY := [[34.0, 1], [75.0, 4], [INF, Protocol.SEND_RATE]]
# The time, and then every player's number and where they are
const HEAD := 8
const EACH := 11
# What someone is up to, as bits
const GROUNDED := 1
const FLIES := 2
# How low they are, see `Pose.low`, takes two bits. What's left of them is for those who doze, who are never low.
const LOW := 4
const DOZES := 3
# The upper half of them is in which way they walk, see `Pose.gait`
const GAIT := 16
# Steps per metre, per turn and per metre a second. Whoever flies is higher up and faster than those would reach, so they are
# coarser for them.
const FLAT := 128.0
const UP := 256.0
const TURN := 65536 / (PI * 2)
const SPEED := 20.0
const FLYING_UP := 128.0
const FLYING_SPEED := 5.0

# Only every so many turns someone hears where another player is who is this far away
static func turns_at(distance: float) -> int:
	for step: Array in EVERY: if distance <= step[0]: return step[1]
	return 1

static func rounded(value: float) -> int: return floori(value + 0.5)

# `moves` are [number, Pose]. Only the server sends these, so this is for tests.
static func pack_moves(time: float, moves: Array) -> PackedByteArray:
	var packet := StreamPeerBuffer.new()
	packet.big_endian = true
	packet.put_double(time)
	for move: Array in moves:
		var pose: Pose = move[1]
		packet.put_u8(move[0])
		packet.put_u8((GROUNDED if pose.grounded else 0) | (FLIES if pose.flies else 0) | (DOZES if pose.dozes else pose.low) * LOW | pose.gait * GAIT)
		packet.put_16(clampi(rounded(pose.x * FLAT), -32768, 32767))
		packet.put_16(clampi(rounded(pose.y * (FLYING_UP if pose.flies else UP)), -32768, 32767))
		packet.put_16(clampi(rounded(pose.z * FLAT), -32768, 32767))
		# Goes around by itself
		packet.put_u16(rounded(pose.yaw * TURN) & 0xffff)
		packet.put_u8(clampi(rounded(pose.speed * (FLYING_SPEED if pose.flies else SPEED)), 0, 255))
	return packet.data_array

# A message as the others: { type = "moves", time, moves: [[number, Pose]] }
static func read_moves(bytes: PackedByteArray) -> Dictionary:
	var packet := StreamPeerBuffer.new()
	packet.big_endian = true
	packet.data_array = bytes
	var time := packet.get_double()
	var moves := []
	@warning_ignore("integer_division")
	for i in (bytes.size() - HEAD) / EACH:
		var number := packet.get_u8()
		var doing := packet.get_u8()
		var pose := Pose.new()
		pose.flies = (doing & FLIES) > 0
		pose.grounded = (doing & GROUNDED) > 0
		@warning_ignore("integer_division")
		pose.low = doing / LOW & 3
		pose.dozes = pose.low == DOZES
		if pose.dozes: pose.low = 0
		@warning_ignore("integer_division")
		pose.gait = doing / GAIT
		pose.x = packet.get_16() / FLAT
		pose.y = packet.get_16() / (FLYING_UP if pose.flies else UP)
		pose.z = packet.get_16() / FLAT
		pose.yaw = packet.get_16() / TURN
		pose.speed = packet.get_u8() / (FLYING_SPEED if pose.flies else SPEED)
		moves.append([number, pose])
	return { type = "moves", time = time, moves = moves }
