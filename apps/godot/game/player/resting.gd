class_name Resting
extends PlayerPart
# Where the player's own character sits and lies down: it looks for a place with room for all of them, goes there, and makes room for
# others who had the same idea. `Seats` and `RestingSpots` know which places there are.

# How close is close enough on a log or a bench, which are narrow, and how much higher than that they hop to get there, in metres
const ARRIVED_UP := 0.012
const HOPS_OVER := 0.25
# How close they get to it before that, in metres
const BEFORE_HOP := 0.3
# Turned this far, in radians, they face the same way already
const SAME_WAY_ROUND := 0.03
# How often those who lie or sit look whether somebody is in them, and how close together two begin at the same time, in seconds
const LOOKS_BESIDE := 0.5
const SAME_MOMENT := 0.7
# Whoever has been standing for so long, in seconds, steps away from what they are in
const STANDS_STILL := 0.25
# For how long at most they look for a place to lie or sit in each frame, in millionths of a second
const LOOKS_FOR := 1000
# Two heights closer than this, in metres, are the same
const SAME_HEIGHT := 0.05
# How long it says that there's no room, in seconds
const NO_SEAT := 2.5

# The place they're about to sit down at, or to cook: { x, z, yaw, left, arrive }
var seat := {}
var _looked_beside := 0.0
# For how long they have been standing where they are, in seconds, up to where they step aside
var stands_for := 0.0
# The place they look for right now: { kinds, spots, then }
var looks := {}
# What was found out about where they turn to while they sit or lie: { asked, yaw }
var room := {}
var seats := Seats.new()

# Lies down or sits where all of them has room, with a step or a turn for that if it takes one. Without that they sit instead of lying
# down, or stay as they are.
func rest(what: StringName) -> void:
	var now := player.emote_now()
	var free := find_free_seat() if what == &"sit" else {}
	if free:
		sit_on(free)
		return
	var spots := resting_spots(player.yaw)
	if Animal.is_lying(now) and what != &"sleep" and Animal.is_lying(what):
		# Over onto the next side that has room
		var sides: Array[StringName] = []
		for i in Looks.LYING.size():
			sides.append(what)
			what = StringName(Looks.lie_down(String(what)))
		look_for(sides, spots, func(side: StringName, place: Dictionary) -> void:
			if place: player.act(side)
			else: me.warn("No room to roll over", Player.WARNS), true)
		return
	var kinds: Array[StringName] = [what]
	if Animal.is_lying(what) and not now: kinds.append(&"sit")
	look_for(kinds, spots, func(kind: StringName, place: Dictionary) -> void:
		if kind != what or not place: me.warn("No room to sit here" if what == &"sit" else "No room to lie down here", Player.WARNS)
		if place: _settle_at(place, kind))

func can_sit() -> bool:
	var emote := player.emote_now()
	var is_occupied: bool = player.is_busy() or me.angler.phase or player.has_plans() or player.way_back.before or table.sits or player.water.is_out_of_depth() or player.flight.phase
	return player.is_playing and body.grounded and not is_occupied and not player.is_touching() and emote != &"sit" and not Animal.is_lying(emote)

# Where to sit on a log, on a bench or in warm water, for those who have nothing else to do: { x, y, z, yaw }, or empty
func find_free_seat(micro := INF) -> Dictionary:
	if not can_sit(): return {}
	# Anywhere in the water does, and that's offered in the middle of it
	for spring in Here.land.springs:
		if player.water.is_in_it() and Exact.hypot(body.x - spring.x, body.z - spring.z) < Spot.SPRING.radius: return { x = spring.x, y = spring.water, z = spring.z }
	return seats.find(Here.land, player.things(), body, me.animal, _all_others(), micro)

# Has them look around for the closest place that has room for the first of `kinds` that finds one, and then calls `then` with that one and
# the place, or with an empty one. That goes on for a few frames if it isn't easy, and ends if they do something else meanwhile. Whoever
# `stays` only gets the place where they are.
func look_for(kinds: Array[StringName], spots: RestingSpots, then: Callable, stays := false) -> void:
	looks = { kinds = kinds, spots = spots, then = then, stays = stays, frame = Engine.get_process_frames() }
	_begin_to_look()

