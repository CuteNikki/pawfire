class_name Player
extends RefCounted
# What the player's own character does: walking, turning, going up to others and back, sitting down, flying, going under, and
# everything there is to do right here (game.ts). `World` calls it every frame.

# How high the camera looks at, in metres: at those who stand, sit or lie down
const EYE_HEIGHT := 0.85
const EYES_SIT := 0.72
const EYES_LIE := 0.42
# And at those who crouch or are on all fours
const EYES_LOW: Array[float] = [EYE_HEIGHT, 0.68, 0.52]
# How fast those sneak and crawl, in m/s
const LOW_SPEEDS: Array[float] = [Movement.WALK_SPEED, 1.4, 0.8]
const CROUCHES := 1
const CRAWLS := 2
# How long the button is held until someone who crouches gets down on all fours, in seconds
const CRAWLS_AFTER := 0.4
# How deep water can be for either, in metres, where whoever has a floatie stands up sooner to swim, and how long someone can be in the air without getting up, in seconds
const CROUCHES_IN := 0.25
const CRAWLS_IN := 0.06
const LOW_IN_AIR := 0.25
# How fast heads get ahead of the feet on the way down, and how fast those go back who have something in front of it, in m/s, and how
# often to look whether there's room to stand up, in seconds
const HEADS_GO := 1.5
const GOES_BACK := Movement.SLIP_SPEED
const LOOKS_UP := 0.1
# How close someone has to be to do something together, in metres, and how far they can go before that ends
const NEAR := 2.5
const FAR := 3.0
# The most one of them can be above the other
const SAME_LEVEL := 0.6
# Whoever is put further away than this, in metres, is there at once instead of the camera gliding over
const LEAP := 5.0
# How quickly those who fly get to their speed, and stop
const FLIGHT_EASE := 7.0
# The same for up and down, where there's nothing around to see it coming, and how fast that is in a hurry, in m/s
const LIFT_EASE := 5.0
const LIFT_FAST := 18.0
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
# How close is close enough, in metres, from where on it slows down, and how long it tries to get there, in seconds
const ARRIVED := 0.04
const SLOW_DOWN := 0.4
# The same on a log or a bench, which are narrow, and how much higher than that they hop to get there, in metres
const ARRIVED_UP := 0.012
const HOPS_OVER := 0.25
# How close they get to it before that, in metres
const BEFORE_HOP := 0.3
const ERRAND_SECONDS := 1.8
# How deep the water can be for lying down in it, in metres
const LIES_IN := 0.05
# How far away someone can be to get food out of their paw, in metres, and how long both face each other then
const ARMS_LENGTH := 1.25
const HANDING := 1.1
# Turned this far, in radians, they face the same way already
const SAME_WAY_ROUND := 0.03
# How often those who lie or sit look whether somebody is in them, and how close together two begin at the same time, in seconds
const LOOKS_BESIDE := 0.5
# Whoever has been standing for so long, in seconds, steps away from what they are in
const STANDS_STILL := 0.25
# For how long at most they look for a place to lie or sit in each frame, in millionths of a second
const LOOKS_FOR := 1000
const SAME_MOMENT := 0.7
# Those who touch stand side by side as seen from the camera, or one would hide the other. At most this much of the way between
# them, from 0 to 1, goes towards the camera or away from it.
const IN_LINE := 0.05
# Two heights closer than this, in metres, are the same
const SAME_HEIGHT := 0.05
# After a pat or a hug, the moment before they go back to what they did, and how long going back may take, in seconds
const AFTERGLOW := 0.6
# And how long they wait for the server to say that a hug begins
const HUG_BEGINS := 2.0
const BACK_SECONDS := 4.0
# Turning without a hurry: at most so many radians a second, less with `CALM_SLOWS` times the rest of the way
const CALM_SPEED := 3.2
const CALM_SLOWS := 4.0
const CALM_EASE := 12.0
# Tapping a direction turns on the spot, as a small push on a stick would, and holding it walks: how long a tap may take, in
# seconds, and how close, in radians, is facing that way already
const TAP_SECONDS := 0.14
const TAP_AHEAD := 0.2
# How far a stick has to be pushed to walk, rather than only turn around
const LEAN := 0.4
# How fast they drift off a ledge until there's room to sink, in m/s
const DRIFT := 1.4
# How far above the sand they come back, in metres
const WASHED_UP := 0.5
# How long they're told that they can't swim for much longer, in seconds, and how hard they still jump in water up to their chin, as a
# part of the usual speed: about half as high
const TIRED_SECONDS := 4.0
const LEAPS_IN_WATER := 0.72
# From how far away someone goes to the fire to cook, where they stand for that, and how far from others, in metres
const COOK_OFFERED := 3.0
const COOK_AT := 1.5
const ELBOW_ROOM := 0.6
# The same for those who sit on a log or a bench that faces it, except for the outer ring of logs, as the inner one is in the way there, and
# to light it, which the camp only lets them do close by, in metres
const COOK_SEATED := 5.5
const KINDLES_SEATED := Cooking.KINDLE_REACH - 0.1
# How many spots around the fire there are from the closest one on, and how far apart they are, in radians
const BESIDE_FIRE := 13
const BESIDE_TURN := 0.45
# How high above the ground at the fire that's offered, above the food what there is to do with it, and above a table, in metres
const ABOVE_FIRE := 1.15
const ABOVE_FOOD := 0.15
const ABOVE_TABLE := 0.95
const ABOVE_TABLE_STANDS := 1.45
# How far ahead there may be fish, in metres, the best distance first
const CASTS: Array[float] = [3.4, 2.8, 4.0, 2.3, 4.6, 5.2]
# Where there may be water to throw something into: straight ahead first, and then further and further to the sides
const AROUND: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]
# The highest above the sea that someone can throw something back from, and how high above the water that's offered, in metres
const THROWS_FROM := 4.0
const ABOVE_WATER := 0.3
# How far around its middle something can still be seen next to what there is to do with it, in metres, whose upper end is where
# that is offered: usually, and for something larger
const SEEN := 0.3
const MEALS: Array[StringName] = [&"eat", &"takeOff", &"takeOffDone", &"takeOffBurning"]
const SEEN_LARGE := { &"sit": ABOVE_SEAT, &"takeFloatie": 0.55, &"returnFloatie": 0.55, &"kindle": 0.5, &"cook": 0.5, &"cookCatch": 0.5, &"play": 0.4 }
# How long it says why something doesn't work, in seconds
const WARNS := 2.0
const NO_SEAT := 2.5
# How close to the rack of floaties someone can reach it, also from beside it, and how close it comes before the water around it. How
# high above it that's offered, and how much higher or lower they can be.
const RACK_REACH := 2.6
const RACK_FIRST := 1.7
const RACK_TOP := 1.55
const RACK_HIGH := 1.6
# How high above a log or a bench it's offered to sit there, and above the water of a hot spring, in metres
const ABOVE_SEAT := 0.35
# Between which offers it waits a moment, and for how long, in seconds
const CALM_OFFERS: Array[StringName] = [&"", &"sit", &"cook", &"cast"]
const OFFER_STAYS := 0.2
# How often it looks for snow within reach, in seconds
const SNOW_SEEN := 0.25
const PROUD := Angler.PROUD
# How far whoever still walks as they choose something has to turn for that to be a new way, in radians
const TURNS_AWAY := 0.6
# Whoever is faster than this is on their way, in m/s
const SPEED_ASLEEP := 0.05

var session: Session
var world: World
var me: Avatar
var orbit: OrbitCamera
var controls: Controls
var table: AtTable

var body := Body.new()
var yaw := 0.0
var speed := 0.0
var is_playing := false
var is_hidden := false
# Where they turn to on the spot, or null: quickly after a tap of a direction, calmly after a pat or a hug
var heading: Variant = null
var is_calm := false
# How long they have been in deep water, in seconds, or below 0
var sinking := -1.0
# Whether they swam a moment ago, and know that they can't for much longer
var _swam := false
var _was_warned := false
# Whether they fly, as those who look after the game can (&"up"), or are on their way down from that (&"landing")
var flight := &""
# How much longer they have their paws in the snow, in seconds, and stay where they are
var scooping := 0.0
# Whether they show what they just caught to the camera
var shows := false
# Who offers the player something to eat, and until when
var treat := {}
# While this is on, the neighbor stays the same for as long as they're close
var keeps_neighbor := false
var neighbor := {}
var offer := {}

