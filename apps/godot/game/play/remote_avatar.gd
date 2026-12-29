class_name RemoteAvatar
extends Avatar
# Another player (avatar.ts)

# How far shadows can fall into the picture from outside of it: those of fires and lamps are long at night
const AWAY := 14.0
# How many seconds may pass until someone moves their limbs again: out of the picture, and by how far away they are, in metres on a usual
# screen, usually and in a crowd. Where they are is always up to date. A screen that shows 60 frames a second never leaves one out up to FAR.
const UNSEEN := 1.0 / 8
const NEAR := { usual = 7.0, crowded = 4.0 }
const QUICK := 1.0 / 75
const FAR := { usual = 22.0, crowded = 16.0 }
const SLOW := 1.0 / 32
# What they do is seen this much later than where they are, in ms
const EMOTES_WAIT := 50.0
# For how long after they began something they can still be on their way there, in seconds
const ARRIVES_LATE := 0.3
# Those of what they hold that would have a shadow, if they were closer, and how often to look for them, in ms
const BARE := &"without shadow"
const LOOKS_EVERY := 1000.0

# How long someone takes to grow when they come, and to shrink again when they leave, in seconds, and how small that is as a share
const COMES := 0.4
const LEAVES := 0.3
const SMALLEST := 0.01

var id := ""
var motion: RemoteMotion
# Whether they're far away behind the camera, where not even their shadow matters
var is_away := false
# Whether they only stand around in this frame, with every limb where it was, and seconds since what they hold last moved
var rests := false
var holding_owed := 0.0
# Seconds that passed since they last moved a limb. They begin anywhere, for not all of them to do so in the same frame.
var _owed := randf() * SLOW
# Whether what they hold has no shadow, as they are too far away for that, and when to look for something new among it
var _is_bare := false
var _looks_at := 0.0
# While they come or leave
var _grows: Tween
# What they do next: { emote, dance, to, seed, at }
var _pending := {}

func _init(player: Dictionary, its_motion: RemoteMotion) -> void:
	super(player.look, player.name, Animal.ARRIVES)
	id = player.id
	motion = its_motion
	animal.set_who(id)
	place(Pose.from(player.pose))
	animal.has_floatie = player.floatie
	if player.light: lamp.hold()
	tag.is_afk = player.get("afk", false)
	if player.fishing: angler.cast(Vector2(player.fishing.x, player.fishing.z), true)
	if player.carries: angler.carry(player.carries)
	if player.snack: skewer.take(player.snack, true)
	if player.snowball: thrower.have()
	if player.emote: act_out(StringName(player.emote), dance_of(player.dance))

# Gets there out of nothing, instead of from one frame to the next
func come() -> void:
	_be_as_big_as(SMALLEST)
	_grows = create_tween()
	_grows.tween_method(_be_as_big_as, SMALLEST, 1.0, COMES).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# Goes the same way, and is gone after that. Nobody moves them anymore.
func leave() -> void:
	if _grows: _grows.kill()
	_grows = create_tween()
	_grows.tween_method(_be_as_big_as, scale.x, SMALLEST, LEAVES).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_grows.tween_callback(queue_free)

# Around where they stand, with all that they hold
func _be_as_big_as(share: float) -> void: transform = Transform3D(Basis.from_scale(Vector3.ONE * share), at() * (1.0 - share))

static func dance_of(dance: Variant) -> Choreography: return Choreography.new(int(dance.seed), dance.since) if dance else null

# Emotes wait as long as positions do, or a player would sit down before they arrive
func play_later(event: Dictionary, now: float) -> void:
	var to: Variant = event.get("to")
	var times: Variant = event.get("seed")
	_pending = {
		emote = StringName(event.emote) if event.emote else &"", dance = dance_of(event.get("dance")), to = to if to else "",
		times = int(times) if times != null else -1, at = now + motion.delay() + EMOTES_WAIT,
	}

func _cast_held(now: float) -> void:
	_is_bare = animal.is_far
	_looks_at = now + LOOKS_EVERY
	const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: Node in [angler, skewer, thrower, lamp]:
		for one: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			if _is_bare and one.cast_shadow == ON:
				one.cast_shadow = OFF
				one.add_to_group(BARE)
			elif not _is_bare and one.is_in_group(BARE):
				one.cast_shadow = ON
				one.remove_from_group(BARE)

# `distance` is how far away the camera is, `away` the player, and `is_seen` whether they're in the picture. `now` is this device's
# clock. Returns whether what's above them can be seen.
func show_at(clock: ServerClock, now: float, seconds: float, view: float, distance: float, away: float, is_seen: bool, is_crowded: bool) -> bool:
	var to := motion.at(clock.playback_time(now))
	animal.set_distance(distance, is_crowded)
	if animal.is_far != _is_bare or (_is_bare and now >= _looks_at): _cast_held(now)
	is_away = not is_seen and distance > AWAY
	var has_label := fade_label(away, is_crowded)
	_owed += seconds
	# From far away nobody sees every little move, but where they are matters
	var room := &"crowded" if is_crowded else &"usual"
	var seems := distance * Animal.smaller()
	var every := UNSEEN if not is_seen else (SLOW if seems > FAR[room] else (QUICK if seems > NEAR[room] else 0.0))
	rests = _owed < every and not _pending
	if rests:
		if to.x != pose.x or to.y != pose.y or to.z != pose.z or to.yaw != pose.yaw:
			place(to)
			rests = false
		return has_label
	var passed := _owed
	_owed = 0.0
	# The last bit of the way there may be late, and wouldn't be the way off again
	if animal.emote_seconds > ARRIVES_LATE and moves_on(to, (to.y - pose.y) / passed if passed else 0.0): animal.stop_looping()
	if _pending and now >= _pending.at:
		if _pending.emote: act_out(_pending.emote, _pending.dance, _pending.to, _pending.times)
		else: animal.stop_looping()
		_pending = {}
	update(to, passed, clock.time(now), view, motion.moment, motion.outing)
	return has_label