func _begin_to_look() -> void:
	var spots: RestingSpots = looks.spots
	var kind: StringName = looks.kinds[0]
	if looks.stays:
		spots.look_right_here(kind)
		return
	# On an edge with their legs over it, if there's one
	var edge := Edges.seat_nearby(body.place(), spots.yaw) if kind == &"sit" else {}
	if edge and spots.fits(kind, edge): _found(edge)
	else: spots.look_for(kind)

func look_on() -> void:
	if not looks: return
	# What they had to look around for counts as well, if that was in this frame
	var ends: int = Time.get_ticks_usec() + LOOKS_FOR - (looks.spots.looked_around_for if looks.frame == Engine.get_process_frames() else 0)
	while looks:
		var left := ends - Time.get_ticks_usec()
		if left <= 0 or not (looks.spots as RestingSpots).go_on(left): return
		var place: Dictionary = looks.spots.found
		if place or looks.kinds.size() == 1:
			_found(place)
			return
		looks.kinds.pop_front()
		_begin_to_look()

func _found(place: Dictionary) -> void:
	var done := looks
	looks = {}
	done.then.call(done.kinds[0], place)

# Without anything to do there they only stand there
func _settle_at(place: Dictionary, what: StringName) -> void:
	if not what:
		player.stop_emote()
		seat = { x = place.x, z = place.z, yaw = place.yaw, left = Player.ERRAND_SECONDS, arrive = func() -> void: seat = {} }
		return
	if Exact.hypot(place.x - body.x, place.z - body.z) <= Player.ARRIVED and absf(angle_difference(player.yaw, place.yaw)) < SAME_WAY_ROUND:
		player.act(what)
		return
	player.stop_emote()
	step_to(place, player.act.bind(what))

# Onto a log or a bench, and to nowhere if they don't get there
func sit_on(place: Dictionary) -> void:
	if Animal.is_lasting(player.emote_now()): player.stop_emote()
	player.leave_plans(false, false, true, true)
	player.offers.go_away()
	seat = { x = place.x, y = place.y, z = place.z, yaw = place.yaw, left = Player.ERRAND_SECONDS, arrive = player.act.bind(&"sit") }

# On the way to a seat that someone else just sat down on, or on the same one at the same moment: next to them, or off it if that's full
func _sit_elsewhere() -> void:
	var others := _all_others()
	var free := seats.find(Here.land, player.things(), body, me.animal, others)
	if free:
		sit_on(free)
		return
	var down := Seats.way_down(Here.land, player.things(), body, others)
	if Animal.is_lasting(player.emote_now()): player.stop_emote()
	seat = {}
	if down and _is_on_seat(): step_to(down, func() -> void: seat = {})

func step_to(place: Dictionary, then: Callable) -> void:
	seat = { x = place.x, z = place.z, yaw = place.yaw, left = Player.ERRAND_SECONDS, arrive = then }

func go_on(goes: Vector2, seconds: float) -> Vector2:
	var to := seat
	to.left -= seconds
	var is_far := Exact.hypot(to.x - body.x, to.z - body.z) > (ARRIVED_UP if to.has("y") else Player.ARRIVED)
	if is_far: goes = player.towards(to.x, to.z)
	player.heading = to.yaw
	player.is_calm = true
	if to.has("y"):
		if _all_others().any(func(other: Animal) -> bool: return other.emote == &"sit" and Seats.is_at(other, to)):
			_sit_elsewhere()
			return Vector2.ZERO
		# From right in front of it, also at the end of a log, and only as high as it takes
		var way := Vector2(to.x, to.z) - player.flat()
		var is_there := way.length() <= PatSpots.HOPS_FROM or Movement.free_way(Here.land, body, way.normalized(), BEFORE_HOP, player.things()) < BEFORE_HOP
		if body.grounded and to.y - body.y > Movement.PROP_STEP and is_there: player.hops = sqrt((to.y - body.y + HOPS_OVER) / Movement.JUMP_HEIGHT)
		if not body.grounded or absf(to.y - body.y) > SAME_HEIGHT:
			if to.left <= 0: seat = {}
			return goes
	if to.left <= 0 or (not is_far and absf(angle_difference(player.yaw, to.yaw)) < Player.TAP_AHEAD): to.arrive.call()
	return goes

func _is_on_seat() -> bool:
	Surfaces.ground_at(Here.land, body.x, body.z, body.y, Movement.PROP_STEP)
	return Surfaces.under != null and Surfaces.under.kind in Seats.KINDS