# On the way to someone, to touch them: { touch, to, left }. For a pat also the places it's possible from, which are still to try, the way to
# the one it's trying, and how close it got to that and for how long it hasn't come any closer: { spots, path, closest, stuck }
var _errand := {}
# How hard they hop onto something on the way, as a part of a jump, or 0
var _hops := 0.0
# The place they're about to sit down at, or to cook: { x, z, yaw, left, arrive }
var _seat := {}
# What they did before someone patted or hugged them, or before they got up for that: { x, y, z, yaw, emote, seed, left, on_seat }, the last
# one for a log or a bench
var _before := {}
var _looked_beside := 0.0
# For how long they have been standing where they are, in seconds, up to where they step aside
var _stands_for := 0.0
# The place they look for right now: { kinds, spots, then }
var _looks := {}
# What was found out about where they turn to while they sit or lie: { asked, yaw }
var _room := {}
# Who they hand food to or get it from, and for how long they face each other: { other, left }
var _hands := {}
var _patting: Avatar = null
# Which way they turn past those they pat, 1 or -1: towards the camera
var _pat_side := 1.0
# How fast they turn when they're calm, in radians a second
var _spin := 0.0
# How low they are, see `Pose.low`, for how long the button for that has been held, and for how long they have been in the air
var _low := 0
var _held_low := -1.0
# Whether they doze, which `Drowsy` finds out
var dozes := false
var _in_air := 0.0
# How far ahead of their feet their head is, whether they would like to stand up as soon as there's room, and how soon to look for that
var _head_ahead := 0.0
var _gets_up := false
var _looks_up := 0.0
var _ran := false
# How they turn around while they sit or lie
var _scoots := Scoots.new()
# Where they still walked as they chose something to do, or nowhere
var _walked_on := Vector2.ZERO
var _tap_keys := 0
var _tap_left := 0.0
var _drift := Vector3.ZERO
var _counts: Dictionary[StringName, int] = {}
var _snow_seen := 0.0
var _seats := Seats.new()
# Where they would sit if they take the offer to, see `Seats`
var _free_seat := {}
# The one that's offered, which is where they sit down, even if they couldn't find it again right now
var _offered_seat := {}
# The same for where they would fish
var _offered_fish := Vector2.INF
# For how long something else would have been offered, in seconds. INF once they have taken it, as it goes away right then.
var _unsettled := 0.0
var _pose := Pose.new()
var _intent := Intent.new()
var _others: Dictionary[String, RemoteAvatar]:
	get: return world.others

func _init(its_world: World) -> void:
	world = its_world
	session = world.session
	me = world.me
	orbit = world.orbit
	controls = world.controls
	table = world.table

# Where they are now. It's the same Pose every time.
func pose() -> Pose:
	_pose.x = body.x
	_pose.y = body.y
	_pose.z = body.z
	_pose.yaw = yaw
	_pose.speed = speed
	_pose.grounded = body.grounded
	_pose.flies = flight == &"up"
	_pose.low = _low
	_pose.dozes = dozes
	return _pose

func tell() -> void: session.tell_pose(pose(), true)
func emote_now() -> StringName: return me.animal.emote
func is_touching() -> bool: return not _errand.is_empty() or Animal.is_touch(emote_now())
# Whether there's something in their paws that goes on while they sit down
func is_busy() -> bool: return me.angler.is_fishing or me.skewer.phase != &""

# Whether they only stand, sit or lie there, with nothing to do, see `Drowsy`
func can_doze() -> bool:
	var emote := emote_now()
	var rests := emote == &"" or emote == &"sit" or (Animal.is_lying(emote) and emote != &"sleep")
	if not is_playing or not rests or _low or speed > SPEED_ASLEEP or not body.grounded or flight or sinking >= 0 or (is_in_water() and me.place_kind() != &"spring"): return false
	if _patting or not _errand.is_empty() or not _seat.is_empty() or not _hands.is_empty() or table.sits: return false
	if is_busy() or me.angler.phase or me.thrower.phase or me.is_typing or me.talks: return false
	return not me.animal.is_patted() and not me.animal.is_burning()

# Where the camera looks at
func eyes(low_as := -1.0) -> Vector3:
	var emote := emote_now()
	var high := low_as if low_as >= 0 else (EYES_LIE if Animal.is_lying(emote) else (EYES_SIT if emote == &"sit" else EYES_LOW[_low]))
	# The camera doesn't go under with them
	return Vector3(body.x, (body.y if sinking < 0 else maxf(body.y, -Movement.WADE_DEPTH)) + high, body.z)

# Puts them somewhere, standing still
func move_to(to: Pose) -> void:
	body.stand()
	body.x = to.x
	body.y = to.y
	body.z = to.z
	body.grounded = to.grounded
	yaw = to.yaw
	speed = 0.0
	_low = 0
	sinking = -1.0
	_seat = {}
	_looks = {}
	_before = {}
	heading = null

# Drops everything they were about to do by themselves
func leave_plans(keeps_errand := false, keeps_before := false, keeps_heading := false, keeps_hands := false) -> void:
	_seat = {}
	_looks = {}
	if not keeps_errand: _errand = {}
	if not keeps_before: _before = {}
	if not keeps_heading: heading = null
	if not keeps_hands: _hands = {}

func _halt() -> void:
	speed = 0.0
	body.vx = 0.0
	body.vz = 0.0

# Where they walk, or nowhere. A key that's still held from before they chose something else doesn't count until it's let go of, or it
# would end that at once.
func _direction() -> Vector2:
	var pushed := controls.direction()
	if _walked_on and pushed and absf(pushed.angle_to(_walked_on)) < TURNS_AWAY: return Vector2.ZERO
	_walked_on = Vector2.ZERO
	return pushed

func _stop_walking() -> void: _walked_on = controls.direction()

# --- Emotes

func _count_of(emote: StringName) -> int:
	_counts[emote] = wrapi(_counts.get(emote, randi()) + 1, 0, Protocol.SEEDS)
	return _counts[emote]

# The number of a dance with all moves in it
static func _mixed_dance() -> int: return Protocol.DANCE_MOVES.size() + randi() % (Protocol.SEEDS - Protocol.DANCE_MOVES.size())

# Asking for the same thing again ends it, except that whoever lies down rolls over. `move` is one of `Protocol.DANCE_MOVES`.
func emote(picked: StringName, move := "") -> void:
	# On a bench there's only room to sit
	if not is_playing or (table.sits and Animal.is_lasting(picked)): return
	if (is_swimming() or flight) and (picked == &"sit" or Animal.is_lying(picked)): return
	var now := emote_now()
	var dance := me.animal.dance()
	var is_same := picked == now and (not move or (dance != null and dance.seed_ == Protocol.DANCE_MOVES.find(move)))
	if is_same and picked != &"lie" and Animal.is_lasting(picked):
		stop_emote()
		return
	# There's only room to sit in a floatie, and in water heads would be below it
	var next := picked
	if Animal.is_lying(picked) and is_in_water(): next = &"sit"
	elif picked == &"lie": next = StringName(Looks.lie_down(String(now)))
	if next != picked and next == now: return
	_choose(next)
	var soaks := Soaking.place(Here.land, body.place(), _places_of_others()) if next == &"sit" and body.grounded and not is_busy() else {}
	if soaks:
		_step_to(soaks, act.bind(next))
		return
	# With a line in the water or something over the fire they sit down right here
	if body.grounded and not is_in_water() and (Animal.is_lying(next) or (next == &"sit" and not is_busy())):
		_rest(next)
		return
	act(next, Choreography.new(Protocol.DANCE_MOVES.find(move) if move else _mixed_dance(), session.now()) if next == &"dance" else null)

# Away until they move. Meanwhile they doze off, unless they are in the middle of something.
func set_away(on: bool) -> void:
	if not is_playing or session.myself().get("afk", false) == on: return
	if on and not is_busy() and not table.sits and not Animal.is_lasting(emote_now()): emote(&"sleep")
	# A tap that's too short to walk says as well that they are back
	if not on and emote_now() == &"sleep": stop_emote()
	session.set_afk(on)
	me.tag.is_afk = on
	Ui.game.add_line("", "You're away now, until you move" if on else "Welcome back")

# Lies down or sits where all of them has room, with a step or a turn for that if it takes one. Without that they sit instead of lying
# down, or stay as they are.
func _rest(what: StringName) -> void:
	var now := emote_now()
	var free := _find_free_seat() if what == &"sit" else {}
	if free:
		_sit_on(free)
		return
	var spots := _resting_spots(yaw)
	if Animal.is_lying(now) and what != &"sleep" and Animal.is_lying(what):
		# Over onto the next side that has room
		var sides: Array[StringName] = []
		for i in Looks.LYING.size():
			sides.append(what)
			what = StringName(Looks.lie_down(String(what)))
		_look_for(sides, spots, func(side: StringName, place: Dictionary) -> void:
			if place: act(side)
			else: me.warn("No room to roll over", WARNS), true)
		return
	var kinds: Array[StringName] = [what]
	if Animal.is_lying(what) and not now: kinds.append(&"sit")
	_look_for(kinds, spots, func(kind: StringName, place: Dictionary) -> void:
		if kind != what or not place: me.warn("No room to sit here" if what == &"sit" else "No room to lie down here", WARNS)
		if place: _settle_at(place, kind))

# Has them look around for the closest place that has room for the first of `kinds` that finds one, and then calls `then` with that one and
# the place, or with an empty one. That goes on for a few frames if it isn't easy, and ends if they do something else meanwhile. Whoever
# `stays` only gets the place where they are.
func _look_for(kinds: Array[StringName], spots: RestingSpots, then: Callable, stays := false) -> void:
	_looks = { kinds = kinds, spots = spots, then = then, stays = stays, frame = Engine.get_process_frames() }
	_begin_to_look()

func _begin_to_look() -> void:
	var spots: RestingSpots = _looks.spots
	var kind: StringName = _looks.kinds[0]
	if _looks.stays:
		spots.look_right_here(kind)
		return
	# On an edge with their legs over it, if there's one
	var seat := Edges.seat_nearby(body.place(), spots.yaw) if kind == &"sit" else {}
	if seat and spots.fits(kind, seat): _found(seat)
	else: spots.look_for(kind)

