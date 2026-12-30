class_name Player
extends RefCounted
# The player's own character: where it is, how it walks and turns, and what it does with its emotes. Everything else it can do has a
# part of its own, see below. `World` calls it every frame.

# How high the camera looks at, in metres: at those who stand, sit or lie down
const EYE_HEIGHT := 0.85
const EYES_SIT := 0.72
const EYES_LIE := 0.42
# And at those who crouch or are on all fours
const EYES_LOW: Array[float] = [EYE_HEIGHT, 0.68, 0.52]
# Whoever is put further away than this, in metres, is there at once instead of the camera gliding over
const LEAP := 5.0
# How close is close enough, in metres, from where on it slows down, and how long it tries to get there, in seconds
const ARRIVED := 0.04
const SLOW_DOWN := 0.4
const ERRAND_SECONDS := 1.8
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
# How long it says why something doesn't work, in seconds
const WARNS := 2.0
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

# What they do besides walking
var resting: Resting
var way_back: WayBack
var neighbors: Neighbors
var errands: Errands
var water: InWater
var flight: InAir
var crouch: Crouch
var offers: Offers
var at_fire: AtFire
var angling: Angling
var way_to_table: WayToTable
var snow: SnowInReach

# Where they are and how they move
var body := Body.new()
var yaw := 0.0
var speed := 0.0
var is_playing := false
var is_hidden := false
# Where they turn to on the spot, or null: quickly after a tap of a direction, calmly after a pat or a hug
var heading: Variant = null
var is_calm := false
# Whether they show what they just caught to the camera
var shows := false
# Whether they doze, which `Drowsy` finds out
var dozes := false
# How hard they hop onto something on the way, as a part of a jump, or 0
var hops := 0.0
# How fast they turn when they're calm, in radians a second
var _spin := 0.0
# Which way they walk back to where they were before a pat or a hug, or null
var _faces_back: Variant = null
# How they turn around while they sit or lie
var _scoots := Scoots.new()
# Where they still walked as they chose something to do, or nowhere
var _walked_on := Vector2.ZERO
var _tap_keys := 0
var _tap_left := 0.0
var _counts: Dictionary[StringName, int] = {}
var _pose := Pose.new()
var _intent := Intent.new()
# The other players, by their ids
var others: Dictionary[String, RemoteAvatar]:
	get: return world.others

func _init(its_world: World) -> void:
	world = its_world
	session = world.session
	me = world.me
	orbit = world.orbit
	controls = world.controls
	table = world.table
	resting = Resting.new(world)
	way_back = WayBack.new(world)
	neighbors = Neighbors.new(world)
	errands = Errands.new(world)
	water = InWater.new(world)
	flight = InAir.new(world)
	crouch = Crouch.new(world)
	offers = Offers.new(world)
	at_fire = AtFire.new(world)
	angling = Angling.new(world)
	way_to_table = WayToTable.new(world)
	snow = SnowInReach.new(world)

# Where they are now. It's the same Pose every time.
func pose() -> Pose:
	_pose.x = body.x
	_pose.y = body.y
	_pose.z = body.z
	_pose.yaw = yaw
	_pose.speed = speed
	_pose.grounded = body.grounded
	_pose.flies = flight.phase == &"up"
	_pose.low = crouch.low
	_pose.dozes = dozes
	return _pose

func tell() -> void: session.tell_pose(pose(), true)

func emote_now() -> StringName: return me.animal.emote

func is_touching() -> bool: return not errands.errand.is_empty() or Animal.is_touch(emote_now())

# Whether there's something in their paws that goes on while they sit down
func is_busy() -> bool: return me.angler.is_fishing or me.skewer.phase != &""

# Whether they only stand, sit or lie there, with nothing to do, see `Drowsy`
func can_doze() -> bool:
	var emote := emote_now()
	var rests := emote == &"" or emote == &"sit" or (Animal.is_lying(emote) and emote != &"sleep")
	if not is_playing or not rests or crouch.low or speed > SPEED_ASLEEP or not body.grounded or flight.phase or water.sinking >= 0 or (water.is_in_it() and me.place_kind() != &"spring"): return false
	if errands.patting or not errands.errand.is_empty() or not resting.seat.is_empty() or not errands.hands.is_empty() or table.sits: return false
	if is_busy() or me.angler.phase or me.thrower.phase or me.is_typing or me.talks: return false
	return not me.animal.is_patted() and not me.animal.is_burning()

