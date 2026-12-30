class_name InWater
extends PlayerPart
# The player in water: how deep they are in it, and what happens to those who are out of their depth

# How deep the water can be for lying down in it, in metres
const LIES_IN := 0.05
# How fast they drift off a ledge until there's room to sink, in m/s
const DRIFT := 1.4
# How far above the sand they come back, in metres
const WASHED_UP := 0.5
# How long they're told that they can't swim for much longer, in seconds, and how hard they still jump in water up to their chin, as a
# part of the usual speed: about half as high
const TIRED_SECONDS := 4.0
const TIRED := "You're getting tired, swim back!"
# What the first time also says, which takes longer to read
const TIRED_FIRST := TIRED + " There are floaties by the docks."
const LEAPS_IN_WATER := 0.72

# How long they have been in deep water, in seconds, or below 0
var sinking := -1.0
# Whether they swam a moment ago, and know that they can't for much longer
var _swam := false
var _was_warned := false

# Whether the player's floatie carries them right now
func is_floating() -> bool:
	return me.animal.has_floatie and body.y <= -Movement.FLOAT_DEPTH and Here.land.terrain_height(body.x, body.z) < -Movement.FLOAT_DEPTH

# Whether it's too deep around the player to lie down, floating or not
func is_in_it() -> bool:
	if Here.land.in_spring(body.x, body.y, body.z) > LIES_IN: return true
	return is_floating() or (body.y < -LIES_IN and Here.land.terrain_height(body.x, body.z) < 0)

# Whether they swim without a floatie
func is_swimming() -> bool: return sinking < 0 and body.grounded and not me.animal.has_floatie and Movement.is_deep_at(Here.land, body.x, body.y, body.z)

# Whether their paws are all busy with that, or they are going under
func is_out_of_depth() -> bool: return sinking >= 0 or is_swimming()

# How deep the water is around them, in the sea or a spring, in metres
func _deep() -> float: return maxf(-body.y, Here.land.in_spring(body.x, body.y, body.z))

# How much of their speed is left, and how hard they jump, as parts of the usual ones
func slows() -> float: return 1.0 - Swimming.SLOWER * me.animal.swimming.tired() if _swam else 1.0
func leaps() -> float: return lerpf(1.0, LEAPS_IN_WATER, clampf(_deep() / Movement.WADE_DEPTH, 0.0, 1.0))

# After every step: for those who swim, or can't for any longer. Returns whether they go under from now on.
func swim() -> bool:
	if is_swimming():
		if not _swam: _drop_everything()
		_swam = true
		if me.animal.swimming.is_tired() and not _was_warned:
			_was_warned = true
			_warn()
			Sounds.play(&"tired")
	else:
		_swam = false
		# A jump doesn't get anyone out of there, but once they are, it's said again when they go back in while still tired
		if _was_warned and body.grounded:
			_was_warned = false
			for text: String in [TIRED, TIRED_FIRST]: me.tag.take_back(text)
	if not Movement.is_deep_at(Here.land, body.x, body.y, body.z) or me.animal.has_floatie or not me.animal.swimming.is_over(): return false
	sinking = 0.0
	body.grounded = false
	player.leave_plans()
	player.angling.let_go(player.flat())
	player.heading = null
	me.animal.stop_looping()
	return true

func _warn() -> void:
	if Learned.knows(&"tired"): me.warn(TIRED, TIRED_SECONDS)
	else: me.warn(TIRED_FIRST, NameTag.reading_time(TIRED_FIRST))
	Learned.master(&"tired")

# Both paws are needed for that
func _drop_everything() -> void:
	player.leave_plans()
	player.angling.let_go(player.flat())
	if player.emote_now(): player.stop_emote()

# Out of their depth: they struggle, go under, and wash up on the beach nearby
func sink(seconds: float) -> void:
	var land := Here.land
	controls.take_jump()
	sinking += seconds
	player.crouch.low = 0
	var target := -Movement.WADE_DEPTH - 0.04 - Poses.sink_depth(sinking, Movement.SINK_DEPTH - Movement.WADE_DEPTH)
	body.y += (target - body.y) * (1 - exp(-14 * seconds))
	if land.terrain_height(body.x, body.z) > -Movement.SINK_DEPTH:
		# Out to where the coast is further away
		var out_x := land.coast_distance(body.x + 1, body.z) - land.coast_distance(body.x - 1, body.z)
		var out_z := land.coast_distance(body.x, body.z + 1) - land.coast_distance(body.x, body.z - 1)
		var away := DRIFT * seconds / maxf(0.01, Exact.hypot(out_x, out_z))
		body.x += out_x * away
		body.z += out_z * away
	player.speed = 0.0
	if sinking < Poses.SINKING_GONE: return
	var from_x := body.x
	var from_z := body.z
	var shore := land.shore_near(from_x, from_z)
	sinking = -1.0
	me.animal.swimming.rest()
	body.stand()
	body.x = shore.x
	body.z = shore.z
	body.y = land.floor_height(shore.x, shore.z) + WASHED_UP
	body.grounded = false
	# Looking at the sea they came from
	player.yaw = atan2(from_x - shore.x, from_z - shore.z)
	player.tell()