func _look_on() -> void:
	if not _looks: return
	# What they had to look around for counts as well, if that was in this frame
	var ends: int = Time.get_ticks_usec() + LOOKS_FOR - (_looks.spots.looked_around_for if _looks.frame == Engine.get_process_frames() else 0)
	while _looks:
		var left := ends - Time.get_ticks_usec()
		if left <= 0 or not (_looks.spots as RestingSpots).go_on(left): return
		var place: Dictionary = _looks.spots.found
		if place or _looks.kinds.size() == 1:
			_found(place)
			return
		_looks.kinds.pop_front()
		_begin_to_look()

func _found(place: Dictionary) -> void:
	var looks := _looks
	_looks = {}
	looks.then.call(looks.kinds[0], place)

# Without anything to do there they only stand there
func _settle_at(place: Dictionary, what: StringName) -> void:
	if not what:
		stop_emote()
		_seat = { x = place.x, z = place.z, yaw = place.yaw, left = ERRAND_SECONDS, arrive = func() -> void: _seat = {} }
		return
	if Exact.hypot(place.x - body.x, place.z - body.z) <= ARRIVED and absf(angle_difference(yaw, place.yaw)) < SAME_WAY_ROUND:
		act(what)
		return
	stop_emote()
	_step_to(place, act.bind(what))

# Onto a log or a bench, and to nowhere if they don't get there
func _sit_on(place: Dictionary) -> void:
	if Animal.is_lasting(emote_now()): stop_emote()
	leave_plans(false, false, true, true)
	_unsettled = INF
	_seat = { x = place.x, y = place.y, z = place.z, yaw = place.yaw, left = ERRAND_SECONDS, arrive = act.bind(&"sit") }

# On the way to a seat that someone else just sat down on, or on the same one at the same moment: next to them, or off it if that's full
func _sit_elsewhere() -> void:
	var others := _all_others()
	var free := _seats.find(Here.land, _things(), body, me.animal, others)
	if free:
		_sit_on(free)
		return
	var down := Seats.way_down(Here.land, _things(), body, others)
	if Animal.is_lasting(emote_now()): stop_emote()
	_seat = {}
	if down and _is_on_seat(): _step_to(down, func() -> void: _seat = {})

func _is_on_seat() -> bool:
	Surfaces.ground_at(Here.land, body.x, body.z, body.y, Movement.PROP_STEP)
	return Surfaces.under != null and Surfaces.under.kind in Seats.KINDS

func _sits_on_seat() -> bool: return emote_now() == &"sit" and body.grounded and _is_on_seat()

func _all_others() -> Array[Animal]:
	var others: Array[Animal] = []
	for other: RemoteAvatar in _others.values(): others.append(other.animal)
	return others

func _places_of_others() -> Array[Vector3]:
	var places: Array[Vector3] = []
	for other: RemoteAvatar in _others.values(): places.append(other.at())
	return places

func _step_to(place: Dictionary, then: Callable) -> void:
	_seat = { x = place.x, z = place.z, yaw = place.yaw, left = ERRAND_SECONDS, arrive = then }

# Where whoever is low can stand up, which is mostly right there, or nowhere if there's something above them all around
func _place_to_stand() -> Dictionary:
	return RestingSpots.new(Here.land, _things(), body, yaw, me.animal).find(&"rise")

func _resting_spots(way: float) -> RestingSpots:
	var others: Array[Animal] = []
	var soon := PackedVector3Array()
	for other: RemoteAvatar in _others.values():
		others.append(other.animal)
		var faces := other.animal.rotation.y
		if other.pose.speed > COMES_AT: soon.append(other.animal.position + Vector3(sin(faces), 0.0, cos(faces)) * other.pose.speed * LOOKS_AHEAD)
	return RestingSpots.new(Here.land, _things(), body, way, me.animal, others, soon)

# When two lie down in the same place at once, whoever came second sits up, or whose name comes later if nobody can tell
func _give_way(seconds: float) -> void:
	_looked_beside -= seconds
	if _looked_beside > 0: return
	_looked_beside = LOOKS_BESIDE
	var emote := emote_now()
	if _looks or table.sits or not body.grounded or is_in_water() or is_busy() or (emote != &"sit" and not Animal.is_lying(emote)): return
	for id: String in _others:
		var other := _others[id].animal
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
		_look_for([&"sit", &""], _resting_spots(yaw), func(kind: StringName, place: Dictionary) -> void:
			if place: _settle_at(place, kind)
			else: stop_emote())
		return

# Whoever has come to a stop against a post, a trunk or a wall takes half a step back, or their head would be in it. How far they can
# walk is the same as ever.
func _step_aside(seconds: float, goes_on: bool) -> void:
	var emote := emote_now()
	if goes_on or speed > 0.0 or not body.grounded or is_in_water():
		_stands_for = 0.0
		return
	if _stands_for >= STANDS_STILL: return
	_stands_for += seconds
	if _stands_for < STANDS_STILL: return
	if _looks or _seat or _errand or _before or _hands or _patting or is_touching() or is_busy() or table.sits: return
	if emote == &"sit" or Animal.is_lying(emote): return
	_look_for([RestingSpots.ASIDE_FROM], RestingSpots.new(Here.land, _things(), body, yaw, me.animal), func(_kind: StringName, place: Dictionary) -> void:
		if place and Exact.hypot(place.x - body.x, place.z - body.z) > ARRIVED:
			_seat = { x = place.x, z = place.z, yaw = yaw, left = ERRAND_SECONDS, is_aside = true, arrive = func() -> void: _seat = {} })
	_looks.is_aside = true

# Whether they are on their way somewhere, or about to be. That half a step back isn't: nobody chose it, so they can do anything else instead.
func _has_plans() -> bool:
	return not _errand.is_empty() or not (_seat.is_empty() or _seat.has("is_aside")) or not (_looks.is_empty() or _looks.has("is_aside"))

# Joins the neighbor's dance, move for move
func dance_along() -> void:
	var other: RemoteAvatar = _others.get(neighbor.get("id", ""))
	var dance := other.animal.dance() if other else null
	if not dance: return
	_stop_walking()
	_choose(&"dance")
	act(&"dance", dance)

# Gets up, or stops dancing
func stop_emote() -> void:
	if table.sits: return
	_choose(&"")
	me.animal.stop_looping()
	session.stop_emote()

# The player picks something to do, so that's what goes on after a pat. Open arms are only for now.
func _choose(picked: StringName) -> void:
	if picked == &"openArms": _before = _remember()
	elif _patting and _before: _before.emote = &""
	else: _before = {}

func act(what: StringName, dance: Choreography = null, other := "") -> void:
	leave_plans(false, true, true, true)
	if _low and what != &"sit" and not Animal.is_lying(what):
		var place := _place_to_stand()
		if not place:
			me.warn("No room to stand up", WARNS)
			return
		if place.x != body.x or place.z != body.z or place.yaw != yaw:
			_step_to(place, act.bind(what, dance, other))
			return
	_low = 0
	# Whoever let go of the keys has stopped, even if the next frame is yet to show it. That goes out first, or the last steps
	# would end an emote that lasts until the player moves.
	if not _direction():
		_halt()
		_drift = Vector3.ZERO
	tell()
	if what != &"sit":
		if me.angler.is_fishing: me.angler.stop()
		me.thrower.stop()
	var times := dance.seed_ if dance else _count_of(what)
	me.act_out(what, dance, other, times)
	session.emote(String(what), times, other)

# --- Others

# Walks up to whoever is there, to pat or hug them. Those who don't expect a hug see open arms first.
func touch(what: StringName) -> void: if neighbor: _touch(what, neighbor.id)

# The same with someone who may not be the closest, and says why if it can't be
func touch_someone(what: StringName, id: String) -> void:
	var whom: RemoteAvatar = _others.get(id)
	if not is_playing or not whom: return
	if table.sits: me.warn("I have to get up first", WARNS)
	elif _errand or Animal.is_touch(emote_now()) or sinking >= 0: me.warn("Not right now", WARNS)
	elif whom.animal.emote == &"hug": Ui.game.add_about(id, whom.called, "{name} is being hugged already", "error")
	elif not _is_close(whom, FAR): Ui.game.add_about(id, whom.called, "{name} is too far away", "error")
	else: _touch(what, id)

func _is_close(other: RemoteAvatar, most: float) -> bool:
	var here := me.at()
	var at := other.at()
	return Vector2(at.x - here.x, at.z - here.z).length() <= most and absf(at.y - here.y) <= SAME_LEVEL

# Open arms are for one player, and nobody else gets to hug them
func _is_open(other: RemoteAvatar) -> bool: return other.animal.emote == &"openArms" and other.animal.other == session.you

func _touch(what: StringName, id: String) -> void:
	var whom: RemoteAvatar = _others.get(id)
	if not is_playing or not whom or _errand: return
	_stop_walking()
	if what == &"hug" and not _is_open(whom):
		if emote_now() == &"openArms":
			stop_emote()
			return
		_choose(&"openArms")
		act(&"openArms", null, id)
		session.say(OFFERS.pick_random(), id)
		return
	var before := _remember() if what == &"hug" or _sits_on_seat() else {}
	if Animal.is_lasting(emote_now()): stop_emote()
	_before = before
	leave_plans(false, true, true, true)
	me.thrower.stop()
	_errand = { touch = what, to = id, left = ERRAND_SECONDS }
	if what == &"pat" and _bows_for_me(whom):
		_errand.waits = WAITS_FOR_THEM
		_errand.spots = _spots_to_pat(whom)
		if not _next_spot(whom): leave_plans(false, true)

