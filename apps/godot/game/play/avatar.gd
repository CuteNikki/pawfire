class_name Avatar
extends Node3D
# Someone at the camp: their character, what they do with their paws, and what floats above their head (avatar.ts). It stays in the
# middle of the world, and what's in it moves.

# How high above the middle of their head their name is, in metres, for those without long ears
const LABEL_HEIGHT := 0.635
# How far ahead of the feet the head of someone who is low is, for each metre that it's further down
const AHEAD_OF_FEET := 1.7
# How long the mouth still moves after a voice was heard, in seconds
const MOUTH_SECONDS := 0.15
# How long it shows what someone caught or cooked, in seconds
const CATCH_SECONDS := 3.4
# What they think of what comes off the fire
const VERDICTS := { raw = "Still raw...", warm = "Nice and warm", golden = "Just right!", dark = "A bit too dark", burning = "Burnt to a crisp" }
# How much higher someone sits in a floatie than they swim, in metres
const SEAT_LIFT := 0.09
# Half the length of a character that lies down
const REACH := 0.4
# From where on names get paler, and where they're gone, in metres from the player: usually, and in a crowd
const NAMES := [17.0, 4.0]
const NAMES_CROWDED := [11.0, 3.0]
# From where on nobody reads what someone says
const BUBBLES_END := 26.0
# In how many steps names get paler, as they are drawn again for each
const PALER := 12.0
# Whoever has their feet this high isn't going under anymore, in metres
const OUT_OF_WATER := 0.15
# From how deep on a hot spring is one to relax in, in metres
const SOAKS_IN := 0.15
# What someone does in words, as that's easier to tell than to see. Whoever dances, sits or hugs needs none.
const ACTS: Dictionary[StringName, String] = {
	&"wave": "waves", &"yes": "agrees", &"no": "disagrees", &"shrug": "shrugs", &"bow": "bows", &"kiss": "blows a kiss",
	&"cheer": "cheers", &"laugh": "laughs", &"love": "loves it", &"shy": "feels shy", &"gasp": "gasps", &"cry": "cries", &"grumpy": "is grumpy",
}
# How far ahead of their feet to look for something that heads could get into, how wide those are, and how much lower they get, in metres
const HEADS_AHEAD: Array[float] = [0.05, 0.12, 0.2, 0.3, 0.42]
const HEAD_WIDE := 0.4
const HEADS_LOWER := 0.1
# Someone in a floatie ducks for planks this close, in metres, for their ears and hat to fit too, but only so deep that they still
# see where they're going
const DUCK_MARGIN := 0.5
const DUCK_EARS := 0.2
const DUCK_DEEP := 0.36
# What's higher than that is a step rather than a slope, in metres, and how quickly it's taken
const STEPS_LEAST := 0.05
const STEPS_SLOPE := 1.3
const STEPS_MOST := Movement.STEP_HEIGHT + 0.1
const STEPS_SPEED := 14.0
const EASE := 8.0
# From this much rain on, people get wet
const POURS := 0.3
# This close to a fire, in metres, and turned to it as far as this, in radians, they warm themselves, if it's cold or dark
const WARMS := 2.9
const WARMS_TURNED := 0.9
const WARMS_LEVEL := 1.0
const DARK := Vector2(8, 18.5)
# When someone gets sleepy, and until when, in hours, and how much later that is for some
const LATE := Vector2(22, 5)
const LATE_MORE := 1.5
# When the sun is worth it
const SUNNY := Vector2(9.5, 17)
# Slower than this is standing, or staying where one is in the air, in m/s
const STILL := 0.1
# Whoever moved this far may be under another roof or none, in metres
const ASKS_AGAIN := 0.05
# Whoever stays right where they are only finds out every so often again what's below, around and above them, in seconds
const LOOKS_AGAIN := 0.2
# And whoever walks further away does after so many metres
const LOOKS_AFTER := 0.2

