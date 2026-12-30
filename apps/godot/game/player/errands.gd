class_name Errands
extends PlayerPart
# On the way to someone, to pat or hug them or to take food out of their paw. `PatSpots` knows from where that's possible.

# The most one of them can be above the other
const SAME_LEVEL := 0.6
# What whoever opens their arms whispers
const OFFERS: Array[String] = ["Hug?", "Hug? :3", "Wanna hug?"]
# How far apart those who hand over food are, and those who pat from the middle of the other's head, in metres
const APART: Dictionary[StringName, float] = { &"pat": 0.75, &"food": 0.95 }
# How far to turn past a head to pat it, as an arm only gets past its own head to the side
const PAT_TURN := 1.35
# How much time there is to walk to a place for a pat besides what that takes, or without getting any closer, in seconds
const PATS_LATE := 0.5
const GETS_CLOSER := 0.35
const GETS_ON := 0.3
# How long to wait for someone who may be on their way to pat them back, in seconds, and how fast those are at least, in m/s, and how
# straight they come, in radians
const WAITS_FOR_THEM := 1.2
const COMES_AT := 0.4
const COMES_FROM := 0.9
# How long it can take from when they stop until everyone sees them begin, in seconds
const BEGINS_IN := 0.4
# How far ahead to look where others are going, in seconds, and which ways there are about as long, in metres
const LOOKS_AHEAD := 0.6
const SAME_WAY := 0.3
const SEEN_LATE := 0.25
# How far away someone can be to get food out of their paw, in metres, and how long both face each other then
const ARMS_LENGTH := 1.25
const HANDING := 1.1
# Those who touch stand side by side as seen from the camera, or one would hide the other. At most this much of the way between
# them, from 0 to 1, goes towards the camera or away from it.
const IN_LINE := 0.05

# On the way to someone, to touch them: { touch, to, left }. For a pat also the places it's possible from, which are still to try, the way to
# the one it's trying, and how close it got to that and for how long it hasn't come any closer: { spots, path, closest, stuck }
var errand := {}
# Who they hand food to or get it from, and for how long they face each other: { other, left }
var hands := {}
# Whoever pats the player right now, or null
var patting: Avatar = null
# Which way they turn past those they pat, 1 or -1: towards the camera
var _pat_side := 1.0

# Walks up to whoever is there, to pat or hug them. Those who don't expect a hug see open arms first.
func touch(what: StringName) -> void: if player.neighbors.closest: _touch(what, player.neighbors.closest.id)

# The same with someone who may not be the closest, and says why if it can't be
func touch_someone(what: StringName, id: String) -> void:
	var whom: RemoteAvatar = player.others.get(id)
	if not player.is_playing or not whom: return
	if table.sits: me.warn("I have to get up first", Player.WARNS)
	elif errand or Animal.is_touch(player.emote_now()) or player.water.sinking >= 0: me.warn("Not right now", Player.WARNS)
	elif whom.animal.emote == &"hug": Ui.game.add_about(id, whom.called, "{name} is being hugged already", "error")
	elif not _is_close(whom, Neighbors.FAR): Ui.game.add_about(id, whom.called, "{name} is too far away", "error")
	else: _touch(what, id)

func _is_close(other: RemoteAvatar, most: float) -> bool:
	var here := me.at()
	var at := other.at()
	return Vector2(at.x - here.x, at.z - here.z).length() <= most and absf(at.y - here.y) <= SAME_LEVEL

# Open arms are for one player, and nobody else gets to hug them
func is_open(other: RemoteAvatar) -> bool: return other.animal.emote == &"openArms" and other.animal.other == session.you

func _touch(what: StringName, id: String) -> void:
	var whom: RemoteAvatar = player.others.get(id)
	if not player.is_playing or not whom or errand: return
	player.stop_walking()
	if what == &"hug" and not is_open(whom):
		if player.emote_now() == &"openArms":
			player.stop_emote()
			return
		player.choose(&"openArms")
		player.act(&"openArms", null, id)
		session.say(OFFERS.pick_random(), id)
		return
	var before := player.way_back.remember() if what == &"hug" or player.resting.sits_on_seat() else {}
	if Animal.is_lasting(player.emote_now()): player.stop_emote()
	player.way_back.before = before
	player.leave_plans(false, true, true, true)
	me.thrower.stop()
	errand = { touch = what, to = id, left = Player.ERRAND_SECONDS }
	if what == &"pat" and _bows_for_me(whom):
		errand.waits = WAITS_FOR_THEM
		errand.spots = _spots_to_pat(whom)
		if not _next_spot(whom): player.leave_plans(false, true)