# What to go back to, which may be from before it all started
func _remember() -> Dictionary:
	if _before: return _before
	var now := emote_now()
	var dance := me.animal.dance()
	return {
		x = body.x, y = body.y, z = body.z, yaw = heading if heading != null else yaw,
		emote = &"" if Animal.is_touch(now) or now == &"openArms" or not Animal.is_lasting(now) else now,
		seed = dance.seed_ if dance else -1, left = AFTERGLOW, on_seat = _sits_on_seat(),
	}

# Back to how it was before a pat or a hug, once that's over. Returns the spot to walk to, if that's elsewhere.
func _go_back(seconds: float) -> Dictionary:
	if not _before: return {}
	# Whoever lies down after it has picked a way to do that
	if Animal.is_lying(emote_now()):
		_before = {}
		return {}
	if _patting or is_touching() or _hands or emote_now() == &"openArms":
		_before.left = AFTERGLOW
		if is_calm: heading = null
		return {}
	_before.left -= seconds
	if _before.left > 0: return {}
	if _before.on_seat and not emote_now():
		_sit_on(_before)
		return {}
	var is_far := Exact.hypot(_before.x - body.x, _before.z - body.z) > ARRIVED
	# There's no walking up onto a log
	var can_reach: bool = Surfaces.surface_at(Here.land, _before.x, _before.z, body.y, 0.0).height > _before.y - SAME_HEIGHT
	if is_far and can_reach and _before.left > -BACK_SECONDS: return _before
	if not is_far and not _before.get("has_room"):
		if not _looks: _find_room_again()
		return {}
	heading = _before.yaw
	is_calm = true
	var resumes: bool = not is_far and _before.emote and not emote_now()
	# Sitting down or dancing comes after turning around
	if resumes and absf(angle_difference(yaw, _before.yaw)) > TAP_AHEAD: return {}
	var before := _before
	_before = {}
	if not resumes: return {}
	var dance: Choreography = null
	if before.seed >= 0:
		for other: RemoteAvatar in _others.values():
			var theirs := other.animal.dance()
			if theirs and theirs.seed_ == before.seed: dance = theirs
		if not dance: dance = Choreography.new(before.seed, session.now())
	act(before.emote, dance)
	return {}

# Someone else may be there by now
func _find_room_again() -> void:
	var what: StringName = _before.emote
	_before.has_room = true
	if not body.grounded or is_in_water() or (what != &"sit" and not Animal.is_lying(what)): return
	_before.has_room = false
	var kinds: Array[StringName] = [what]
	if what != &"sit": kinds.append(&"sit")
	kinds.append(&"")
	_look_for(kinds, _resting_spots(_before.yaw), func(kind: StringName, place: Dictionary) -> void:
		if not _before: return
		_before.has_room = true
		_before.emote = kind if place else &""
		_before.merge(place, true))

# Arrived. A hug starts once the server says so, for both at once.
func _finish_errand() -> void:
	var errand := _errand
	_errand = {}
	if not errand: return
	_halt()
	tell()
	if errand.touch == &"food":
		session.accept(errand.to)
		return
	if errand.touch == &"hug" and _before: _before.left = HUG_BEGINS
	var times := _count_of(errand.touch)
	if errand.touch == &"pat": me.animal.play(&"pat", null, errand.to, times)
	session.touch(String(errand.touch), errand.to, times)

# Whether someone bows for a pat. Those who lie don't.
func _bows_for_me(other: Avatar) -> bool: return other.animal.can_bow()

func _flat() -> Vector2: return Vector2(body.x, body.z)

func _spots_to_pat(whom: RemoteAvatar) -> Array[PackedVector2Array]:
	var places := PackedVector2Array()
	for other: RemoteAvatar in _others.values(): if other != whom: places.append(Vector2(other.at().x, other.at().z))
	return PatSpots.find(Here.land, _things(), body, me.animal, whom.animal, places)

func _things() -> Array[Prop]: return Here.extras.in_season(StringName(world.season_seen()))

# On to the next place to pat someone from, if there's one left
func _next_spot(other: RemoteAvatar) -> bool:
	if not _errand.spots: return false
	_errand.path = _errand.spots.pop_front()
	_errand.closest = INF
	_errand.stuck = 0.0
	var from := _flat() - Vector2(other.at().x, other.at().z)
	_errand.left = PATS_LATE
	for spot: Vector2 in _errand.path:
		_errand.left += from.distance_to(spot) / Movement.WALK_SPEED * 2.0
		from = spot
	return true

# Walks to where someone can be patted from. Whoever doesn't get there does it from where they are if a paw still reaches, or tries
# another place, and lets it be if there's none.
func _go_to_pat(other: RemoteAvatar, seconds: float) -> Vector2:
	# Those who are being patted by them do it from right where they are
	if other.animal.emote == &"pat" and other.animal.other == session.you:
		_finish_errand()
		return Vector2.ZERO
	# When both are on their way to each other, only one of them walks, or they'd go around in circles: whoever was first, if that's clear
	if _errand.waits > 0.0 and (session.you < String(_errand.to) or not _errand.get("walks")):
		var comes := _comes_here(other)
		if comes or (_errand.get("waited") and _errand.stood < BEGINS_IN):
			_errand.waits -= seconds
			_errand.stood = 0.0 if comes else _errand.stood + seconds
			_errand.waited = true
			return Vector2.ZERO
	_errand.walks = true
	if _errand.get("waited"):
		_errand.waited = false
		_errand.spots = _spots_to_pat(other)
		if not _next_spot(other):
			leave_plans(false, true)
			return Vector2.ZERO
	var path: PackedVector2Array = _errand.path
	if _is_taken(Vector2(other.at().x, other.at().z) + path[-1], other) and not _next_spot(other):
		leave_plans(false, true)
		return Vector2.ZERO
	path = _errand.path
	var spot := Vector2(other.at().x, other.at().z) + path[0]
	_hops = float(path.size() == 1 and PatSpots.hops(Here.land, _things(), body, spot, other.at().y))
	if not body.grounded: return _towards(spot.x, spot.y)
	var far := spot.distance_to(_flat())
	if far < (ARRIVED if path.size() == 1 else ELBOW_ROOM / 2.0):
		if path.size() == 1:
			_finish_errand()
			return Vector2.ZERO
		_errand.path = path.slice(1)
		_errand.closest = INF
	_errand.stuck = 0.0 if far < _errand.closest - GETS_ON * seconds else _errand.stuck + seconds
	_errand.closest = minf(_errand.closest, far)
	if _errand.stuck > GETS_CLOSER or _errand.left <= 0.0:
		if PatSpots.is_close_enough(Here.land, _things(), body, me.animal, other.animal): _finish_errand()
		elif not _next_spot(other): leave_plans(false, true)
		return Vector2.ZERO
	return _towards(spot.x, spot.y)

# Whether someone else gets to a place first, by where they're going
func _is_taken(spot: Vector2, whom: Avatar) -> bool:
	var own := spot.distance_to(_flat())
	for id: String in _others:
		var other := _others[id]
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

func offer_food() -> void:
	var other: RemoteAvatar = _others.get(neighbor.get("id", ""))
	if not other or not neighbor.hungry: return
	_face_to(other.pose.x, other.pose.z)
	tell()
	session.offer(neighbor.id)

# Takes what the neighbor offers, and walks up to them for that if they aren't close enough yet
func accept_food() -> void:
	var other: RemoteAvatar = _others.get(neighbor.get("id", ""))
	if not other or not neighbor.treat or _errand: return
	_stop_walking()
	_errand = { touch = &"food", to = neighbor.id, left = ERRAND_SECONDS }
	if Exact.hypot(other.pose.x - body.x, other.pose.z - body.z) < ARMS_LENGTH: _finish_errand()
	elif Animal.is_lasting(emote_now()):
		var before := _remember() if _sits_on_seat() else {}
		stop_emote()
		_before = before

func hand_over(other: String) -> void: _hands = { other = other, left = HANDING }

func _face_to(x: float, z: float) -> void:
	heading = atan2(x - body.x, z - body.z)
	is_calm = true

func set_patting(who: Avatar) -> void: _patting = who

func find_neighbor() -> void:
	var is_free := not me.skewer.phase and not me.angler.phase
	var time := ServerClock.here()
	if treat and time > treat.until: treat = {}
	var closest := {}
	var least := INF
	var here := me.at()
	var is_occupied: bool = not is_playing or not _errand.is_empty() or Animal.is_touch(emote_now()) or table.sits
	if not is_occupied: for id in _others:
		var other := _others[id]
		var at := other.at()
		var distance := Vector2(at.x - here.x, at.z - here.z).length()
		var is_known: bool = id == neighbor.get("id")
		if distance > (FAR if is_known else NEAR) or absf(at.y - here.y) > SAME_LEVEL or other.animal.emote == &"hug": continue
		var food: Dictionary = other.skewer.offers if is_free and treat.get("from") == id else {}
		# Whoever holds something out to the player comes first
		var rank := -1.0 if is_known and keeps_neighbor else (0.0 if food else distance)
		if rank >= least: continue
		var dance := other.animal.dance()
		var mine := me.animal.dance()
		closest = {
			id = id, name = other.called,
			open = _is_open(other),
			dances = dance != null and (mine == null or mine.seed_ != dance.seed_),
			hungry = me.skewer.phase == &"hold" and not other.skewer.phase and not other.angler.phase,
			treat = Cooking.describe_snack(food, session.now()) if food else "",
		}
		least = rank
	if closest:
		var spot := _others[closest.id].label_spot()
		world.above.place(AboveWorld.neighbor_slot, spot)
	if closest == neighbor: return
	if neighbor.get("id") != closest.get("id"):
		if _others.has(neighbor.get("id", "")): _others[neighbor.id].tag.slot = null
		if closest: _others[closest.id].tag.slot = AboveWorld.neighbor_slot
		else: world.above.hide_label(AboveWorld.neighbor_slot)
		world.above.neighbor = _others[closest.id].tag if closest else null
	if closest.get("treat") and not neighbor.get("treat"): Ui.game.buzz()
	neighbor = closest
	UiState.the.change({ &"neighbor": closest })

