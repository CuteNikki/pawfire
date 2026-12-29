class_name RemoteMotion
extends RefCounted
# apps/game/src/game/remote-motion.ts: another player's recent positions, played back smoothly

const INTERVAL := 1000.0 / Protocol.SEND_RATE
# Nobody walks this far between two messages, in metres, or runs this fast, so they've been put somewhere else. Flying is one and
# a half times as fast as anyone can (movement.ts).
const LEAP_FAR := 4.0
const LEAP_FAST := 8.0
const LEAP_FLYING := 40.0 * 1.5
# Slower than this is standing, in m/s
const STILL := 0.1
# How much faster or slower than real someone moves until they are shown as late as they have to be
const CATCH_UP := 0.25

# Someone heard of less often has stood still in between if it took longer than this, in ms
static var longest_gap := MovePackets.turns_at(INF) * INTERVAL * 1.5

var times: Array[float] = [0.0]
var poses: Array[Pose] = []
# How much later than others they are shown, in ms, as they're far away and heard of less often, and how much that has to be
var late := 0.0
var wanted := 0.0
var last_time := 0.0
# The moment they were last shown in, on the server's clock
var moment := 0.0
var shown := Pose.new()
# Whether that's just like the last time
var stays := false
# The one of those poses that is shown as it is, for as long as they stand still
var _shows: Pose
# Whether there's nothing else to come after that one yet
var _is_last := false
# The walk they are on in that moment, and what tells them apart, with the one of each of those poses
var outing: Outing
var outings := Outings.new()
var _outings: Array[Outing] = []

func _init(pose: Pose, who := "", species := "") -> void:
	# The server's clock starts at 0, so this is before anything that follows
	poses.append(pose)
	outings.who = Rounds.seed_of([who])
	outings.species = species
	outing = _outing_of(0.0, pose)
	_outings.append(outing)

func add(time: float, pose: Pose) -> void:
	var last := times[-1]
	if time <= last: return
	var gap := time - last
	# Nothing is sent while a player stands still, so they only set off just before this
	if gap > INTERVAL * 2 and (poses[-1].speed < STILL or gap > longest_gap):
		times.append(time - INTERVAL)
		poses.append(poses[-1])
		_outings.append(_outings[-1])
	else: wanted = gap - INTERVAL if gap > INTERVAL * 1.5 else 0.0
	_outings.append(_outing_of(time, pose))
	times.append(time)
	poses.append(pose)
	_is_last = false

# The walk someone says they are on, or else what it seems to be
func _outing_of(time: float, pose: Pose) -> Outing:
	if not pose.gait: return outings.add(time, pose)
	var last: Outing = _outings[-1] if _outings else null
	if last and last.number == pose.gait: return last
	return Outing.new(pose.gait, last != null and poses[-1].speed >= STILL)

# Where they are, at a time that only ever goes on. It's the same Pose every time, with other values.
func at(playback: float) -> Pose:
	var time := playback - lateness(playback)
	moment = time
	# Most of them stand around
	stays = _is_last
	if stays: return shown
	while times.size() > 2 and times[1] <= time:
		times.remove_at(0)
		poses.remove_at(0)
		_outings.remove_at(0)
	var from := poses[0]
	outing = _outings[0]
	if times.size() < 2 or time <= times[0]:
		_is_last = times.size() < 2
		return _show(from)
	var to := poses[1]
	# Whoever sets off is on the next one already
	outing = _outings[1]
	if time >= times[1]:
		_is_last = times.size() == 2
		return _show(to)
	var took := times[1] - times[0]
	var far := sqrt((to.x - from.x) * (to.x - from.x) + (to.z - from.z) * (to.z - from.z))
	if far > maxf(LEAP_FAR, (LEAP_FLYING if to.flies else LEAP_FAST) * took / 1000): return _show(from)
	_shows = null
	var t := (time - times[0]) / took
	shown.x = lerpf(from.x, to.x, t)
	shown.y = lerpf(from.y, to.y, t)
	shown.z = lerpf(from.z, to.z, t)
	shown.yaw = from.yaw + turn(from.yaw, to.yaw) * t
	shown.speed = lerpf(from.speed, to.speed, t)
	shown.grounded = to.grounded
	shown.flies = to.flies
	shown.low = to.low
	shown.dozes = to.dozes
	shown.gait = from.gait
	return shown

func _show(pose: Pose) -> Pose:
	if _shows == pose: return shown
	_shows = pose
	shown.copy(pose)
	return shown

# How much later to show them now, in ms
func lateness(playback: float) -> float:
	var most := maxf(0, playback - last_time) * CATCH_UP
	last_time = playback
	late += clampf(wanted - late, -most, most)
	return late

# How long it takes until what happened just now is shown, in ms
func delay() -> float: return ServerClock.PLAYBACK_DELAY + maxf(late, wanted)

# The shortest way to turn from one direction to another, in radians
static func turn(from: float, to: float) -> float: return fposmod(to - from + PI, TAU) - PI