func sits_on_seat() -> bool: return player.emote_now() == &"sit" and body.grounded and _is_on_seat()

func _all_others() -> Array[Animal]:
	var others: Array[Animal] = []
	for other: RemoteAvatar in player.others.values(): others.append(other.animal)
	return others

func places_of_others() -> Array[Vector3]:
	var places: Array[Vector3] = []
	for other: RemoteAvatar in player.others.values(): places.append(other.at())
	return places

# Where whoever is low can stand up, which is mostly right there, or nowhere if there's something above them all around
func place_to_stand() -> Dictionary:
	return RestingSpots.new(Here.land, player.things(), body, player.yaw, me.animal).find(&"rise")

func resting_spots(way: float) -> RestingSpots:
	var others: Array[Animal] = []
	var soon := PackedVector3Array()
	for other: RemoteAvatar in player.others.values():
		others.append(other.animal)
		var faces := other.animal.rotation.y
		if other.pose.speed > Errands.COMES_AT: soon.append(other.animal.position + Vector3(sin(faces), 0.0, cos(faces)) * other.pose.speed * Errands.LOOKS_AHEAD)
	return RestingSpots.new(Here.land, player.things(), body, way, me.animal, others, soon)

# When two lie down in the same place at once, whoever came second sits up, or whose name comes later if nobody can tell
func give_way(seconds: float) -> void:
	_looked_beside -= seconds
	if _looked_beside > 0: return
	_looked_beside = LOOKS_BESIDE
	var emote := player.emote_now()
	if looks or table.sits or not body.grounded or player.water.is_in_it() or player.is_busy() or (emote != &"sit" and not Animal.is_lying(emote)): return
	for id: String in player.others:
		var other := player.others[id].animal
		if other.emote != &"sit" and not Animal.is_lying(other.emote): continue
		if not RestingSpots.are_in_each_other(me.animal, other): continue
		var before := other.emote_seconds - me.animal.emote_seconds
		# The other one may believe the same about them
		var is_stuck := minf(other.emote_seconds, me.animal.emote_seconds) > SAME_MOMENT + LOOKS_BESIDE * 4
		if absf(before) > SAME_MOMENT and not is_stuck:
			if before < 0: continue
		elif session.you < id: continue
		if _is_on_seat():
			_sit_elsewhere()
			return
		# Where there's no room to sit they stand beside them
		look_for([&"sit", &""], resting_spots(player.yaw), func(kind: StringName, place: Dictionary) -> void:
			if place: _settle_at(place, kind)
			else: player.stop_emote())
		return

# Whoever has come to a stop against a post, a trunk or a wall takes half a step back, or their head would be in it. How far they can
# walk is the same as ever.
func step_aside(seconds: float, goes_on: bool) -> void:
	var emote := player.emote_now()
	if goes_on or player.speed > 0.0 or not body.grounded or player.water.is_in_it():
		stands_for = 0.0
		return
	if stands_for >= STANDS_STILL: return
	stands_for += seconds
	if stands_for < STANDS_STILL: return
	if looks or seat or player.errands.errand or player.way_back.before or player.errands.hands or player.errands.patting or player.is_touching() or player.is_busy() or table.sits: return
	if emote == &"sit" or Animal.is_lying(emote): return
	look_for([RestingSpots.ASIDE_FROM], RestingSpots.new(Here.land, player.things(), body, player.yaw, me.animal), func(_kind: StringName, place: Dictionary) -> void:
		if place and Exact.hypot(place.x - body.x, place.z - body.z) > Player.ARRIVED:
			seat = { x = place.x, z = place.z, yaw = player.yaw, left = Player.ERRAND_SECONDS, is_aside = true, arrive = func() -> void: seat = {} })
	looks.is_aside = true

# The closest to `way` that whoever sits or lies has room to turn to
func room_to_turn(way: float) -> float:
	if absf(angle_difference(player.yaw, way)) <= SAME_WAY_ROUND: return way
	if not room or minf(absf(angle_difference(room.asked, way)), absf(angle_difference(room.yaw, way))) > SAME_WAY_ROUND:
		room = { asked = way, yaw = way, spots = resting_spots(player.yaw), is_known = false }
		room.spots.look_where_to_turn(player.emote_now(), way)
	if not room.is_known:
		if not room.spots.go_on(LOOKS_FOR): return player.yaw
		room.is_known = true
		room.yaw = room.spots.found.yaw
	return room.yaw