# The way to face to see whoever the player is busy with, or null
func _facing() -> Variant:
	var emote := emote_now()
	if (me.angler.is_fishing or shows) and emote != &"sit":
		# A catch is for everyone to see, which is where the camera is
		if shows: return orbit.yaw
		return atan2(me.angler.spot.x - body.x, me.angler.spot.z - body.z)
	# Whoever bows for a paw stays the way they are
	if _patting and (not emote or emote == &"dance") and not _errand and not me.animal.can_bow():
		return atan2(_patting.at().x - body.x, _patting.at().z - body.z)
	var id: String = _errand.get("to", _hands.get("other", me.animal.other if Animal.is_touch(emote) or emote == &"openArms" else ""))
	var other: RemoteAvatar = _others.get(id)
	if not other: return null
	var pats: bool = _errand.get("touch", emote) == &"pat"
	if pats and _bows_for_me(other): pats = false
	var at := other.animal.head_top() if pats else other.at()
	var way := atan2(at.x - body.x, at.z - body.z)
	if not pats: return way
	if _errand: _pat_side = -1.0 if angle_difference(way, orbit.yaw) < 0 else 1.0
	return way + PAT_TURN * _pat_side

# --- Water

# Whether the player's floatie carries them right now
func is_floating() -> bool:
	return me.animal.has_floatie and body.y <= -Movement.FLOAT_DEPTH and Here.land.terrain_height(body.x, body.z) < -Movement.FLOAT_DEPTH

# Whether it's too deep around the player to lie down, floating or not
func is_in_water() -> bool:
	if Here.land.in_spring(body.x, body.y, body.z) > LIES_IN: return true
	return is_floating() or (body.y < -LIES_IN and Here.land.terrain_height(body.x, body.z) < 0)

# Whether they swim without a floatie
func is_swimming() -> bool: return sinking < 0 and body.grounded and not me.animal.has_floatie and Movement.is_deep_at(Here.land, body.x, body.y, body.z)

# Whether their paws are all busy with that, or they are going under
func is_out_of_depth() -> bool: return sinking >= 0 or is_swimming()

# How deep the water is around them, in the sea or a spring, in metres
func _deep() -> float: return maxf(-body.y, Here.land.in_spring(body.x, body.y, body.z))

# Out of their depth: they struggle, go under, and wash up on the beach nearby
func _sink(seconds: float) -> void:
	var land := Here.land
	controls.take_jump()
	sinking += seconds
	_low = 0
	var target := -Movement.WADE_DEPTH - 0.04 - Poses.sink_depth(sinking, Movement.SINK_DEPTH - Movement.WADE_DEPTH)
	body.y += (target - body.y) * (1 - exp(-14 * seconds))
	if land.terrain_height(body.x, body.z) > -Movement.SINK_DEPTH:
		# Out to where the coast is further away
		var out_x := land.coast_distance(body.x + 1, body.z) - land.coast_distance(body.x - 1, body.z)
		var out_z := land.coast_distance(body.x, body.z + 1) - land.coast_distance(body.x, body.z - 1)
		var away := DRIFT * seconds / maxf(0.01, Exact.hypot(out_x, out_z))
		body.x += out_x * away
		body.z += out_z * away
	speed = 0.0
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
	yaw = atan2(from_x - shore.x, from_z - shore.z)
	tell()

# --- Flying

# Takes off, or comes down again. Only those who look after the game can.
func fly(on: bool) -> void:
	if on and flight == &"landing":
		# Still allowed to until they are down, and caught in the middle of the fall
		flight = &"up"
		_drift = Vector3(body.vx, body.rise, body.vz)
		_show_flight()
	elif on: session.set_flying(true)
	elif flight:
		flight = &"landing"
		_show_flight()
		# On from there no faster than anyone can be on foot, or the server would put them back once they're down
		var slower := minf(1.0, Movement.RUN_SPEED / maxf(Vector2(_drift.x, _drift.z).length(), 0.001))
		body.vx = _drift.x * slower
		body.vz = _drift.z * slower
		body.rise = _drift.y
		body.pace = maxf(Movement.WALK_SPEED, Exact.hypot(body.vx, body.vz))
		if not Here.land.is_too_far(body.x, body.z): return
		# There's nothing out there to land on
		var shore := Here.land.shore_near(body.x, body.z)
		# Looking inland, with the camera out over the water: behind them there may be nothing but the bank
		orbit.yaw = atan2(body.x - shore.x, body.z - shore.z)
		yaw = orbit.yaw + PI
		body.x = shore.x
		body.z = shore.z
		orbit.snap(eyes())

# What the server says about it
func be_ghost(hidden: bool, flying: bool) -> void:
	is_hidden = hidden
	# Until they are down, the server lets them fall from as high as they are
	if not flying: flight = &""
	elif flight != &"landing":
		# As fast as they are now, not as they were when they last flew. Even out of the water while they're going under.
		if sinking >= 0: _drift = Vector3.ZERO
		elif not flight: _drift = Vector3(body.vx, body.rise, body.vz)
		flight = &"up"
		sinking = -1.0
	_show_flight()

# Taking off has to wait for the server, but not coming down, or going up again before that. The server calls it flying until they
# are down, and whatever turns flying on and off goes by what's shown.
func _show_flight() -> void:
	var flies := flight == &"up"
	if session.ghost.flying != flies: session.update({ ghost = { hidden = session.ghost.hidden, flying = flies } })

# Straight ahead, up, down and through everything
func _soar(seconds: float) -> void:
	# On phones, every tap gives a little push
	if controls.take_jump() and not controls.holds_lift(): _drift.y = Movement.FLIGHT_SPEED
	controls.take_sink()
	var pushed := controls.direction()
	var ahead := Vector2(sin(orbit.yaw), cos(orbit.yaw))
	var way := Vector3(pushed.x * ahead.y + pushed.y * ahead.x, controls.lift(), pushed.y * ahead.y - pushed.x * ahead.x).limit_length(1.0)
	var hurries := controls.runs()
	var fast := Movement.FLIGHT_FAST if hurries else Movement.FLIGHT_SPEED
	way *= Vector3(fast, LIFT_FAST if hurries else Movement.FLIGHT_SPEED, fast)
	var lift := lerpf(_drift.y, way.y, 1 - exp(-LIFT_EASE * seconds))
	_drift = _drift.lerp(way, 1 - exp(-FLIGHT_EASE * seconds))
	_drift.y = lift
	var x := body.x + _drift.x * seconds
	var z := body.z + _drift.z * seconds
	if Movement.can_fly_to(Here.land, x, z):
		body.x = x
		body.z = z
	body.y = clampf(body.y + _drift.y * seconds, maxf(Here.land.terrain_height(body.x, body.z), 0.0), Movement.FLIGHT_TOP)
	body.grounded = false
	body.rise = 0.0
	if way.x or way.z: yaw += angle_difference(yaw, atan2(way.x, way.z)) * (1 - exp(-10 * seconds))
	if way: me.animal.stop_looping()
	# There's nothing up there to sit or lie on
	if emote_now() == &"sit" or Animal.is_lying(emote_now()): stop_emote()
	_low = 0
	speed = Vector2(_drift.x, _drift.z).length()
	leave_plans()

# --- Walking

# Whether the direction held only turns them for now, towards `way`
func _is_tapping(way: float, seconds: float) -> bool:
	# A stick only has to lean a little for that
	var lean := controls.lean()
	if lean >= 0:
		var turns := lean < LEAN and body.grounded and not is_touching()
		if turns: _turn_to(way)
		return turns
	var keys := controls.directions()
	if keys and not _tap_keys:
		var stands := body.grounded and not controls.hurries() and not is_touching() and speed < Movement.WALK_SPEED / 4
		var turns := Animal.is_lasting(emote_now()) or absf(angle_difference(yaw, way)) > TAP_AHEAD
		_tap_left = TAP_SECONDS if stands and turns else 0.0
	else: _tap_left -= seconds
	var taps := keys > 0 and _tap_left > 0
	# Two keys are never let go of at quite the same time, so only another one changes the way
	if taps and keys > _tap_keys: _turn_to(way)
	_tap_keys = keys
	return taps

# Up and down between standing, crouching and all fours. Returns whether they jump.
func _get_low(seconds: float, jumps: bool) -> bool:
	var was := _low
	var runs := controls.means_to_run()
	var sinks := controls.take_sink() and body.grounded
	_in_air = 0.0 if body.grounded else _in_air + seconds
	# Someone who's about to get up may press again, as it can take a few steps. They still want to.
	sinks = sinks and not _gets_up
	if sinks and (Animal.is_lasting(emote_now()) or _seat): stop_emote()
	if sinks:
		_held_low = 0.0
		_seat = {}
		var goes_on := _low == CROUCHES and _lowest(true) == CRAWLS
		_gets_up = _low and not goes_on
		if goes_on: _low = CRAWLS
		elif not _low: _low = CROUCHES
	elif _held_low >= 0.0:
		_held_low += seconds
		if not controls.holds_sink(): _held_low = -1.0
		elif _held_low >= CRAWLS_AFTER:
			_held_low = -1.0
			if _low == CROUCHES: _low = _lowest(true)
	if jumps or (runs and not _ran) or is_touching() or _patting: _gets_up = true
	_ran = runs
	if _low: _low = mini(_low, _lowest())
	if _low and _gets_up: _get_up(seconds)
	if not _low: _gets_up = false
	if _low != was: tell()
	# Getting up from all fours comes first
	return jumps and not _low and was != CRAWLS

