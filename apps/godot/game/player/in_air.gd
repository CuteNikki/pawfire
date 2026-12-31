class_name InAir
extends PlayerPart
# Flying, for those who look after the game: taking off, up there, and down again

# How quickly those who fly get to their speed, and stop
const FLIGHT_EASE := 7.0
# The same for up and down, where there's nothing around to see it coming, and how fast that is in a hurry, in m/s
const LIFT_EASE := 5.0
const LIFT_FAST := 18.0

# Whether they fly, as those who look after the game can (&"up"), or are on their way down from that (&"landing")
var phase := &""
# How fast they fly, in m/s
var _drift := Vector3.ZERO

# Takes off, or comes down again. Only those who look after the game can.
func fly(on: bool) -> void:
	if on and phase == &"landing":
		# Still allowed to until they are down, and caught in the middle of the fall
		phase = &"up"
		_drift = Vector3(body.vx, body.rise, body.vz)
		_show()
	elif on: session.set_flying(true)
	elif phase:
		phase = &"landing"
		_show()
		body.vx = _drift.x
		body.vz = _drift.z
		body.rise = _drift.y
		body.pace = clampf(_fast(), Movement.WALK_SPEED, Movement.RUN_SPEED)
		if not Here.land.is_too_far(body.x, body.z): return
		# There's nothing out there to land on
		_slow_down(0.0)
		var shore := Here.land.shore_near(body.x, body.z)
		# Looking inland, with the camera out over the water: behind them there may be nothing but the bank
		orbit.yaw = atan2(body.x - shore.x, body.z - shore.z)
		player.yaw = orbit.yaw + PI
		body.x = shore.x
		body.z = shore.z
		orbit.snap(player.eyes())

# What the server says about it
func be_ghost(hidden: bool, flying: bool) -> void:
	player.is_hidden = hidden
	# Until they are down, the server lets them fall from as high as they are
	if not flying:
		if phase: _slow_down(0.0)
		phase = &""
	elif phase != &"landing":
		# As fast as they are now, not as they were when they last flew. Even out of the water while they're going under.
		if player.water.sinking >= 0: _drift = Vector3.ZERO
		elif not phase: _drift = Vector3(body.vx, body.rise, body.vz)
		phase = &"up"
		player.water.sinking = -1.0
	_show()

# Taking off has to wait for the server, but not coming down, or going up again before that. The server calls it flying until they
# are down, and whatever turns flying on and off goes by what's shown.
func _show() -> void:
	var flies := phase == &"up"
	if session.ghost.flying != flies: session.update({ ghost = { hidden = session.ghost.hidden, flying = flies } })

# They may still fall, but not go on to where they flew
func stop_drifting() -> void: _drift = Vector3.ZERO

func _fast() -> float: return Exact.hypot(body.vx, body.vz)

# To no more than anyone can run, or to the `least` share of how fast they are if that's still faster
func _slow_down(least: float) -> void:
	var share := minf(1.0, maxf(least, Movement.RUN_SPEED / maxf(_fast(), 0.001)))
	body.vx *= share
	body.vz *= share

# Whether they are up there in this frame, and not on their feet
func go_on(seconds: float) -> bool:
	if phase == &"up":
		if table.sits:
			# Nobody can play from up there
			table.forget()
			session.get_up()
		_soar(seconds)
		return true
	# They glide on for a moment, as when they stop up there
	if phase == &"landing": _slow_down(exp(-FLIGHT_EASE * seconds))
	# Down on a fire is down as well, though nobody gets to stand there: it sends them up again like everyone else
	var is_down := body.grounded or (body.rise <= Movement.HOT_SPEED and Movement.is_in_fire(Here.land, body.place()))
	# Once the server hears of it, it puts back whoever is faster than anyone on foot
	if phase == &"landing" and is_down and _fast() <= Movement.RUN_SPEED + 0.01:
		phase = &""
		player.tell()
		session.set_flying(false)
	# Whoever was on their way up when they stopped flying doesn't stop dead
	if phase == &"landing" and body.rise > 0: body.rise *= exp(-LIFT_EASE * seconds)
	return false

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
	if way.x or way.z: player.yaw += angle_difference(player.yaw, atan2(way.x, way.z)) * (1 - exp(-10 * seconds))
	if way: me.animal.stop_looping()
	# There's nothing up there to sit or lie on
	if player.emote_now() == &"sit" or Animal.is_lying(player.emote_now()): player.stop_emote()
	player.crouch.low = 0
	player.speed = Vector2(_drift.x, _drift.z).length()
	player.leave_plans()