# Two who open their arms for each other at the same moment both mean it, so one of them goes ahead: the same one on both screens
func meet() -> void:
	if errand or player.emote_now() != &"openArms": return
	var id := me.animal.other
	var other: RemoteAvatar = player.others.get(id)
	if other and is_open(other) and session.you < id: _touch(&"hug", id)
	# Nobody is left to hug, or they lost the connection and came back as someone else
	elif id and not other: player.stop_emote()

func go_on(goes: Vector2, seconds: float) -> Vector2:
	errand.left -= seconds
	var other: RemoteAvatar = player.others.get(errand.to)
	if not other: errand = {}
	elif errand.has("path"): return _go_to_pat(other, seconds)
	else:
		var spot := _place_beside(other, errand.touch)
		# Something is in the way, so from here, if a paw gets there
		if errand.left <= 0:
			if errand.touch == &"pat" and spot.distance_to(player.flat()) > PatSpots.FURTHER: errand = {}
			else: _finish()
		elif Vector2(spot.x - body.x, spot.y - body.z).length() < Player.ARRIVED: _finish()
		else: return player.towards(spot.x, spot.y)
	return goes

# Where to stand to touch someone, coming from where the player is
func _place_beside(other: RemoteAvatar, what: StringName) -> Vector2:
	var root := Vector2(other.at().x, other.at().z)
	var top := other.animal.head_top()
	var head := Vector2(top.x, top.z) if what == &"pat" else root
	var way := Vector2(body.x, body.z) - head
	# With room for both heads, or from right where they are if that's closer
	var apart: float = clampf(way.length(), Animal.HUGS_FROM, Pats.stands_to_hug(me.animal, other.animal)) if what == &"hug" else APART[what]
	way = way.normalized() if way.length_squared() >= 1e-6 else Vector2(0, 1)
	var to_camera := Vector2(sin(orbit.yaw), cos(orbit.yaw))
	var across := Vector2(to_camera.y, -to_camera.x)
	var in_line := clampf(way.dot(to_camera), -IN_LINE, IN_LINE)
	# Those who lie down take up the room on one side of their head
	var lies := what == &"pat" and Animal.is_lying(other.animal.emote)
	var rest := (head - root).normalized()
	var free := rest.dot(across) if lies else 0.0
	var side := -1.0 if (free if absf(free) > IN_LINE else way.dot(across)) < 0 else 1.0
	way = to_camera * in_line + across * side * sqrt(1 - in_line ** 2)
	if lies:
		# Not on top of the rest of them
		var behind := way.dot(rest)
		if behind < 0: way = (way - rest * behind).normalized()
	return way * apart + head

# Walks to where someone can be patted from. Whoever doesn't get there does it from where they are if a paw still reaches, or tries
# another place, and lets it be if there's none.
func _go_to_pat(other: RemoteAvatar, seconds: float) -> Vector2:
	# Those who are being patted by them do it from right where they are
	if other.animal.emote == &"pat" and other.animal.other == session.you:
		_finish()
		return Vector2.ZERO
	# When both are on their way to each other, only one of them walks, or they'd go around in circles: whoever was first, if that's clear
	if errand.waits > 0.0 and (session.you < String(errand.to) or not errand.get("walks")):
		var comes := _comes_here(other)
		if comes or (errand.get("waited") and errand.stood < BEGINS_IN):
			errand.waits -= seconds
			errand.stood = 0.0 if comes else errand.stood + seconds
			errand.waited = true
			return Vector2.ZERO
	errand.walks = true
	if errand.get("waited"):
		errand.waited = false
		errand.spots = _spots_to_pat(other)
		if not _next_spot(other):
			player.leave_plans(false, true)
			return Vector2.ZERO
	var path: PackedVector2Array = errand.path
	if _is_taken(Vector2(other.at().x, other.at().z) + path[-1], other) and not _next_spot(other):
		player.leave_plans(false, true)
		return Vector2.ZERO
	path = errand.path
	var spot := Vector2(other.at().x, other.at().z) + path[0]
	player.hops = float(path.size() == 1 and PatSpots.hops(Here.land, player.things(), body, spot, other.at().y))
	if not body.grounded: return player.towards(spot.x, spot.y)
	var far := spot.distance_to(player.flat())
	if far < (Player.ARRIVED if path.size() == 1 else AtFire.ELBOW_ROOM / 2.0):
		if path.size() == 1:
			_finish()
			return Vector2.ZERO
		errand.path = path.slice(1)
		errand.closest = INF
	errand.stuck = 0.0 if far < errand.closest - GETS_ON * seconds else errand.stuck + seconds
	errand.closest = minf(errand.closest, far)
	if errand.stuck > GETS_CLOSER or errand.left <= 0.0:
		if PatSpots.is_close_enough(Here.land, player.things(), body, me.animal, other.animal): _finish()
		elif not _next_spot(other): player.leave_plans(false, true)
		return Vector2.ZERO
	return player.towards(spot.x, spot.y)