# What it's like at the camp, see `CampNow`. The main scene sets these.
static var rain := 0.0
static var puddles: Puddles
static var puddles_full := 0.0
# The weather as `Weather` calls it, the time of day in hours, and the nature of the season
static var weather := &"clear"
static var hour := 12.0
static var nature := &"summer"
static var hears_until := 20.0

var called := ""
var animal: Animal
var angler: Angler
var skewer: Skewer
var thrower: Thrower
var lamp: Lamp
var tag: NameTag
# Where they are now
var pose := Pose.new()
# What's special about what they just caught, for the player's own
var news := ""
var talks := false
var audible := Audible.new()

var _state := Animal.State.new()
var _outings := Outings.new()
# From 0 to 1, how much of a night owl they are
var _owl := -1.0
# Whether there's a roof above it, and where that was asked last
var _has_roof := false
var _asked_at := Vector3.INF
var _asked_on: Land
var _tail_fire: TailFire
# When they dozed off, on the server's clock in ms
var _dozes_since := 0.0
var _lift := 0.0
# How far they're still below where their feet are, after a step up, in metres, and above it after one down
var _behind := 0.0
# From 0 to 1, how much they duck to get under planks
var _ducked := 0.0
# When they last found out what's around them, and what they did then
var _looked_ago := INF
var _looked_doing := &""
var _looked_like := Pose.new()
# Whether that can wait a little while they walk, for those further away
var looks_less := false
var _had_floatie := false
var _is_in_fire := false
# How many times they moved, or what they do went on, by now: whoever looks at everyone in each frame can leave out those who didn't
var changes := 0
var _faces := 0.0
var _has_nothing_left := false
var _name_shown := 1.0
# How much taller their hat makes them, in metres, and where their name is, with what `changes` was then
var _taller := 0.0
var _label_at := Vector3.ZERO
var _labeled := -1
var _heard := -1
# What they were last seen to do that has a word above their head
var _acts := &""

func _init(look: Dictionary, its_name := "", level := 0) -> void:
	called = its_name
	animal = Animal.new(look, level)
	angler = Angler.new(animal)
	skewer = Skewer.new(animal)
	thrower = Thrower.new(animal)
	lamp = Lamp.new(animal, look)
	_measure()
	for part: Node in [animal, angler, skewer, thrower, lamp]: add_child(part)
	tag = NameTag.new(its_name)
	angler.showed.connect(_show_catch)

func _show_catch(caught: Dictionary) -> void:
	tag.tell("%s! %d cm%s" % [Collection.name_of(caught), int(caught.size), "\n" + news if news else ""], CATCH_SECONDS)

func set_look(look: Dictionary) -> void:
	animal.set_look(look)
	lamp.set_look(look)
	_measure()

func at() -> Vector3: return animal.position

# Does something that has an end or not, with a word for it above their head where it isn't plain to see
func act_out(what: StringName, dance: Choreography = null, whom := "", times := -1) -> void:
	animal.play(what, dance, whom, times)
	tag.act(ACTS.get(what, ""), Animal.EMOTE_SECONDS.get(what, 0.0))
	_acts = what

# Who sat down in a campfire takes some of it along
func _burn() -> void:
	if animal.is_burning() and not _tail_fire:
		_tail_fire = TailFire.new()
		add_child(_tail_fire)
		_tail_fire.light()
	if not _tail_fire: return
	_tail_fire.global_position = animal.tail_tip()
	_tail_fire.layers = 1 if animal.is_in_sight() else 0
	if _tail_fire.visible: return
	_tail_fire.queue_free()
	_tail_fire = null

func _measure() -> void:
	_taller = CharacterShapes.info.hats[animal.look.hat].taller[animal.look.species]
	_labeled = -1

func taller() -> float: return _taller
func label_spot() -> Vector3:
	if _labeled == changes: return _label_at
	_labeled = changes
	var ducks := animal.ducks()
	_label_at = animal.position + Vector3(0, Animal.head_height() + LABEL_HEIGHT + _taller + animal.grows() - ducks, 0)
	if ducks: _label_at += animal.basis.z * ducks * AHEAD_OF_FEET
	return _label_at