# Where the camera looks at
func eyes(low_as := -1.0) -> Vector3:
	var emote := emote_now()
	var high := low_as if low_as >= 0 else (EYES_LIE if Animal.is_lying(emote) else (EYES_SIT if emote == &"sit" else EYES_LOW[crouch.low]))
	# The camera doesn't go under with them
	return Vector3(body.x, (body.y if water.sinking < 0 else maxf(body.y, -Movement.WADE_DEPTH)) + high, body.z)

# Puts them somewhere, standing still
func move_to(to: Pose) -> void:
	body.stand()
	body.x = to.x
	body.y = to.y
	body.z = to.z
	body.grounded = to.grounded
	yaw = to.yaw
	speed = 0.0
	crouch.low = 0
	water.sinking = -1.0
	resting.seat = {}
	resting.looks = {}
	way_back.before = {}
	heading = null

# Drops everything they were about to do by themselves
func leave_plans(keeps_errand := false, keeps_before := false, keeps_heading := false, keeps_hands := false) -> void:
	resting.seat = {}
	resting.looks = {}
	if not keeps_errand: errands.errand = {}
	if not keeps_before: way_back.before = {}
	if not keeps_heading: heading = null
	if not keeps_hands: errands.hands = {}

func halt() -> void:
	speed = 0.0
	body.vx = 0.0
	body.vz = 0.0

# Where they walk, or nowhere. A key that's still held from before they chose something else doesn't count until it's let go of, or it
# would end that at once.
func direction() -> Vector2:
	var pushed := controls.direction()
	if _walked_on and pushed and absf(pushed.angle_to(_walked_on)) < TURNS_AWAY: return Vector2.ZERO
	_walked_on = Vector2.ZERO
	return pushed

func stop_walking() -> void: _walked_on = controls.direction()

func count_of(emote: StringName) -> int:
	_counts[emote] = wrapi(_counts.get(emote, randi()) + 1, 0, Protocol.SEEDS)
	return _counts[emote]

# The number of a dance with all moves in it
static func _mixed_dance() -> int: return Protocol.DANCE_MOVES.size() + randi() % (Protocol.SEEDS - Protocol.DANCE_MOVES.size())

# Asking for the same thing again ends it, except that whoever lies down rolls over. `move` is one of `Protocol.DANCE_MOVES`.
func emote(picked: StringName, move := "") -> void:
	# On a bench there's only room to sit
	if not is_playing or (table.sits and Animal.is_lasting(picked)): return
	if (water.is_swimming() or flight.phase) and (picked == &"sit" or Animal.is_lying(picked)): return
	var now := emote_now()
	var dance := me.animal.dance()
	var is_same := picked == now and (not move or (dance != null and dance.seed_ == Protocol.DANCE_MOVES.find(move)))
	if is_same and picked != &"lie" and Animal.is_lasting(picked):
		stop_emote()
		return
	# There's only room to sit in a floatie, and in water heads would be below it
	var next := picked
	if Animal.is_lying(picked) and water.is_in_it(): next = &"sit"
	elif picked == &"lie": next = StringName(Looks.lie_down(String(now)))
	if next != picked and next == now: return
	choose(next)
	var soaks := Soaking.place(Here.land, body.place(), resting.places_of_others()) if next == &"sit" and body.grounded and not is_busy() else {}
	if soaks:
		resting.step_to(soaks, act.bind(next))
		return
	# With a line in the water or something over the fire they sit down right here
	if body.grounded and not water.is_in_it() and (Animal.is_lying(next) or (next == &"sit" and not is_busy())):
		resting.rest(next)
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

# Whether they are on their way somewhere, or about to be. That half a step back isn't: nobody chose it, so they can do anything else instead.
func has_plans() -> bool:
	return not errands.errand.is_empty() or not (resting.seat.is_empty() or resting.seat.has("is_aside")) or not (resting.looks.is_empty() or resting.looks.has("is_aside"))

# Gets up, or stops dancing
func stop_emote() -> void:
	if table.sits: return
	choose(&"")
	me.animal.stop_looping()
	session.stop_emote()

