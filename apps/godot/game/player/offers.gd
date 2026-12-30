class_name Offers
extends PlayerPart
# What there is to do right here, which is one thing at a time, and does it once the player presses the key for that

# How high above a table it's offered to play, and above one with a board that stands upright, in metres
const ABOVE_TABLE := 0.95
const ABOVE_TABLE_STANDS := 1.45
# How high above the water it's offered to throw something back, in metres
const ABOVE_WATER := 0.3
# How far around its middle something can still be seen next to what there is to do with it, in metres, whose upper end is where
# that is offered: usually, and for something larger
const SEEN := 0.3
const SEEN_LARGE := { &"sit": ABOVE_SEAT, &"takeFloatie": 0.55, &"returnFloatie": 0.55, &"kindle": 0.5, &"cook": 0.5, &"cookCatch": 0.5, &"play": 0.4 }
# What there is to do with food
const MEALS: Array[StringName] = [&"eat", &"takeOff", &"takeOffDone", &"takeOffBurning"]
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

# What's offered right now
var offer := {}
# Where they would sit if they take the offer to, see `Seats`
var free_seat := {}
# The one that's offered, which is where they sit down, even if they couldn't find it again right now
var offered_seat := {}
# The same for where they would fish
var offered_fish := Vector2.INF
# For how long something else would have been offered, in seconds. INF once they have taken it, as it goes away right then.
var _unsettled := 0.0

func find(seconds := INF) -> void:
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
	elif angler.carried and player.angling.find_water() != null:
		kind = &"throwBack" if angler.caught.get("kind") == "boot" else &"letGo"
		spot = angler.carried.global_position + Vector3(0, Prize.length_of(angler.caught) / 2, 0)
	elif not kind:
		var fish: Variant = player.angling.find_fish()
		if fish != null:
			kind = &"cast"
			spot = Vector3(fish.x, ABOVE_WATER, fish.y)
	var seat := {}
	if player.is_playing:
		var meal := player.at_fire.find_meal()
		if meal:
			kind = meal.kind
			spot = meal.spot
	if not kind and rack and not angler.phase and not me.skewer.phase:
		kind = for_rack
		spot = Vector3(rack.x, rack.y + RACK_TOP, rack.z)
	if not kind:
		seat = player.way_to_table.find_seat()
		if seat:
			kind = &"play"
			var board: Prop = seat.table
			spot = Vector3(board.x, board.y + (ABOVE_TABLE_STANDS if seat.game == "connectFour" else ABOVE_TABLE), board.z)
	if table.sits: kind = &""
	# Sitting down comes before what they can do just as well from there. What's in their paws comes first, and so does a fire that's out.
	free_seat = player.resting.find_free_seat(Resting.LOOKS_FOR) if kind in [&"", &"cast", &"cook"] else {}
	if free_seat:
		kind = &"sit"
		spot = Vector3(free_seat.x, free_seat.y + ABOVE_SEAT, free_seat.z)
	if not _is_settled(kind, seconds): return
	offered_seat = free_seat
	if kind == &"cast": offered_fish = Vector2(spot.x, spot.z)
	if kind:
		var reach: float = Prize.length_of(angler.caught) / 2 if kind == &"letGo" or kind == &"throwBack" else (AtFire.ABOVE_FOOD if kind in MEALS else SEEN_LARGE.get(kind, SEEN))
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
	if not player.is_playing or player.water.sinking >= 0: return null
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

# For whoever does something: what was offered goes away right then
func go_away() -> void: _unsettled = INF

func _still_can(what: StringName) -> bool:
	match what:
		# In warm water they sit down wherever they are
		&"sit": return player.resting.can_sit() and (offered_seat.has("yaw") or player.water.is_in_it())
		&"cast": return player.angling.can_fish()
	return true

func take() -> void:
	if table.sits:
		table.next()
		return
	go_away()
	match offer.get("kind", &""):
		# Whoever is there first picks one of them
		&"play": if offer.seat.other: player.way_to_table.sit_down(offer.seat, offer.seat.game)
		&"sit":
			player.stop_walking()
			if offered_seat.has("yaw"): player.resting.sit_on(offered_seat)
			else: player.emote(&"sit")
		&"kindle": session.kindle()
		&"cookCatch": player.at_fire.cook("catch")
		&"takeOff", &"takeOffDone", &"takeOffBurning": session.take_off()
		&"eat": session.eat()
		&"takeFloatie", &"returnFloatie":
			_wear_floatie(offer.kind == &"takeFloatie")
		&"cast": player.angling.cast()
		&"reel", &"hooked": session.reel()
		&"letGo", &"throwBack":
			var water: Variant = player.angling.find_water()
			if water != null: player.angling.let_go(water)

func _wear_floatie(on: bool) -> void:
	me.animal.has_floatie = on
	session.set_floatie(on)

# Puts a floatie on or takes it off, away from the racks as well. Not where only that keeps them from going under.
func toggle_floatie() -> void:
	if not player.is_playing: return
	if player.water.sinking >= 0: me.warn("Too late!", Player.WARNS)
	elif me.animal.has_floatie and not player.flight.phase and Here.land.is_deep(body.x, body.z, body.y): me.warn("Too deep here", Player.WARNS)
	else: _wear_floatie(not me.animal.has_floatie)