# Tells the player, and nobody else, that something doesn't work
func warn(text: String, seconds: float) -> void: tag.tell(text, seconds, &"warning")

# What is on their stick now, how that came about, and with whom. `now` is the server's clock.
func serve(event: Dictionary, other: Avatar, now: float) -> void:
	var how: String = event.how
	var snack: Dictionary = event.snack if event.snack else {}
	if how == "cook": angler.stop()
	if snack and how == "get" and other: skewer.get_from(snack, other.skewer)
	elif snack: skewer.take(snack)
	elif how == "give" and other: skewer.give(other.skewer)
	elif how == "eat": skewer.eat()
	else: skewer.stop()
	# Nobody has to be asked anymore
	if how == "give": tag.hush()
	if snack and how == "take": tag.tell(VERDICTS[Cooking.stage_of(snack, now)], CATCH_SECONDS)

# `people` are those whose names stand out in it, { name }
func say(text: String, is_whisper: bool, people: Array) -> void:
	tag.say(Mentions.split(text, people), NameTag.reading_time(text), &"whisper" if is_whisper else &"usual")
	animal.talk(minf(3.0, 0.6 + text.length() * 0.05))

# What they do in their own words, which isn't something they say. With their name, to tell it apart.
func say_action(text: String, people: Array) -> void:
	tag.say(Mentions.action(called, text, people), NameTag.reading_time(text))

# Shows three dots where their next message will be
var is_typing := false:
	set(on):
		is_typing = on
		tag.is_typing = on

# How loud their microphone is, from 0 to 1, or below 0 if it's off
func show_voice(level: float, is_talking := false, is_silenced := false) -> void:
	talks = level >= 0.0 and is_talking
	tag.show_voice(level, is_silenced)

# Whether they move, which ends whatever they do that goes on until then. `rise` is how fast they go up.
static func moves_on(its_pose: Pose, rise: float) -> bool: return its_pose.speed > STILL or (not its_pose.grounded and absf(rise) > STILL)

# Somewhere else at once, where there may be water, or a roof, unlike where they were
func place(to: Pose) -> void:
	_put(to)
	_looked_ago = INF

func _put(to: Pose) -> void:
	changes += 1
	pose.copy(to)
	# Moving something takes a while even if it stays right there, with all that hangs on it
	var spot := Vector3(to.x, to.y + _lift - _behind, to.z)
	if spot != animal.position: animal.position = spot
	if to.yaw != _faces:
		_faces = to.yaw
		animal.rotation.y = to.yaw

# Hides the names of those who are `away` metres from the player, and what they say from even further
func fade_label(away: float, is_crowded: bool, has_bubbles: bool) -> bool:
	var names: Array = NAMES_CROWDED if is_crowded and not talks else NAMES
	# Whoever can be heard has a name
	var until: float = maxf(names[0], hears_until) if talks else names[0]
	# A name goes along with who it belongs to, but what they say stays
	var shown := roundf(clampf((until - away) / names[1], 0.0, 1.0) * (1.0 - animal.figure.gone) * PALER) / PALER
	if shown != _name_shown:
		_name_shown = shown
		tag.name_shown = shown
	return shown > 0 or (has_bubbles and away < BUBBLES_END)

# Which way is up from what they are on, seen from them
func _find_slope(to: Pose) -> void:
	var land := Here.land
	var at := to.place()
	var climb := climb_at(land, at)
	var ahead := Vector2(sin(to.yaw), cos(to.yaw))
	_state.ground = Vector3(climb.x * -ahead.y + climb.y * ahead.x, 1.0, -climb.dot(ahead)).normalized()
	# Whether there's ground all around them, which has room for their shadow
	var deck := _planks_below(land, at)
	_state.is_on_ground = not _is_on_top(land, at) and (not deck or _to_edge(deck, at) >= REACH)

