class_name RemoteAvatar
extends Avatar
# Another player (avatar.ts)

# How far shadows can fall into the picture from outside of it: those of fires and lamps are long at night
const AWAY := 14.0
# How many seconds may pass until someone moves their limbs again: out of the picture, and by how far away they are, in metres on a usual
# screen, usually and in a crowd. Where they are is always up to date. A screen that shows 60 frames a second never leaves one out up to FAR.
const UNSEEN := 1.0 / 8
# And right next to it, where their shadow may still be in there
const BESIDE := 1.0 / 16
const NEAR := { usual = 7.0, crowded = 4.0 }
const QUICK := 1.0 / 75
const FAR := { usual = 22.0, crowded = 16.0 }
const SLOW := 1.0 / 32
# With frames that take this long, everything there is moves in each of them
const SLOWEST := 1.0 / 20
# Whoever only breathes or looks around hardly changes from one frame to the next. They wait until something on them has moved by this many
# pixels of the picture, but no longer than that many seconds: up close, and beyond NEAR and FAR.
const STEP := 0.8
const CALM := 1.0 / 28
const CALM_NEAR := 1.0 / 18
const CALM_FAR := 1.0 / 12
# Out of the picture it's only about their shadow, which is softer than they are, and from AWAY on there's not even that
const CALM_UNSEEN := 1.0 / 3
const CALM_AWAY := 1.0
const SOFTER := 3.0
# Nor longer than this while a foot of theirs may come down, or it would be heard too late
const IN_TIME := 1.0 / 30
# How fast a lantern or a fish on a hook seems to swing, in m/s
const SWINGS := 0.15
# What they do with a stick or a snowball that needs no care
const STILL_THERE: Array[StringName] = [&"", &"hold"]
# By how much those times differ, for not all of them to do it in the same frame
const APART := 0.2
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
# Whether they only stand around in this frame, with every limb where it was, and seconds since `use_paws`
var rests := false
var holding_owed := 0.0
# Seconds that passed since they last moved a limb. They begin anywhere, for not all of them to do so in the same frame.
var _owed := randf() * SLOW
var _tag_owed := 0.0
var _patience := randf_range(1.0 - APART, 1.0 + APART)
# Whether what they hold has no shadow, as they are too far away for that, and when to look for something new among it
var _is_bare := false
var _looks_at := 0.0
# Whether they fade, as the camera is about to be in them
var _makes_way := false
# While they come or leave
var _grows: Tween
# What they do next: { emote, dance, to, seed, at }
var _pending := {}

func _init(player: Dictionary, its_motion: RemoteMotion) -> void:
	super(player.look, player.name, Figure.ARRIVES)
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

# Their name is above them, as high as they are by now
func label_spot() -> Vector3: return transform * super()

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

# `distance` is how far away the camera is, `away` the player, and `is_seen` whether they're in the picture, and `is_beside` whether
# at least their shadow may be. `now` is this device's clock, and `time` the server's. Returns whether what's above them can be seen.
func show_at(time: float, now: float, seconds: float, view: float, distance: float, away: float, is_seen: bool, is_beside: bool, is_crowded: bool) -> bool:
	var to := motion.at(time - ServerClock.PLAYBACK_DELAY)
	animal.set_distance(distance, is_crowded)
	animal.is_heard = away <= Noises.STEPS
	if animal.is_far != _is_bare or (_is_bare and now >= _looks_at): _cast_held(now)
	is_away = not is_beside and distance > AWAY
	var has_bubbles := tag.has_bubbles()
	var has_label := fade_label(away, is_crowded, has_bubbles)
	_owed += seconds
	holding_owed += seconds
	# From further away nobody sees every little move, but where they are matters
	var seems := distance * Figure.smaller()
	var is_near: bool = seems <= (NEAR.crowded if is_crowded else NEAR.usual)
	var is_distant: bool = seems > (FAR.crowded if is_crowded else FAR.usual)
	looks_less = not is_near
	var has_moved := not motion.stays and (to.x != pose.x or to.y != pose.y or to.z != pose.z or to.yaw != pose.yaw)
	var every := BESIDE if is_beside else UNSEEN
	if is_seen: every = SLOW if is_distant else (0.0 if is_near else QUICK)
	# Those far away leave out at least every second frame, also where frames take longer than that
	var is_too_soon: bool = _owed < every or (is_distant and _owed == seconds and seconds < SLOWEST)
	if not is_too_soon and not has_moved and not (_grows and _grows.is_running()): is_too_soon = _owed < _patience * _calm_for(distance, is_seen, CALM_FAR if is_distant else (CALM if is_near else CALM_NEAR))
	rests = is_too_soon and not _pending
	# The dots of whoever writes jump up and down, however calm they are
	_tag_owed = _tag_owed + seconds if has_bubbles else 0.0
	if _tag_owed > 0.0 and _tag_owed >= (0.0 if is_near else SLOW):
		tag.update(_tag_owed)
		_tag_owed = 0.0
	if rests:
		if has_moved:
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
	update(to, passed, time, view, motion.moment, motion.outing)
	return has_label

# Has them fade while the camera is within so many metres of them
func make_way(away: float, within: float, seconds: float) -> void:
	_makes_way = away < within + (Company.FURTHER if _makes_way else 0.0)
	animal.fade(move_toward(animal.figure.gone, float(_makes_way), seconds / Company.FADES))

# What they hold only moves along with them, so this is only for those who don't rest
func use_paws(_seconds: float, time: float, people: Array[Animal], _reaches := true) -> void:
	super(holding_owed, time, people, true)
	holding_owed = 0.0

# Only `show_at` does, see there
func _update_tag(_seconds: float) -> void: pass

# How many seconds it takes until anything on them has moved by enough to be seen from there, in metres, and `most` for those who are seen
func _calm_for(distance: float, is_seen: bool, most: float) -> float:
	var moves := animal.moves
	var is_at_it := angler.phase or skewer.makes_room or not (skewer.phase in STILL_THERE and thrower.phase in STILL_THERE)
	if is_at_it or lamp.on: moves = maxf(moves, SWINGS)
	var uses_feet := animal.uses_feet()
	if not is_seen and (is_at_it or uses_feet or moves == INF): return 0.0
	if uses_feet: most = minf(most, IN_TIME)
	if is_away: return CALM_AWAY
	if not moves: return most
	var until := STEP * distance * Figure.pixel / minf(1.0, Figure.fineness) / moves
	return minf(until, most) if is_seen else minf(until * SOFTER, CALM_UNSEEN)