# Nobody stands up into something, but with a step away from it, or later if they're on their way
func _get_up(seconds: float) -> void:
	_looks_up -= seconds
	if _looks_up > 0.0 or _seat: return
	_looks_up = LOOKS_UP
	var place := _place_to_stand()
	if not place:
		if not _direction():
			me.warn("No room to stand up", WARNS)
			_gets_up = false
	elif place.x == body.x and place.z == body.z and place.yaw == yaw: _low = 0
	elif not _direction() and not is_touching() and not _patting: _step_to(place, func() -> void: _seat = {})

# How low they can get right here, with what they have. `asks` is whether they want to know why not any lower.
func _lowest(asks := false) -> int:
	if _in_air > LOW_IN_AIR or is_floating(): return 0
	var depth := Here.land.in_spring(body.x, body.y, body.z)
	if Here.land.terrain_height(body.x, body.z) < 0: depth = maxf(depth, -body.y)
	if depth > (CRAWLS_IN if me.animal.has_floatie else CROUCHES_IN): return 0
	var why := ""
	if depth > CRAWLS_IN: why = "Too deep to crawl"
	elif me.animal.has_floatie: why = "Your floatie is in the way"
	elif me.animal.has_lamp or is_busy() or me.angler.phase or me.thrower.phase: why = "You need both paws to crawl"
	elif asks and not Headroom.has_room(Here.land, _things(), body, yaw, CRAWLS): why = "No room to crawl here"
	if not why: return CRAWLS
	if asks: me.warn(why, WARNS)
	return CROUCHES

func _turn_to(way: float) -> void:
	heading = way
	is_calm = false

# The way to a spot, slowing down close to it
func _towards(x: float, z: float) -> Vector2:
	var way := Vector2(x - body.x, z - body.z)
	var distance := way.length()
	return way * minf(1.0, distance / SLOW_DOWN) / distance if distance else Vector2.ZERO

func walk(seconds: float) -> void:
	orbit.keeps_up = flight != &""
	if flight == &"up":
		if table.sits:
			# Nobody can play from up there
			table.forget()
			session.get_up()
		_soar(seconds)
		return
	# Down on a fire is down as well, though nobody gets to stand there: it sends them up again like everyone else
	var is_down := body.grounded or (body.rise <= Movement.HOT_SPEED and Movement.is_in_fire(Here.land, body.place()))
	if flight == &"landing" and is_down:
		flight = &""
		tell()
		session.set_flying(false)
	# Whoever was on their way up when they stopped flying doesn't stop dead
	if flight == &"landing" and body.rise > 0: body.rise *= exp(-LIFT_EASE * seconds)
	if sinking >= 0:
		_sink(seconds)
		return
	if table.sits:
		_low = 0
		controls.take_sink()
		_stay(seconds)
		return
	scooping = maxf(0.0, scooping - seconds)
	if scooping > 0:
		controls.take_jump()
		controls.take_sink()
		if heading != null: yaw += angle_difference(yaw, heading) * (1 - exp(-14 * seconds))
		return
	var pushed := _direction()
	var is_steering := pushed != Vector2.ZERO
	# Up on the keyboard is away from the camera
	var ahead := Vector2(sin(orbit.yaw), cos(orbit.yaw))
	var goes := Vector2(pushed.x * ahead.y + pushed.y * ahead.x, pushed.y * ahead.y - pushed.x * ahead.x)
	var way := atan2(goes.x, goes.y)
	var is_moving := is_steering and not _is_tapping(way, seconds)
	if not is_steering: _tap_keys = 0
	if not is_moving: goes = Vector2.ZERO
	var jumps := controls.take_jump()
	if jumps and (emote_now() == &"sit" or Animal.is_lying(emote_now())):
		# Getting up comes first
		stop_emote()
		jumps = false
	jumps = _get_low(seconds, jumps)
	# Whoever takes over the wheel has changed their mind
	if is_steering or jumps:
		leave_plans(false, false, true)
		set_away(false)
	if _patting: _before = _remember()
	_look_on()
	_give_way(seconds)
	_step_aside(seconds, is_steering or jumps)
	var back := _go_back(seconds)
	if _hands:
		_hands.left -= seconds
		if _hands.left <= 0: _hands = {}
	var way_back: Variant = null
	_hops = 0.0
	if _errand: goes = _run_errand(goes, seconds)
	elif _seat: goes = _go_to_seat(goes, seconds)
	elif back:
		goes = _towards(back.x, back.z)
		way_back = atan2(goes.x, goes.y)
		# Turning around comes first
		goes *= maxf(0.0, cos(angle_difference(yaw, way_back)))
	var before_x := body.x
	var before_z := body.z
	if _swam: goes *= 1.0 - Swimming.SLOWER * me.animal.swimming.tired()
	_intent.x = goes.x
	_intent.z = goes.y
	if _low and body.grounded:
		_intent.x *= LOW_SPEEDS[_low] / Movement.WALK_SPEED
		_intent.z *= LOW_SPEEDS[_low] / Movement.WALK_SPEED
	_intent.run = controls.runs() and not _low
	_intent.jump = jumps or _hops > 0.0
	_intent.floats = me.animal.has_floatie
	_intent.swims = not me.animal.swimming.is_over()
	_intent.leaps = lerpf(1.0, LEAPS_IN_WATER, clampf(_deep() / Movement.WADE_DEPTH, 0.0, 1.0))
	if _hops: _intent.leaps = _hops
	_intent.is_cold = not Here.burns_near(body.x, body.z)
	Movement.step(Here.land, body, _intent, seconds, Here.extras.in_season(StringName(world.season_seen())))
	if is_swimming():
		if not _swam:
			# Both paws are needed for that
			leave_plans()
			_let_go(Vector2(body.x, body.z))
			if emote_now(): stop_emote()
		_swam = true
		if me.animal.swimming.is_tired() and not _was_warned:
			_was_warned = true
			me.warn("You're getting tired, swim back!", TIRED_SECONDS)
			Sounds.play(&"tired")
	else:
		_swam = false
		# Whoever goes back in while still tired is told again
		_was_warned = false
	if Movement.is_deep_at(Here.land, body.x, body.y, body.z) and not me.animal.has_floatie and me.animal.swimming.is_over():
		sinking = 0.0
		body.grounded = false
		leave_plans()
		_let_go(Vector2(body.x, body.z))
		heading = null
		me.animal.stop_looping()
		return
	var faced := yaw
	_turn_around(seconds, is_moving, way, way_back)
	_head_ahead = move_toward(_head_ahead, Headroom.AHEAD[_low], HEADS_GO * seconds)
	if _low and body.grounded and not Headroom.make_room(Here.land, _things(), body, yaw, _low, _head_ahead, GOES_BACK * seconds):
		# Between two things there's no way on, nor around
		body.x = before_x
		body.z = before_z
		yaw = faced
	if is_moving or not body.grounded: me.animal.stop_looping()
	if seconds > 0: speed = Exact.hypot(body.x - before_x, body.z - before_z) / seconds

func _run_errand(goes: Vector2, seconds: float) -> Vector2:
	_errand.left -= seconds
	var other: RemoteAvatar = _others.get(_errand.to)
	if not other: _errand = {}
	elif _errand.has("path"): return _go_to_pat(other, seconds)
	else:
		var spot := _place_beside(other, _errand.touch)
		# Something is in the way, so from here, if a paw gets there
		if _errand.left <= 0:
			if _errand.touch == &"pat" and spot.distance_to(_flat()) > PatSpots.FURTHER: _errand = {}
			else: _finish_errand()
		elif Vector2(spot.x - body.x, spot.y - body.z).length() < ARRIVED: _finish_errand()
		else: return _towards(spot.x, spot.y)
	return goes

func _go_to_seat(goes: Vector2, seconds: float) -> Vector2:
	var seat := _seat
	seat.left -= seconds
	var is_far := Exact.hypot(seat.x - body.x, seat.z - body.z) > (ARRIVED_UP if seat.has("y") else ARRIVED)
	if is_far: goes = _towards(seat.x, seat.z)
	heading = seat.yaw
	is_calm = true
	if seat.has("y"):
		if _all_others().any(func(other: Animal) -> bool: return other.emote == &"sit" and Seats.is_at(other, seat)):
			_sit_elsewhere()
			return Vector2.ZERO
		# From right in front of it, also at the end of a log, and only as high as it takes
		var way := Vector2(seat.x, seat.z) - _flat()
		var is_there := way.length() <= PatSpots.HOPS_FROM or Movement.free_way(Here.land, body, way.normalized(), BEFORE_HOP, _things()) < BEFORE_HOP
		if body.grounded and seat.y - body.y > Movement.PROP_STEP and is_there: _hops = sqrt((seat.y - body.y + HOPS_OVER) / Movement.JUMP_HEIGHT)
		if not body.grounded or absf(seat.y - body.y) > SAME_HEIGHT:
			if seat.left <= 0: _seat = {}
			return goes
	if seat.left <= 0 or (not is_far and absf(angle_difference(yaw, seat.yaw)) < TAP_AHEAD): seat.arrive.call()
	return goes