# How much higher than the slope below their feet the ground is where paws of someone on all fours go
func _feel_ground(to: Pose) -> void:
	var land := Here.land
	for is_left: bool in [true, false]:
		var spot := Vector3(Sneaks.PAW_AT.x if is_left else -Sneaks.PAW_AT.x, 0.0, Sneaks.PAW_AT.y)
		spot.y = -(spot.x * _state.ground.x + spot.z * _state.ground.z) / _state.ground.y
		var at := to.place() + spot.rotated(Vector3.UP, to.yaw)
		var higher: float = Surfaces.surface_at(land, at.x, at.z, to.y, Movement.STEP_HEIGHT).height - at.y
		# Beyond an edge a paw stays in the air
		_state.paws[0 if is_left else 1] = higher if absf(higher) < Movement.STEP_HEIGHT else 0.0

# How much what someone is on goes up for each metre towards x and z. What there is to stand on is level, unlike the island itself, and
# bridges go up along their planks.
static func climb_at(land: Land, at: Vector3) -> Vector2:
	if _is_on_top(land, at): return Vector2.ZERO
	var deck := _planks_below(land, at)
	if not deck: return Vector2(_climb(land, at, REACH, 0.0), _climb(land, at, 0.0, REACH))
	var along := (at.x - deck.x) * deck.ahead + (at.z - deck.z) * deck.aside
	return Vector2(deck.ahead, deck.aside) * deck.arch * PI / deck.length * cos(PI * along / deck.length)

static func _is_on_top(land: Land, at: Vector3) -> bool: return at.y > land.floor_height(at.x, at.z, at.y + Movement.STEP_HEIGHT) + 0.05

static func _planks_below(land: Land, at: Vector3) -> Deck:
	var deck := land.deck_at(at.x, at.z)
	return deck if deck and deck.top_at(at.x, at.z) > land.terrain_height(at.x, at.z) and at.y > deck.top_at(at.x, at.z) - 0.05 else null

static func _to_edge(deck: Deck, to: Vector3) -> float:
	var dx := to.x - deck.x
	var dz := to.z - deck.z
	return minf(deck.half - absf(dx * deck.aside - dz * deck.ahead), deck.length - (dx * deck.ahead + dz * deck.aside))

static func _climb(land: Land, at: Vector3, x: float, z: float) -> float:
	return (land.terrain_height(at.x + x, at.z + z) - land.terrain_height(at.x - x, at.z - z)) / (2 * REACH)

# How far they go down in their floatie to fit under a dock or a bridge, ears and all
static func _duck(to: Pose) -> float:
	var planks := Surfaces.planks_over(Here.land, to.place(), DUCK_MARGIN)
	if planks == INF: return 0.0
	var room := planks - to.y - Movement.PLAYER_HEIGHT - DUCK_EARS
	return clampf(-room, 0.0, minf(DUCK_DEEP, to.y - Here.land.terrain_height(to.x, to.z)))

# Steps up and down take a moment, however quickly the feet are there
func _step(to: Pose, seconds: float) -> void:
	_behind *= exp(-STEPS_SPEED * seconds)
	var climbed := to.y - pose.y
	if not to.grounded or (climbed < 0 and not pose.grounded): return
	if absf(climbed) > STEPS_LEAST + to.speed * STEPS_SLOPE * seconds and absf(climbed) < STEPS_MOST: _behind += climbed