func _spots_to_pat(whom: RemoteAvatar) -> Array[PackedVector2Array]:
	var places := PackedVector2Array()
	for other: RemoteAvatar in player.others.values(): if other != whom: places.append(Vector2(other.at().x, other.at().z))
	return PatSpots.find(Here.land, player.things(), body, me.animal, whom.animal, places)

# On to the next place to pat someone from, if there's one left
func _next_spot(other: RemoteAvatar) -> bool:
	if not errand.spots: return false
	errand.path = errand.spots.pop_front()
	errand.closest = INF
	errand.stuck = 0.0
	var from := player.flat() - Vector2(other.at().x, other.at().z)
	errand.left = PATS_LATE
	for spot: Vector2 in errand.path:
		errand.left += from.distance_to(spot) / Movement.WALK_SPEED * 2.0
		from = spot
	return true

# Whether someone else gets to a place first, by where they're going
func _is_taken(spot: Vector2, whom: Avatar) -> bool:
	var own := spot.distance_to(player.flat())
	for id: String in player.others:
		var other := player.others[id]
		if other == whom: continue
		var at := Vector2(other.at().x, other.at().z)
		var far := at.distance_to(spot)
		var goes := at + Vector2(sin(other.animal.rotation.y), cos(other.animal.rotation.y)) * minf(far, other.pose.speed * LOOKS_AHEAD)
		if goes.distance_to(spot) > PatSpots.ELBOW_ROOM: continue
		# They're further by now than what's seen of them
		far -= other.pose.speed * SEEN_LATE
		if far < own - SAME_WAY or (far < own + SAME_WAY and id < session.you): return true
	return false

func _comes_here(other: RemoteAvatar) -> bool:
	return other.pose.speed > COMES_AT and absf(other.animal.way_to(me.at())) < COMES_FROM

# Whether someone bows for a pat. Those who lie don't.
func _bows_for_me(other: Avatar) -> bool: return other.animal.can_bow()

# Arrived. A hug starts once the server says so, for both at once.
func _finish() -> void:
	var done := errand
	errand = {}
	if not done: return
	player.halt()
	player.tell()
	if done.touch == &"food":
		session.accept(done.to)
		return
	if done.touch == &"hug" and player.way_back.before: player.way_back.before.left = WayBack.HUG_BEGINS
	var times := player.count_of(done.touch)
	if done.touch == &"pat": me.animal.play(&"pat", null, done.to, times)
	session.touch(String(done.touch), done.to, times)

# Takes what the neighbor offers, and walks up to them for that if they aren't close enough yet
func accept_food() -> void:
	var other: RemoteAvatar = player.others.get(player.neighbors.closest.get("id", ""))
	if not other or not player.neighbors.closest.treat or errand: return
	player.stop_walking()
	errand = { touch = &"food", to = player.neighbors.closest.id, left = Player.ERRAND_SECONDS }
	if Exact.hypot(other.pose.x - body.x, other.pose.z - body.z) < ARMS_LENGTH: _finish()
	elif Animal.is_lasting(player.emote_now()):
		var before := player.way_back.remember() if player.resting.sits_on_seat() else {}
		player.stop_emote()
		player.way_back.before = before

# Those who hand something over look at each other for a moment
func hand_over(other: String) -> void: hands = { other = other, left = HANDING }

func hand_on(seconds: float) -> void:
	if not hands: return
	hands.left -= seconds
	if hands.left <= 0: hands = {}

# The way to face to see whoever the player is busy with, or null
func facing() -> Variant:
	var emote := player.emote_now()
	if (me.angler.is_fishing or player.shows) and emote != &"sit":
		# A catch is for everyone to see, which is where the camera is
		if player.shows: return orbit.yaw
		return atan2(me.angler.spot.x - body.x, me.angler.spot.z - body.z)
	# Whoever bows for a paw stays the way they are
	if patting and (not emote or emote == &"dance") and not errand and not me.animal.can_bow():
		return atan2(patting.at().x - body.x, patting.at().z - body.z)
	var id: String = errand.get("to", hands.get("other", me.animal.other if Animal.is_touch(emote) or emote == &"openArms" else ""))
	var other: RemoteAvatar = player.others.get(id)
	if not other: return null
	var pats: bool = errand.get("touch", emote) == &"pat"
	if pats and _bows_for_me(other): pats = false
	var at := other.animal.head_top() if pats else other.at()
	var way := atan2(at.x - body.x, at.z - body.z)
	if not pats: return way
	if errand: _pat_side = -1.0 if angle_difference(way, orbit.yaw) < 0 else 1.0
	return way + PAT_TURN * _pat_side