func _turn_around(seconds: float, is_moving: bool, way: float, way_back: Variant) -> void:
	if is_moving: yaw += angle_difference(yaw, way) * (1 - exp(-14 * me.animal.turns_at() * seconds))
	if is_moving or is_touching() or me.angler.is_fishing: heading = null
	# Whoever turns away while they hold their arms open means it
	if heading != null and emote_now() == &"openArms": me.animal.other = ""
	shows = me.angler.phase == &"pull" or (me.angler.phase == &"carry" and me.angler.time < PROUD / 2)
	var facing: Variant = null
	if not is_moving: facing = way_back if way_back != null else (heading if heading != null else _facing())
	# Nor does anyone whirl around who is being patted
	var pats_back := _patting != null and emote_now() == &"pat"
	var lies := Animal.is_lying(emote_now())
	var is_down: bool = (lies or emote_now() == &"sit") and body.grounded and not is_floating()
	if facing == null or not is_down: _room = {}
	else:
		# They swing all of their body around, or their legs
		var is_heading: bool = heading != null and facing == heading
		facing = _room_to_turn(facing)
		if is_heading and _room.get("is_known", true): heading = facing
	if is_down and (facing != null or _scoots.is_on()): yaw = _scoots.turn(yaw, facing if facing != null else yaw, seconds, lies)
	elif facing != null and (way_back != null or shows or pats_back or (heading != null and is_calm)):
		var wanted := clampf(angle_difference(yaw, facing) * CALM_SLOWS, -CALM_SPEED, CALM_SPEED)
		_spin += (wanted - _spin) * (1 - exp(-CALM_EASE * seconds))
		yaw += _spin * seconds
	else:
		_spin = 0.0
		if facing != null: yaw += angle_difference(yaw, facing) * (1 - exp(-10 * me.animal.turns_at() * seconds))
	if not is_down: _scoots.stop()
	if heading != null and absf(angle_difference(yaw, heading)) < 0.01: heading = null

# The closest to `way` that whoever sits or lies has room to turn to
func _room_to_turn(way: float) -> float:
	if absf(angle_difference(yaw, way)) <= SAME_WAY_ROUND: return way
	if not _room or minf(absf(angle_difference(_room.asked, way)), absf(angle_difference(_room.yaw, way))) > SAME_WAY_ROUND:
		_room = { asked = way, yaw = way, spots = _resting_spots(yaw), is_known = false }
		_room.spots.look_where_to_turn(emote_now(), way)
	if not _room.is_known:
		if not _room.spots.go_on(LOOKS_FOR): return yaw
		_room.is_known = true
		_room.yaw = _room.spots.found.yaw
	return _room.yaw

# On a bench at a table, or on the way onto it or off it
func _stay(seconds: float) -> void:
	leave_plans()
	speed = 0.0
	var kept := table.keep(body, yaw, seconds, controls.take_jump(), _direction())
	yaw = kept.yaw
	if not body.grounded: me.animal.stop_looping()
	# The camera is behind them when they look up from the board
	if kept.arrived: orbit.yaw += angle_difference(orbit.yaw, yaw + PI)
	if table.is_settled and not emote_now(): act(&"sit")

# --- What there is to do right here

func find_offer(seconds := INF) -> void:
	var kind := &""
	var spot := Vector3.ZERO
	var land := Here.land
	var rack := _find_rack()
	var for_rack := &"returnFloatie" if me.animal.has_floatie else &"takeFloatie"
	if rack and Exact.hypot(body.x - rack.x, body.z - rack.z) < RACK_FIRST:
		kind = for_rack
		spot = Vector3(rack.x, rack.y + RACK_TOP, rack.z)
	var angler := me.angler
	if angler.is_fishing:
		kind = &"hooked" if angler.phase == &"bite" else (&"reel" if angler.phase == &"wait" else &"")
		spot = Vector3(angler.spot.x, ABOVE_WATER, angler.spot.z)
	elif angler.carried and _find_water() != null:
		kind = &"throwBack" if angler.caught.get("kind") == "boot" else &"letGo"
		spot = angler.carried.global_position + Vector3(0, Prize.length_of(angler.caught) / 2, 0)
	elif not kind:
		var fish: Variant = _find_fish()
		if fish != null:
			kind = &"cast"
			spot = Vector3(fish.x, ABOVE_WATER, fish.y)
	var seat := {}
	if is_playing:
		var meal := _find_meal()
		if meal:
			kind = meal.kind
			spot = meal.spot
	if not kind and rack and not angler.phase and not me.skewer.phase:
		kind = for_rack
		spot = Vector3(rack.x, rack.y + RACK_TOP, rack.z)
	if not kind:
		seat = _find_seat()
		if seat:
			kind = &"play"
			var board: Prop = seat.table
			spot = Vector3(board.x, board.y + (ABOVE_TABLE_STANDS if seat.game == "connectFour" else ABOVE_TABLE), board.z)
	if table.sits: kind = &""
	# Sitting down comes before what they can do just as well from there. What's in their paws comes first, and so does a fire that's out.
	_free_seat = _find_free_seat(LOOKS_FOR) if kind in [&"", &"cast", &"cook"] else {}
	if _free_seat:
		kind = &"sit"
		spot = Vector3(_free_seat.x, _free_seat.y + ABOVE_SEAT, _free_seat.z)
	if not _is_settled(kind, seconds): return
	_offered_seat = _free_seat
	if kind == &"cast": _offered_fish = Vector2(spot.x, spot.z)
	if kind:
		var reach: float = Prize.length_of(angler.caught) / 2 if kind == &"letGo" or kind == &"throwBack" else (ABOVE_FOOD if kind in MEALS else SEEN_LARGE.get(kind, SEEN))
		world.above.place_beside(AboveWorld.offer_slot, spot - Vector3(0, reach, 0), reach)
	var next := {}
	if kind: next = { kind = kind, seat = seat } if seat else { kind = kind }
	if next == offer: return
	if not next: world.above.hide_label(AboveWorld.offer_slot)
	if kind == &"hooked": Ui.game.buzz()
	offer = next
	UiState.the.change({ &"offer": next })

# The floaties close by, or null
func _find_rack() -> Prop:
	if not is_playing or sinking >= 0: return null
	for rack: Prop in Here.land.racks:
		if Exact.hypot(body.x - rack.x, body.z - rack.z) < RACK_REACH and absf(body.y - rack.y) < RACK_HIGH: return rack
	return null

# Whether it's time to offer something else. What depends on a few steps, or on a place that is still looked for, only changes once it has been
# something else for a moment, or it would flicker. It never stays once they couldn't do it anymore.
func _is_settled(kind: StringName, seconds: float) -> bool:
	var was: StringName = offer.get("kind", &"")
	if kind != was and kind in CALM_OFFERS and was in CALM_OFFERS and _still_can(was):
		_unsettled += seconds
		if _unsettled < OFFER_STAYS: return false
	_unsettled = 0.0
	return true

func _still_can(what: StringName) -> bool:
	match what:
		# In warm water they sit down wherever they are
		&"sit": return _can_sit() and (_offered_seat.has("yaw") or is_in_water())
		&"cast": return _can_fish()
	return true

func _can_sit() -> bool:
	var emote := emote_now()
	var is_occupied: bool = is_busy() or me.angler.phase or _has_plans() or _before or table.sits or is_out_of_depth() or flight
	return is_playing and body.grounded and not is_occupied and not is_touching() and emote != &"sit" and not Animal.is_lying(emote)

# Where to sit on a log, on a bench or in warm water, for those who have nothing else to do: { x, y, z, yaw }, or empty
func _find_free_seat(micro := INF) -> Dictionary:
	if not _can_sit(): return {}
	# Anywhere in the water does, and that's offered in the middle of it
	for spring in Here.land.springs:
		if is_in_water() and Exact.hypot(body.x - spring.x, body.z - spring.z) < Spot.SPRING.radius: return { x = spring.x, y = spring.water, z = spring.z }
	return _seats.find(Here.land, _things(), body, me.animal, _all_others(), micro)

# A free seat to play at, for those who have nothing else to do
func _find_seat() -> Dictionary:
	var is_occupied: bool = me.angler.phase or me.skewer.phase or _has_plans() or is_out_of_depth() or flight
	if not is_playing or is_occupied or not body.grounded or is_touching(): return {}
	return table.find_seat(body.place())

# Plays that at the table close by, or next at the one where they sit
func play_game(game: String) -> void:
	if table.sits:
		table.want(game)
		return
	var seat := _find_seat()
	if seat: _sit_down(seat, game)

# Walks to a seat and sits down there
func _sit_down(free: Dictionary, game: String) -> void:
	if is_hidden:
		me.warn("Nobody can see me", NO_SEAT)
		return
	if Animal.is_lasting(emote_now()): stop_emote()
	_stop_walking()
	leave_plans(false, false, true, true)
	me.thrower.stop()
	_go_on_to_seat(table.way_to(free, body.place()), 0, free, game)

