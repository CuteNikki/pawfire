class_name SnowInReach
extends PlayerPart
# Snow close enough to make a snowball of, and where the player throws that

# How often it looks for snow within reach, in seconds
const SNOW_SEEN := 0.25

# How much longer they have their paws in the snow, in seconds, and stay where they are
var scooping := 0.0
# How long ago it looked for snow, in seconds
var _seen := 0.0

# Which way there's snow to make one of, for someone who has their paws free, or null
func _way() -> Variant:
	if table.sits or me.thrower.phase or player.is_busy() or me.angler.phase or player.water.is_out_of_depth() or not body.grounded: return null
	# Both where everyone is and in what this player sees, which they can choose
	for season: String in [session.season(), world.season_seen()]:
		if not Here.land.has_snow(season, body.place()): return null
	var way := Footing.way_to_snow(Here.land, body.x, body.z, player.yaw, heaven.weather_now.snow_blown)
	return null if is_nan(way) else way

# Now and then, as nobody has to know right away
func find(seconds: float) -> void:
	_seen += seconds
	if _seen < SNOW_SEEN: return
	_seen = 0.0
	var now := &""
	if player.is_playing: now = &"held" if me.thrower.phase else (&"near" if session.camp and _way() != null else &"")
	UiState.the.change({ &"snowball": now })

# Where the player's snowball would go: { from, velocity, target }
func aimed() -> Dictionary:
	var from := Snowballs.paw_of(body.place(), orbit.yaw + PI, Vector2(body.vx, body.vz))
	return { from = from }.merged(Snowballs.aim(from, orbit.yaw + PI, orbit.pitch, player.others.values()))

# Whether they still have their paws in the snow in this frame, and do nothing else
func scoop(seconds: float) -> bool:
	scooping = maxf(0.0, scooping - seconds)
	if not scooping > 0: return false
	controls.take_jump()
	controls.take_sink()
	if player.heading != null: player.yaw += angle_difference(player.yaw, player.heading) * (1 - exp(-14 * seconds))
	return true

# Makes a snowball, or throws the one they have
func make_or_throw() -> void:
	if not player.is_playing or player.water.is_out_of_depth() or scooping > 0 or table.sits: return
	if me.thrower.is_ready:
		var thrown := aimed()
		var way := atan2(thrown.velocity.x, thrown.velocity.z)
		me.thrower.throw(way)
		player.tell()
		session.throw_snowball(thrown.from, thrown.velocity)
		world.fight.throw(session.you, thrown.from, thrown.velocity)
		# Whoever stands there turns along
		if player.speed < 0.1 and player.emote_now() != &"sit": player.turn_to(way)
		return
	if me.thrower.phase or not body.grounded or player.has_plans() or Animal.is_touch(player.emote_now()): return
	if player.is_busy() or me.angler.phase:
		me.warn("My paws are full", Player.WARNS)
		return
	var snow: Variant = _way()
	if snow == null:
		me.warn("No snow here", Player.WARNS)
		return
	if Animal.is_lasting(player.emote_now()) and player.emote_now() != &"sit": player.stop_emote()
	scooping = SnowballRules.SCOOP
	player.turn_to(snow)
	player.halt()
	player.tell()
	session.make_snowball()
	me.thrower.scoop()
