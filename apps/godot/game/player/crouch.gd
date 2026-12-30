class_name Crouch
extends PlayerPart
# Up and down between standing, crouching and all fours. `Headroom` knows how much room there is.

# How fast those sneak and crawl, in m/s
const LOW_SPEEDS: Array[float] = [Movement.WALK_SPEED, 1.4, 0.8]
const CROUCHES := 1
const CRAWLS := 2
# How long the button is held until someone who crouches gets down on all fours, in seconds
const CRAWLS_AFTER := 0.4
# How deep water can be for either, in metres, where whoever has a floatie stands up sooner to swim, and how long someone can be in the
# air without getting up, in seconds
const CROUCHES_IN := 0.25
const CRAWLS_IN := 0.06
const LOW_IN_AIR := 0.25
# How fast heads get ahead of the feet on the way down, and how fast those go back who have something in front of it, in m/s, and how
# often to look whether there's room to stand up, in seconds
const HEADS_GO := 1.5
const GOES_BACK := Movement.SLIP_SPEED
const LOOKS_UP := 0.1

# How low they are, see `Pose.low`, for how long the button for that has been held, and for how long they have been in the air
var low := 0
var _held := -1.0
var _in_air := 0.0
# How far ahead of their feet their head is, whether they would like to stand up as soon as there's room, and how soon to look for that
var _head_ahead := 0.0
var _gets_up := false
var _looks_up := 0.0
var _ran := false

# Up and down between standing, crouching and all fours. Returns whether they jump.
func update(seconds: float, jumps: bool) -> bool:
	var was := low
	var runs := controls.means_to_run()
	var sinks := controls.take_sink() and body.grounded
	_in_air = 0.0 if body.grounded else _in_air + seconds
	# Someone who's about to get up may press again, as it can take a few steps. They still want to.
	sinks = sinks and not _gets_up
	if sinks and (Animal.is_lasting(player.emote_now()) or player.resting.seat): player.stop_emote()
	if sinks:
		_held = 0.0
		player.resting.seat = {}
		var goes_on := low == CROUCHES and _lowest(true) == CRAWLS
		_gets_up = low and not goes_on
		if goes_on: low = CRAWLS
		elif not low: low = CROUCHES
	elif _held >= 0.0:
		_held += seconds
		if not controls.holds_sink(): _held = -1.0
		elif _held >= CRAWLS_AFTER:
			_held = -1.0
			if low == CROUCHES: low = _lowest(true)
	if jumps or (runs and not _ran) or player.is_touching() or player.errands.patting: _gets_up = true
	_ran = runs
	if low: low = mini(low, _lowest())
	if low and _gets_up: _get_up(seconds)
	if not low: _gets_up = false
	if low != was: player.tell()
	# Getting up from all fours comes first
	return jumps and not low and was != CRAWLS

# Nobody stands up into something, but with a step away from it, or later if they're on their way
func _get_up(seconds: float) -> void:
	_looks_up -= seconds
	if _looks_up > 0.0 or player.resting.seat: return
	_looks_up = LOOKS_UP
	var place := player.resting.place_to_stand()
	if not place:
		if not player.direction():
			me.warn("No room to stand up", Player.WARNS)
			_gets_up = false
	elif place.x == body.x and place.z == body.z and place.yaw == player.yaw: low = 0
	elif not player.direction() and not player.is_touching() and not player.errands.patting: player.resting.step_to(place, func() -> void: player.resting.seat = {})

# Whether there's room for their head, which gets ahead of their feet on the way down. They go back a little if that helps.
func has_room(seconds: float) -> bool:
	_head_ahead = move_toward(_head_ahead, Headroom.AHEAD[low], HEADS_GO * seconds)
	return not low or not body.grounded or Headroom.make_room(Here.land, player.things(), body, player.yaw, low, _head_ahead, GOES_BACK * seconds)

# How low they can get right here, with what they have. `asks` is whether they want to know why not any lower.
func _lowest(asks := false) -> int:
	if _in_air > LOW_IN_AIR or player.water.is_floating(): return 0
	var depth := Here.land.in_spring(body.x, body.y, body.z)
	if Here.land.terrain_height(body.x, body.z) < 0: depth = maxf(depth, -body.y)
	if depth > (CRAWLS_IN if me.animal.has_floatie else CROUCHES_IN): return 0
	var why := ""
	if depth > CRAWLS_IN: why = "Too deep to crawl"
	elif me.animal.has_floatie: why = "Your floatie is in the way"
	elif me.animal.has_lamp or player.is_busy() or me.angler.phase or me.thrower.phase: why = "You need both paws to crawl"
	elif asks and not Headroom.has_room(Here.land, player.things(), body, player.yaw, CRAWLS): why = "No room to crawl here"
	if not why: return CRAWLS
	if asks: me.warn(why, Player.WARNS)
	return CROUCHES
