class_name RemoteAvatar
extends Avatar
# Another player (avatar.ts)

# How far shadows can fall into the picture from outside of it: those of fires and lamps are long at night
const AWAY := 14.0
# How many seconds may pass until someone moves again: out of the picture, and further away than so many metres
const UNSEEN := 1.0 / 8
const FAR := 22.0
const SLOW := 1.0 / 24
# What they do is seen this much later than where they are, in ms
const EMOTES_WAIT := 50.0

var id := ""
var motion: RemoteMotion
# Whether they're far away behind the camera, where not even their shadow matters
var is_away := false
# Seconds that passed since they last moved a limb
var _owed := 0.0
# What they do next: { emote, dance, to, seed, at }
var _pending := {}

func _init(player: Dictionary, its_motion: RemoteMotion) -> void:
	super(player.look, player.name)
	id = player.id
	motion = its_motion
	animal.set_who(id)
	place(Pose.from(player.pose))
	animal.has_floatie = player.floatie
	if player.light: lamp.hold()
	if player.fishing: angler.cast(Vector2(player.fishing.x, player.fishing.z), true)
	if player.carries: angler.carry(player.carries)
	if player.snack: skewer.take(player.snack, true)
	if player.snowball: thrower.have()
	if player.emote: animal.play(StringName(player.emote), dance_of(player.dance))

static func dance_of(dance: Variant) -> Choreography: return Choreography.new(int(dance.seed), dance.since) if dance else null

# Emotes wait as long as positions do, or a player would sit down before they arrive
func play_later(event: Dictionary, now: float) -> void:
	var to: Variant = event.get("to")
	var times: Variant = event.get("seed")
	_pending = {
		emote = StringName(event.emote) if event.emote else &"", dance = dance_of(event.get("dance")), to = to if to else "",
		times = int(times) if times != null else -1, at = now + motion.delay() + EMOTES_WAIT,
	}

# `distance` is how far away the camera is, `away` the player, and `is_seen` whether they're in the picture. `now` is this device's
# clock. Returns whether what's above them can be seen.
func show_at(clock: ServerClock, now: float, seconds: float, view: float, distance: float, away: float, is_seen: bool, is_crowded: bool) -> bool:
	var to := motion.at(clock.playback_time(now))
	animal.set_distance(distance, is_crowded)
	is_away = not is_seen and distance > AWAY
	var has_label := fade_label(away, is_crowded)
	_owed += seconds
	# From far away nobody sees every little move, but where they are matters
	var every := UNSEEN if not is_seen else (SLOW if distance > FAR else 0.0)
	if _owed < every and not _pending:
		if to.x != pose.x or to.y != pose.y or to.z != pose.z or to.yaw != pose.yaw: place(to)
		return has_label
	var passed := _owed
	_owed = 0.0
	if moves_on(to, (to.y - pose.y) / passed if passed else 0.0): animal.stop_looping()
	if _pending and now >= _pending.at:
		if _pending.emote: animal.play(_pending.emote, _pending.dance, _pending.to, _pending.times)
		else: animal.stop_looping()
		_pending = {}
	update(to, passed, clock.time(now), view, motion.moment)
	return has_label