func _go_on_to_seat(spots: Array, i: int, free: Dictionary, game: String) -> void:
	if i >= spots.size():
		_seat = {}
		_halt()
		tell()
		session.sit_down(free.at, free.seat, game)
		return
	var spot: Vector2 = spots[i]
	var way: float = free.yaw
	if i + 1 < spots.size(): way = atan2(spots[i + 1].x - spot.x, spots[i + 1].y - spot.y)
	_seat = { x = spot.x, z = spot.y, yaw = way, left = ERRAND_SECONDS, arrive = _go_on_to_seat.bind(spots, i + 1, free, game) }

# What there is to cook, or to do with what's on the stick: { kind, spot }
func _find_meal() -> Dictionary:
	var skewer := me.skewer
	if skewer.food:
		var above := skewer.food.global_position + Vector3(0, ABOVE_FOOD, 0)
		if skewer.phase == &"hold": return { kind = &"eat", spot = above }
		if skewer.stage == &"burning": return { kind = &"takeOffBurning", spot = above }
		return { kind = &"takeOffDone" if skewer.stage == &"golden" else &"takeOff", spot = above }
	var land := Here.land
	var fire := land.fire_near(body.x, body.z)
	var is_occupied: bool = skewer.phase or me.angler.is_fishing or _has_plans() or is_out_of_depth()
	var far := Exact.hypot(body.x - fire.x, body.z - fire.z)
	if far > COOK_SEATED or not body.grounded or is_occupied or is_touching(): return {}
	var burns := Here.burns_near(body.x, body.z)
	var reach := COOK_OFFERED if not _sits_at(fire) else (COOK_SEATED if burns else KINDLES_SEATED)
	if far > reach: return {}
	if burns and Movement.is_in_fire(land, body.place()): return {}
	var caught: Dictionary = me.angler.caught if me.angler.carried else {}
	if me.angler.phase and not (caught and Cooking.is_edible(caught)): return {}
	return { kind = (&"cookCatch" if caught else &"cook") if burns else &"kindle", spot = Vector3(fire.x, body.y + ABOVE_FIRE, fire.z) }

# Whether they sit on a log or a bench that faces that fire, which can be further away than it's offered otherwise
func _sits_at(fire: Point) -> bool:
	var there := Vector2(fire.x - body.x, fire.z - body.z)
	return there.dot(Vector2(sin(yaw), cos(yaw))) > 0.0 and _sits_on_seat()

# Goes to where the stick reaches the fire, next to whoever stands there already, and cooks. One of `Cooking.FOODS`, or "catch".
func cook(food: String) -> void:
	if not is_playing: return
	# Whatever else is offered right now, like to sit down
	var meal: StringName = _find_meal().get("kind", &"") if not table.sits else &""
	if not meal in [&"cook", &"cookCatch"]:
		me.warn("My paws are full" if is_busy() else "The fire has to burn first" if meal == &"kindle" else "I have to be closer to a fire", WARNS)
		return
	var fire := Here.land.fire_near(body.x, body.z)
	var way := atan2(body.x - fire.x, body.z - fire.z)
	var best := Vector2.INF
	for i in BESIDE_FIRE:
		var turned := ceilf(i / 2.0) * (BESIDE_TURN if i % 2 else -BESIDE_TURN)
		var spot := Vector2(fire.x + sin(way + turned) * COOK_AT, fire.z + cos(way + turned) * COOK_AT)
		if best == Vector2.INF: best = spot
		if Here.land.is_blocked(spot.x, spot.y): continue
		if _others.values().any(func(other: RemoteAvatar) -> bool: return Vector2(other.pose.x - spot.x, other.pose.z - spot.y).length() <= ELBOW_ROOM): continue
		best = spot
		break
	if Animal.is_lasting(emote_now()): stop_emote()
	_stop_walking()
	leave_plans(false, false, true, true)
	_unsettled = INF
	_seat = { x = best.x, z = best.y, yaw = atan2(fire.x - best.x, fire.z - best.y), left = ERRAND_SECONDS, arrive = _begin_cooking.bind(food) }

func _begin_cooking(food: String) -> void:
	_seat = {}
	_halt()
	# The camp has to know that they've stopped, or the last step would take it off the fire again
	tell()
	me.thrower.stop()
	session.cook(food)

func take_offer() -> void:
	if table.sits:
		table.next()
		return
	_unsettled = INF
	match offer.get("kind", &""):
		# Whoever is there first picks one of them
		&"play": if offer.seat.other: _sit_down(offer.seat, offer.seat.game)
		&"sit":
			_stop_walking()
			if _offered_seat.has("yaw"): _sit_on(_offered_seat)
			else: emote(&"sit")
		&"kindle": session.kindle()
		&"cookCatch": cook("catch")
		&"takeOff", &"takeOffDone", &"takeOffBurning": session.take_off()
		&"eat": session.eat()
		&"takeFloatie", &"returnFloatie":
			_wear_floatie(offer.kind == &"takeFloatie")
		&"cast": _cast()
		&"reel", &"hooked": session.reel()
		&"letGo", &"throwBack":
			var water: Variant = _find_water()
			if water != null: _let_go(water)

func _wear_floatie(on: bool) -> void:
	me.animal.has_floatie = on
	session.set_floatie(on)

# Puts a floatie on or takes it off, away from the racks as well. Not where only that keeps them from going under.
func toggle_floatie() -> void:
	if not is_playing: return
	if sinking >= 0: me.warn("Too late!", WARNS)
	elif me.animal.has_floatie and not flight and Here.land.is_deep(body.x, body.z, body.y): me.warn("Too deep here", WARNS)
	else: _wear_floatie(not me.animal.has_floatie)

# Where the player's line would go: into the water ahead, if they're standing or sitting still. A Vector2, or null.
func _find_fish() -> Variant: return _fish_towards(yaw) if _can_fish() else null

func _can_fish() -> bool:
	var emote := emote_now()
	var is_settled := _seat.has("is_aside") or (speed < 0.1 and heading == null)
	var is_occupied: bool = me.angler.phase or me.skewer.phase or _has_plans() or _before or is_out_of_depth()
	return is_playing and body.grounded and is_settled and not is_occupied and (not emote or emote == &"sit")

func _fish_towards(way: float) -> Variant:
	for distance in CASTS:
		var spot := Vector2(body.x + sin(way) * distance, body.z + cos(way) * distance)
		if Here.land.has_fish(spot.x, spot.y): return spot
	return null

# Where to throw back a catch, if there's water close by
func _find_water() -> Variant:
	if not is_playing or is_out_of_depth() or is_touching() or Animal.is_lying(emote_now()) or body.y > THROWS_FROM: return null
	for turned in AROUND:
		var spot: Variant = _fish_towards(yaw + turned)
		if spot != null: return spot
	return null

func _let_go(to: Vector2) -> void:
	if not me.angler.carried: return
	session.release(to.x, to.y)
	me.angler.release(to)
	# Ready for the next one
	if speed < 0.1 and emote_now() != &"sit": _face_to(to.x, to.y)

func _cast() -> void:
	if not _can_fish(): return
	var spot := _offered_fish
	leave_plans(false, false, false, true)
	_halt()
	# The camp has to know that they've stopped, or it takes the last step for leaving again
	tell()
	me.thrower.stop()
	session.cast(spot.x, spot.y)
	me.angler.cast(spot)

# --- Snowballs

# Which way there's snow to make one of, for someone who has their paws free, or null
func _snow_way() -> Variant:
	if table.sits or me.thrower.phase or is_busy() or me.angler.phase or is_out_of_depth() or not body.grounded: return null
	# Both where everyone is and in what this player sees, which they can choose
	for season: String in [session.season(), world.season_seen()]:
		if not Here.land.has_snow(season, body.place()): return null
	var way := Footing.way_to_snow(Here.land, body.x, body.z, yaw)
	return null if is_nan(way) else way

# Now and then, as nobody has to know right away
func find_snow(seconds: float) -> void:
	_snow_seen += seconds
	if _snow_seen < SNOW_SEEN: return
	_snow_seen = 0.0
	var now := &""
	if is_playing: now = &"held" if me.thrower.phase else (&"near" if session.camp and _snow_way() != null else &"")
	UiState.the.change({ &"snowball": now })

# Where the player's snowball would go: { from, velocity, target }
func aimed() -> Dictionary:
	var from := Snowballs.paw_of(body.place(), orbit.yaw + PI, Vector2(body.vx, body.vz))
	return { from = from }.merged(Snowballs.aim(from, orbit.yaw + PI, orbit.pitch, _others.values()))

# Makes a snowball, or throws the one they have
func snowball() -> void:
	if not is_playing or is_out_of_depth() or scooping > 0 or table.sits: return
	if me.thrower.is_ready:
		var thrown := aimed()
		var way := atan2(thrown.velocity.x, thrown.velocity.z)
		me.thrower.throw(way)
		tell()
		session.throw_snowball(thrown.from, thrown.velocity)
		world.throw(session.you, thrown.from, thrown.velocity)
		# Whoever stands there turns along
		if speed < 0.1 and emote_now() != &"sit": _turn_to(way)
		return
	if me.thrower.phase or not body.grounded or _has_plans() or Animal.is_touch(emote_now()): return
	if is_busy() or me.angler.phase:
		me.warn("My paws are full", WARNS)
		return
	var snow: Variant = _snow_way()
	if snow == null:
		me.warn("No snow here", WARNS)
		return
	if Animal.is_lasting(emote_now()) and emote_now() != &"sit": stop_emote()
	scooping = SnowballRules.SCOOP
	_turn_to(snow)
	_halt()
	tell()
	session.make_snowball()
	me.thrower.scoop()
