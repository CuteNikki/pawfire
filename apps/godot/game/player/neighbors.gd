class_name Neighbors
extends PlayerPart
# Who is close enough to the player to do something together, and what that could be

# How close someone has to be to do something together, in metres, and how far they can go before that ends
const NEAR := 2.5
const FAR := 3.0

# Who offers the player something to eat, and until when
var treat := {}
# While this is on, the neighbor stays the same for as long as they're close
var keeps := false
# Whoever that is, and what they could do together, as the interface shows it: empty if nobody is close
var closest := {}

# Looks who's the closest now, and tells the interface if that has changed
func find() -> void:
	var is_free := not me.skewer.phase and not me.angler.phase
	var time := ServerClock.here()
	if treat and time > treat.until: treat = {}
	var next := {}
	var least := INF
	var here := me.at()
	var is_occupied: bool = not player.is_playing or not player.errands.errand.is_empty() or Animal.is_touch(player.emote_now()) or table.sits
	if not is_occupied: for id in player.others:
		var other := player.others[id]
		var at := other.at()
		var distance := Vector2(at.x - here.x, at.z - here.z).length()
		var is_known: bool = id == closest.get("id")
		if distance > (FAR if is_known else NEAR) or absf(at.y - here.y) > Errands.SAME_LEVEL or other.animal.emote == &"hug": continue
		var food: Dictionary = other.skewer.offers if is_free and treat.get("from") == id else {}
		# Whoever holds something out to the player comes first
		var rank := -1.0 if is_known and keeps else (0.0 if food else distance)
		if rank >= least: continue
		var dance := other.animal.dance()
		var mine := me.animal.dance()
		next = {
			id = id, name = other.called,
			open = player.errands.is_open(other),
			dances = dance != null and (mine == null or mine.seed_ != dance.seed_),
			hungry = me.skewer.phase == &"hold" and not other.skewer.phase and not other.angler.phase,
			treat = Cooking.describe_snack(food, session.now()) if food else "",
		}
		least = rank
	if next: world.above.place(AboveWorld.neighbor_slot, player.others[next.id].label_spot())
	if next == closest: return
	if closest.get("id") != next.get("id"):
		if player.others.has(closest.get("id", "")): player.others[closest.id].tag.slot = null
		if next: player.others[next.id].tag.slot = AboveWorld.neighbor_slot
		else: world.above.hide_label(AboveWorld.neighbor_slot)
		world.above.neighbor = player.others[next.id].tag if next else null
	if next.get("treat") and not closest.get("treat"): Ui.game.buzz()
	closest = next
	UiState.the.change({ &"neighbor": next })

# Joins the neighbor's dance, move for move
func dance_along() -> void:
	var other: RemoteAvatar = player.others.get(closest.get("id", ""))
	var dance := other.animal.dance() if other else null
	if not dance: return
	player.stop_walking()
	player.choose(&"dance")
	player.act(&"dance", dance)

# Holds the food in the player's paw out to the neighbor, if they'd like some
func offer_food() -> void:
	var other: RemoteAvatar = player.others.get(closest.get("id", ""))
	if not other or not closest.hungry: return
	player.face_to(other.pose.x, other.pose.z)
	player.tell()
	session.offer(closest.id)
