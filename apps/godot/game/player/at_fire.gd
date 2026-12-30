class_name AtFire
extends PlayerPart
# The player at a fire: what they can cook there, and where they stand for that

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
# How high above the ground at the fire that's offered, and above the food what there is to do with it, in metres
const ABOVE_FIRE := 1.15
const ABOVE_FOOD := 0.15

# What there is to cook, or to do with what's on the stick: { kind, spot }
func find_meal() -> Dictionary:
	var skewer := me.skewer
	if skewer.food:
		var above := skewer.food.global_position + Vector3(0, ABOVE_FOOD, 0)
		if skewer.phase == &"hold": return { kind = &"eat", spot = above }
		if skewer.stage == &"burning": return { kind = &"takeOffBurning", spot = above }
		return { kind = &"takeOffDone" if skewer.stage == &"golden" else &"takeOff", spot = above }
	var land := Here.land
	var fire := land.fire_near(body.x, body.z)
	var is_occupied: bool = skewer.phase or me.angler.is_fishing or player.has_plans() or player.water.is_out_of_depth()
	var far := Exact.hypot(body.x - fire.x, body.z - fire.z)
	if far > COOK_SEATED or not body.grounded or is_occupied or player.is_touching(): return {}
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
	return there.dot(Vector2(sin(player.yaw), cos(player.yaw))) > 0.0 and player.resting.sits_on_seat()

# Goes to where the stick reaches the fire, next to whoever stands there already, and cooks. One of `Cooking.FOODS`, or "catch".
func cook(food: String) -> void:
	if not player.is_playing: return
	# Whatever else is offered right now, like to sit down
	var meal: StringName = find_meal().get("kind", &"") if not table.sits else &""
	if not meal in [&"cook", &"cookCatch"]:
		me.warn("My paws are full" if player.is_busy() else "The fire has to burn first" if meal == &"kindle" else "I have to be closer to a fire", Player.WARNS)
		return
	var fire := Here.land.fire_near(body.x, body.z)
	var way := atan2(body.x - fire.x, body.z - fire.z)
	var best := Vector2.INF
	for i in BESIDE_FIRE:
		var turned := ceilf(i / 2.0) * (BESIDE_TURN if i % 2 else -BESIDE_TURN)
		var spot := Vector2(fire.x + sin(way + turned) * COOK_AT, fire.z + cos(way + turned) * COOK_AT)
		if best == Vector2.INF: best = spot
		if Here.land.is_blocked(spot.x, spot.y): continue
		if player.others.values().any(func(other: RemoteAvatar) -> bool: return Vector2(other.pose.x - spot.x, other.pose.z - spot.y).length() <= ELBOW_ROOM): continue
		best = spot
		break
	if Animal.is_lasting(player.emote_now()): player.stop_emote()
	player.stop_walking()
	player.leave_plans(false, false, true, true)
	player.offers.go_away()
	player.resting.seat = { x = best.x, z = best.y, yaw = atan2(fire.x - best.x, fire.z - best.y), left = Player.ERRAND_SECONDS, arrive = _begin_cooking.bind(food) }

func _begin_cooking(food: String) -> void:
	player.resting.seat = {}
	player.halt()
	# The camp has to know that they've stopped, or the last step would take it off the fire again
	player.tell()
	me.thrower.stop()
	session.cook(food)