# What it's like where they are, one of `Fidgets.PLACES`
func _what_place(to: Pose, has_roof: bool) -> StringName:
	if to.speed > STILL: return &"" if has_roof else _WALKS_IN.get(weather, &"")
	if _owl < 0.0: _owl = Rounds.chance_of([animal.who(), "owl"])
	var is_late := hour >= LATE.x + _owl * LATE_MORE or hour < LATE.y
	var is_cold := weather in OUTSIDE or nature == &"winter" or hour < DARK.x or hour > DARK.y
	var is_sunny := weather == &"clear" and nature != &"winter" and hour > SUNNY.x and hour < SUNNY.y
	if is_cold or (is_sunny and nature == &"summer"):
		var fire := Here.burning_near(to.x, to.z)
		var level := Here.land.terrain_height(fire.x, fire.z) if fire else INF
		if fire and Exact.hypot(fire.x - to.x, fire.z - to.z) < WARMS and absf(level - to.y) < WARMS_LEVEL:
			# In a gale there's nothing cozy about it
			if (has_roof or weather not in Animal.ROUGH) and absf(angle_difference(to.yaw, atan2(fire.x - to.x, fire.z - to.z))) < WARMS_TURNED:
				if not is_cold: return &"hot"
				return &"warmLate" if is_late else &"warm"
	if not has_roof and weather in OUTSIDE: return OUTSIDE[weather]
	if is_late: return &"late"
	return &"sun" if is_sunny and not has_roof else &""

# What someone notices of the weather without a roof, and what they do about it on their way
const OUTSIDE: Dictionary[StringName, StringName] = { &"rain": &"rain", &"storm": &"storm", &"snow": &"snow", &"blizzard": &"blizzard" }
const _WALKS_IN: Dictionary[StringName, StringName] = { &"rain": &"rain", &"storm": &"storm", &"blizzard": &"blizzard" }

# `time` is the server's clock, `moment` when on it this was, `view` the way the camera looks from and `outing` the walk
# they are on. Without one it's the player's own, who chooses it, and `to` gets its number to tell everyone.
func update(to: Pose, seconds: float, time: float, view: float, moment := time, outing: Outing = null) -> void:
	_update_tag(seconds)
	if talks: animal.talk(MOUTH_SECONDS)
	_looked_ago += seconds
	var is_still := _is_still(to)
	if _looked_ago >= LOOKS_AGAIN or animal.emote != _looked_doing or not (is_still or _knows(to)): _look_around(to)
	else:
		if _is_in_fire: animal.burn()
		if not is_still:
			_find_slope(to)
			if to.low == Sneaks.CRAWLS: _feel_ground(to)
	# Sitting in it, it's the seat that floats
	var seated := SEAT_LIFT if _state.floating and animal.emote == &"sit" else 0.0
	var deep := _duck(to) if _state.floating else 0.0
	var eased := 1.0 - exp(-EASE * seconds)
	_lift += (seated - deep - _lift) * eased
	_ducked += (deep / DUCK_DEEP - _ducked) * eased
	_step(to, seconds)
	_put(to)
	_state.speed = to.speed
	_state.grounded = to.grounded
	_state.flies = to.flies
	_state.low = to.low
	# Whoever was asleep before anyone saw them has been for long
	if to.dozes and not _state.dozes: _dozes_since = moment if _state.moment >= 0.0 else -INF
	_state.dozes = to.dozes
	_state.dozed = (moment - _dozes_since) / 1000.0 if to.dozes else 0.0
	_state.ducked = _ducked
	_state.time = time
	_state.moment = moment
	_state.view = view
	if not outing:
		_outings.who = animal.who()
		_outings.species = animal.look.species
		_outings.weather = _state.place if _state.place in Animal.BAD_WEATHER else &""
		outing = _outings.add(moment, to)
		to.gait = outing.number
	_state.outing = outing
	_state.is_typing = is_typing
	animal.update(_state, seconds)
	if _acts and animal.emote != _acts:
		_acts = &""
		tag.act("")
	_burn()

func _update_tag(seconds: float) -> void: tag.update(seconds)

# Whether they stand on the very same spot as before
func _is_still(to: Pose) -> bool:
	return to.grounded and pose.grounded and to.x == pose.x and to.z == pose.z and to.y == pose.y and to.yaw == pose.yaw and animal.has_floatie == _had_floatie