# Ends whatever they are in the middle of, for when they're somewhere else all of a sudden
func stop_everything() -> void:
	leave_plans()
	if me.angler.is_fishing:
		me.angler.stop()
		session.stop_fishing()
	me.thrower.stop()
	if table.sits:
		session.get_up()
		table.forget()
	if emote_now(): stop_emote()

# The player picks something to do, so that's what goes on after a pat. Open arms are only for now.
func choose(picked: StringName) -> void:
	if picked == &"openArms": way_back.before = way_back.remember()
	elif errands.patting and way_back.before: way_back.before.emote = &""
	else: way_back.before = {}

func act(what: StringName, dance: Choreography = null, other := "") -> void:
	leave_plans(false, true, true, true)
	if crouch.low and what != &"sit" and not Animal.is_lying(what):
		var place := resting.place_to_stand()
		if not place:
			me.warn("No room to stand up", WARNS)
			return
		if place.x != body.x or place.z != body.z or place.yaw != yaw:
			resting.step_to(place, act.bind(what, dance, other))
			return
	crouch.low = 0
	# Whoever let go of the keys has stopped, even if the next frame is yet to show it. That goes out first, or the last steps
	# would end an emote that lasts until the player moves.
	if not direction():
		halt()
		flight.stop_drifting()
	tell()
	if what != &"sit":
		if me.angler.is_fishing: me.angler.stop()
		me.thrower.stop()
	var times := dance.seed_ if dance else count_of(what)
	me.act_out(what, dance, other, times)
	session.emote(String(what), times, other)

func flat() -> Vector2: return Vector2(body.x, body.z)

func things() -> Array[Prop]: return Here.extras.in_season(StringName(world.season_seen()))

func face_to(x: float, z: float) -> void:
	heading = atan2(x - body.x, z - body.z)
	is_calm = true

# Whether the direction held only turns them for now, towards `way`
func _is_tapping(way: float, seconds: float) -> bool:
	# A stick only has to lean a little for that
	var lean := controls.lean()
	if lean >= 0:
		var turns := lean < LEAN and body.grounded and not is_touching()
		if turns: turn_to(way)
		return turns
	var keys := controls.directions()
	if keys and not _tap_keys:
		var stands := body.grounded and not controls.hurries() and not is_touching() and speed < Movement.WALK_SPEED / 4
		var turns := Animal.is_lasting(emote_now()) or absf(angle_difference(yaw, way)) > TAP_AHEAD
		_tap_left = TAP_SECONDS if stands and turns else 0.0
	else: _tap_left -= seconds
	var taps := keys > 0 and _tap_left > 0
	# Two keys are never let go of at quite the same time, so only another one changes the way
	if taps and keys > _tap_keys: turn_to(way)
	_tap_keys = keys
	return taps

func turn_to(way: float) -> void:
	heading = way
	is_calm = false

# The way to a spot, slowing down close to it
func towards(x: float, z: float) -> Vector2:
	var way := Vector2(x - body.x, z - body.z)
	var distance := way.length()
	return way * minf(1.0, distance / SLOW_DOWN) / distance if distance else Vector2.ZERO

func walk(seconds: float) -> void:
	orbit.keeps_up = flight.phase != &""
	if flight.go_on(seconds): return
	if water.sinking >= 0:
		water.sink(seconds)
		return
	if table.sits:
		way_to_table.stay(seconds)
		return
	if snow.scoop(seconds): return
	var pushed := direction()
	var is_steering := pushed != Vector2.ZERO
	# Up on the keyboard is away from the camera
	var ahead := Vector2(sin(orbit.yaw), cos(orbit.yaw))
	var goes := Vector2(pushed.x * ahead.y + pushed.y * ahead.x, pushed.y * ahead.y - pushed.x * ahead.x)
	var way := atan2(goes.x, goes.y)
	var is_moving := is_steering and not _is_tapping(way, seconds)
	if not is_steering: _tap_keys = 0
	if not is_moving: goes = Vector2.ZERO
	var jumps := _jumps(seconds)
	# Whoever takes over the wheel has changed their mind
	if is_steering or jumps:
		leave_plans(false, false, true)
		set_away(false)
	goes = _follow_plans(goes, seconds, is_steering or jumps)
	var before_x := body.x
	var before_z := body.z
	_step(goes, jumps, seconds)
	if water.swim(): return
	var faced := yaw
	_turn_around(seconds, is_moving, way)
	if not crouch.has_room(seconds):
		# Between two things there's no way on, nor around
		body.x = before_x
		body.z = before_z
		yaw = faced
	if is_moving or not body.grounded: me.animal.stop_looping()
	if seconds > 0: speed = Exact.hypot(body.x - before_x, body.z - before_z) / seconds

