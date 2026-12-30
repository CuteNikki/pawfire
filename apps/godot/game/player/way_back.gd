class_name WayBack
extends PlayerPart
# Back to how it was before someone patted or hugged the player: to the same place, and on with what they did there

# After a pat or a hug, the moment before they go back to what they did, and how long going back may take, in seconds
const AFTERGLOW := 0.6
const BACK_SECONDS := 4.0
# And how long they wait for the server to say that a hug begins
const HUG_BEGINS := 2.0

# What they did before someone patted or hugged them, or before they got up for that: { x, y, z, yaw, emote, seed, left, on_seat }, the last
# one for a log or a bench
var before := {}

# What to go back to, which may be from before it all started
func remember() -> Dictionary:
	if before: return before
	var now := player.emote_now()
	var dance := me.animal.dance()
	return {
		x = body.x, y = body.y, z = body.z, yaw = player.heading if player.heading != null else player.yaw,
		emote = &"" if Animal.is_touch(now) or now == &"openArms" or not Animal.is_lasting(now) else now,
		seed = dance.seed_ if dance else -1, left = AFTERGLOW, on_seat = player.resting.sits_on_seat(),
	}

# Back to how it was before a pat or a hug, once that's over. Returns the spot to walk to, if that's elsewhere.
func go(seconds: float) -> Dictionary:
	if not before: return {}
	# Whoever lies down after it has picked a way to do that
	if Animal.is_lying(player.emote_now()):
		before = {}
		return {}
	if player.errands.patting or player.is_touching() or player.errands.hands or player.emote_now() == &"openArms":
		before.left = AFTERGLOW
		if player.is_calm: player.heading = null
		return {}
	before.left -= seconds
	if before.left > 0: return {}
	if before.on_seat and not player.emote_now():
		player.resting.sit_on(before)
		return {}
	var is_far := Exact.hypot(before.x - body.x, before.z - body.z) > Player.ARRIVED
	# There's no walking up onto a log
	var can_reach: bool = Surfaces.surface_at(Here.land, before.x, before.z, body.y, 0.0).height > before.y - Resting.SAME_HEIGHT
	if is_far and can_reach and before.left > -BACK_SECONDS: return before
	if not is_far and not before.get("has_room"):
		if not player.resting.looks: _find_room_again()
		return {}
	player.heading = before.yaw
	player.is_calm = true
	var resumes: bool = not is_far and before.emote and not player.emote_now()
	# Sitting down or dancing comes after turning around
	if resumes and absf(angle_difference(player.yaw, before.yaw)) > Player.TAP_AHEAD: return {}
	var was := before
	before = {}
	if not resumes: return {}
	var dance: Choreography = null
	if was.seed >= 0:
		for other: RemoteAvatar in player.others.values():
			var theirs := other.animal.dance()
			if theirs and theirs.seed_ == was.seed: dance = theirs
		if not dance: dance = Choreography.new(was.seed, session.now())
	player.act(was.emote, dance)
	return {}

# Someone else may be there by now
func _find_room_again() -> void:
	var what: StringName = before.emote
	before.has_room = true
	if not body.grounded or player.water.is_in_it() or (what != &"sit" and not Animal.is_lying(what)): return
	before.has_room = false
	var kinds: Array[StringName] = [what]
	if what != &"sit": kinds.append(&"sit")
	kinds.append(&"")
	player.resting.look_for(kinds, player.resting.resting_spots(before.yaw), func(kind: StringName, place: Dictionary) -> void:
		if not before: return
		before.has_room = true
		before.emote = kind if place else &""
		before.merge(place, true))