# Whether what they found on their way is still close enough for someone further away. Only the ground they stand on is another one.
func _knows(to: Pose) -> bool:
	return looks_less and to.grounded and _looked_like.grounded and to.low == _looked_like.low and (to.speed > STILL) == (_looked_like.speed > STILL) \
		and animal.has_floatie == _had_floatie and to.place().distance_squared_to(_looked_like.place()) < LOOKS_AFTER * LOOKS_AFTER

# Finds out what they stand on, or are in, and what's above them
func _look_around(to: Pose) -> void:
	_looked_like.copy(to)
	_looked_ago = 0.0
	_looked_doing = animal.emote
	_had_floatie = animal.has_floatie
	var land := Here.land
	var spot := to.place()
	_is_in_fire = Movement.is_in_fire(land, spot) and Here.burns_near(to.x, to.z)
	if _is_in_fire: animal.burn()
	# Once they are, they come up a little now and then, but not out of the water
	var is_low := to.y < (OUT_OF_WATER if animal.sinking() > 0 else -Movement.SWIM_DEPTH - 0.005)
	# Whoever swam a moment ago goes under right away, or they would be neither in that moment, with a paw for their torch
	if _state.swims and to.y <= -Movement.SWIM_DEPTH: is_low = true
	var is_sinking := not to.grounded and is_low and land.is_deep(to.x, to.z, to.y)
	var is_floating := animal.has_floatie and to.y <= -Movement.FLOAT_DEPTH and land.terrain_height(to.x, to.z) < -Movement.FLOAT_DEPTH
	_state.is_deep = not animal.has_floatie and land.is_deep(to.x, to.z, to.y)
	_state.swims = _state.is_deep and to.grounded and to.y <= -Movement.WADE_DEPTH
	# Swimming, all of them gets wet
	var depth := INF if is_sinking or is_floating or _state.swims else maxf(0.0, maxf(-to.y, land.in_spring(to.x, to.y, to.z)))
	_state.dangling = animal.emote == &"sit" and Edges.dangles(spot, to.yaw)
	if _state.dangling:
		_state.is_on_ground = false
		_state.ground = Vector3.UP
	else: _find_slope(to)
	if to.low == Sneaks.CRAWLS: _feel_ground(to)
	_state.above = -1.0 if depth > 0 else (0.0 if to.grounded else maxf(0.0, to.y - Surfaces.surface_at(land, to.x, to.z, to.y, 0.0).height))
	_state.sinking = is_sinking
	_state.depth = depth
	_state.splashes = to.grounded and puddles != null and puddles.is_in(to.x, to.z, puddles_full)
	_state.sheltered = _is_sheltered(spot)
	_state.rain = &"none" if rain < POURS else (&"roof" if _state.sheltered else &"falls")
	if not to.grounded or _state.floating: _state.place = &""
	elif land.in_spring(to.x, to.y, to.z) > SOAKS_IN: _state.place = &"" if to.speed > STILL else &"spring"
	else: _state.place = &"" if depth > 0.0 else _what_place(to, _state.sheltered)
	_state.floating = is_floating or _state.swims
	# Whoever flies goes through everything. A trunk goes all the way up here, so they would stand up in the air above every tree.
	_state.ahead = _room_ahead(to) if animal.is_jumping() and not to.flies else INF

# How far ahead of their feet their head can get before it's in something
func _room_ahead(to: Pose) -> float:
	var ahead := Vector2(sin(to.yaw), cos(to.yaw))
	for far in HEADS_AHEAD:
		var x := to.x + ahead.x * far
		var z := to.z + ahead.y * far
		for prop in Here.land.near(x, z):
			if Surfaces.push_out(prop, x, z, to.y - HEADS_LOWER, HEAD_WIDE, Movement.PROP_STEP): return far - HEADS_AHEAD[0]
	return INF

func is_afloat() -> bool: return _state.floating

# What it's like where they are, one of `Fidgets.PLACES`
func place_kind() -> StringName: return _state.place