# Whether they jump now. Getting up comes first.
func _jumps(seconds: float) -> bool:
	var jumps := controls.take_jump()
	if jumps and (emote_now() == &"sit" or Animal.is_lying(emote_now())):
		stop_emote()
		jumps = false
	return crouch.update(seconds, jumps)

# Where they go by themselves, if it's not the player who decides that
func _follow_plans(goes: Vector2, seconds: float, is_steered: bool) -> Vector2:
	if errands.patting: way_back.before = way_back.remember()
	resting.look_on()
	resting.give_way(seconds)
	resting.step_aside(seconds, is_steered)
	if not is_steered: errands.meet()
	var back := way_back.go(seconds)
	errands.hand_on(seconds)
	hops = 0.0
	_faces_back = null
	if errands.errand: return errands.go_on(goes, seconds)
	if resting.seat: return resting.go_on(goes, seconds)
	if not back: return goes
	goes = towards(back.x, back.z)
	_faces_back = atan2(goes.x, goes.y)
	# Turning around comes first
	return goes * maxf(0.0, cos(angle_difference(yaw, _faces_back)))

func _step(goes: Vector2, jumps: bool, seconds: float) -> void:
	goes *= water.slows()
	_intent.x = goes.x
	_intent.z = goes.y
	if crouch.low and body.grounded:
		_intent.x *= Crouch.LOW_SPEEDS[crouch.low] / Movement.WALK_SPEED
		_intent.z *= Crouch.LOW_SPEEDS[crouch.low] / Movement.WALK_SPEED
	_intent.run = controls.runs() and not crouch.low
	_intent.jump = jumps or hops > 0.0
	_intent.floats = me.animal.has_floatie
	_intent.swims = not me.animal.swimming.is_over()
	_intent.leaps = hops if hops else water.leaps()
	_intent.is_cold = not Here.burns_near(body.x, body.z)
	Movement.step(Here.land, body, _intent, seconds, things())

func _turn_around(seconds: float, is_moving: bool, way: float) -> void:
	if is_moving: yaw += angle_difference(yaw, way) * (1 - exp(-14 * me.animal.turns_at() * seconds))
	if is_moving or is_touching() or me.angler.is_fishing: heading = null
	# Whoever turns away while they hold their arms open means it
	if heading != null and emote_now() == &"openArms": me.animal.other = ""
	shows = me.angler.phase == &"pull" or (me.angler.phase == &"carry" and me.angler.time < Angler.PROUD / 2)
	var facing: Variant = null
	if not is_moving: facing = _faces_back if _faces_back != null else (heading if heading != null else errands.facing())
	# Nor does anyone whirl around who is being patted
	var pats_back := errands.patting != null and emote_now() == &"pat"
	var lies := Animal.is_lying(emote_now())
	var is_down: bool = (lies or emote_now() == &"sit") and body.grounded and not water.is_floating()
	if facing == null or not is_down: resting.room = {}
	else:
		# They swing all of their body around, or their legs
		var is_heading: bool = heading != null and facing == heading
		facing = resting.room_to_turn(facing)
		if is_heading and resting.room.get("is_known", true): heading = facing
	if is_down and (facing != null or _scoots.is_on()): yaw = _scoots.turn(yaw, facing if facing != null else yaw, seconds, lies)
	elif facing != null and (_faces_back != null or shows or pats_back or (heading != null and is_calm)):
		var wanted := clampf(angle_difference(yaw, facing) * CALM_SLOWS, -CALM_SPEED, CALM_SPEED)
		_spin += (wanted - _spin) * (1 - exp(-CALM_EASE * seconds))
		yaw += _spin * seconds
	else:
		_spin = 0.0
		if facing != null: yaw += angle_difference(yaw, facing) * (1 - exp(-10 * me.animal.turns_at() * seconds))
	if not is_down: _scoots.stop()
	if heading != null and absf(angle_difference(yaw, heading)) < 0.01: heading = null
