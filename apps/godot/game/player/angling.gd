class_name Angling
extends PlayerPart
# Where the player's line goes, and what they caught when they let go of it. What it looks like is up to `Angler`.

# How far ahead there may be fish, in metres, the best distance first
const CASTS: Array[float] = [3.4, 2.8, 4.0, 2.3, 4.6, 5.2]
# Where there may be water to throw something into: straight ahead first, and then further and further to the sides
const AROUND: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]
# The highest above the sea that someone can throw something back from, in metres
const THROWS_FROM := 4.0

# Where the player's line would go: into the water ahead, if they're standing or sitting still. A Vector2, or null.
func find_fish() -> Variant: return _fish_towards(player.yaw) if can_fish() else null

func can_fish() -> bool:
	var emote := player.emote_now()
	var is_settled := player.resting.seat.has("is_aside") or (player.speed < 0.1 and player.heading == null)
	var is_occupied: bool = me.angler.phase or me.skewer.phase or player.has_plans() or player.way_back.before or player.water.is_out_of_depth()
	return player.is_playing and body.grounded and is_settled and not is_occupied and (not emote or emote == &"sit")

func _fish_towards(way: float) -> Variant:
	for distance in CASTS:
		var spot := Vector2(body.x + sin(way) * distance, body.z + cos(way) * distance)
		if Here.land.has_fish(spot.x, spot.y): return spot
	return null

# Where to throw back a catch, if there's water close by
func find_water() -> Variant:
	if not player.is_playing or player.water.is_out_of_depth() or player.is_touching() or Animal.is_lying(player.emote_now()) or body.y > THROWS_FROM: return null
	for turned in AROUND:
		var spot: Variant = _fish_towards(player.yaw + turned)
		if spot != null: return spot
	return null

func let_go(to: Vector2) -> void:
	if not me.angler.carried: return
	var fished := Vector2(me.angler.spot.x, me.angler.spot.z)
	session.release(to.x, to.y)
	me.angler.release(to)
	if player.speed >= 0.1 or player.emote_now() == &"sit": return
	# Ready for the next one: back to where they fished if they are still there, as the camera looks that way
	if _is_in_reach(fished): to = fished
	player.face_to(to.x, to.y)

func _is_in_reach(spot: Vector2) -> bool: return spot.distance_to(Vector2(body.x, body.z)) <= CASTS.max() + 0.1 and Here.land.has_fish(spot.x, spot.y)

func cast() -> void:
	if not can_fish(): return
	var spot := player.offers.offered_fish
	player.leave_plans(false, false, false, true)
	player.halt()
	# The camp has to know that they've stopped, or it takes the last step for leaving again
	player.tell()
	me.thrower.stop()
	session.cast(spot.x, spot.y)
	me.angler.cast(spot)