# Everyone stands around for most of the time, so it's only asked again once they are somewhere else
func _is_sheltered(spot: Vector3) -> bool:
	if spot.distance_squared_to(_asked_at) > ASKS_AGAIN * ASKS_AGAIN or _asked_on != Here.land:
		_asked_at = spot
		_asked_on = Here.land
		_has_roof = Surfaces.has_roof_above(Here.land, spot)
	return _has_roof

# Whether they have no paw left to hold something
func has_no_paws() -> bool: return Animal.is_lying(animal.emote) or Animal.is_touch(animal.emote) or animal.sinking() > 0 or _state.sinking or _state.swims

# Whether there's nothing to hear of them, and nothing that begins or ends either
func _is_quiet(before: Audible) -> bool:
	if angler.phase or skewer.phase or thrower.phase or _state.floating or not animal.is_quiet(): return false
	return animal.emote == before.emote and animal.has_floatie == before.floatie and skewer.sticks == before.sticks and (lamp.kind if lamp.on else &"") == before.light and pose.flies == before.flies

# Most of them have nothing in their paws, and what they did have was put away for good the last time
func _has_nothing() -> bool:
	var had_nothing := _has_nothing_left
	_has_nothing_left = not thrower.phase and angler.is_idle and skewer.is_idle and lamp.is_idle
	return had_nothing and _has_nothing_left

# What they do with them after they moved. `time` is the server's clock, and `people` everyone whose food they could look at. Whoever
# `reaches` moves the arm with their lamp only now, for the next time.
func use_paws(seconds: float, time: float, people: Array[Animal], reaches := false) -> void:
	if _has_nothing(): return
	var has_none := has_no_paws()
	if reaches: lamp.reach(seconds, has_none)
	thrower.update(seconds, has_none)
	if angler.is_fishing and (pose.speed > STILL or not pose.grounded): angler.stop()
	angler.update(seconds, has_none, people)
	skewer.update(seconds, time, has_none or angler.phase != &"", people)
	lamp.update(seconds)

# What can be heard of them right now, for `Noises`, and from where. Too far away, that's nothing.
func hear_all(ears: Vector3) -> void:
	var now := audible
	now.is_same = changes == _heard
	if now.is_same: return
	now.at = pose.place()
	if now.at.distance_squared_to(ears) > Noises.SPLASH * Noises.SPLASH: return
	_heard = changes
	now.speed = pose.speed
	if lamp.on: now.light_at = lamp.at
	var was_quiet := now.is_quiet
	now.is_quiet = _is_quiet(now)
	if was_quiet and now.is_quiet: return
	now.steps = animal.steps()
	now.hops = not animal.step_side()
	now.emote = animal.emote
	now.shaking = animal.shaking()
	var soaked := animal.soaked()
	if soaked: now.soaked = soaked
	now.flies = pose.flies
	now.burning = animal.is_burning()
	now.floatie = animal.has_floatie
	now.afloat = _state.floating
	now.light = lamp.kind if lamp.on else &""
	now.is_light_away = lamp.on and has_no_paws()
	now.bell = animal.bell.speed
	now.pats = animal.pats() if animal.is_patting() else 0
	if now.pats: now.head = animal.head_top()
	now.pats_how = &"stroke" if animal.pat_style() % 2 == 0 else &"pat"
	now.strokes = animal.strokes()
	now.sinking = animal.sinking() if animal.sinking() > 0 else -1.0
	now.fishing = angler.phase
	now.fishing_time = angler.time
	now.bobber = angler.spot
	now.nibbles = angler.nibbles
	now.is_special = not angler.caught.is_empty() and Fish.is_special(angler.caught, news == Wardrobe.FIRST)
	now.meal = skewer.phase
	now.stage = skewer.stage
	now.food_at = skewer.at
	now.fried = skewer.fried
	now.is_crisp = skewer.is_crisp
	now.charred = skewer.charred
	now.bites = skewer.bites
	now.chews = skewer.chews
	now.sticks = skewer.sticks
	now.stick_is_wet = skewer.stick_is_wet
	now.snow = thrower.phase
	now.snow_time = thrower.time
