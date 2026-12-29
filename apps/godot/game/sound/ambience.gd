class_name Ambience
extends RefCounted
# What the island sounds like around the player: wind and rain, the sea, the fire, and its animals (ambience.ts). Change what's
# below whenever it changes, and call `update` every frame after `Sounds.listen`. The island is `Here.land`.

# From 0 by day to 1 at night, and the time of day, up to 24
var dark := 0.0
var hour := 12.0
# How much of each there is, from 0 to 1 (`WeatherNow`)
var rain := 0.0
var snow := 0.0
var wind := 0.15
# What nature is like: 'spring', 'summer', 'fall' or 'winter'
var nature := "summer"
# The last lightning, as `Weather.lightning_at` has it, or nothing without a storm
var lightning := {}
# While there are any, or null
var fireworks: Fireworks
# What the player has above them: 'tent', 'shelter' for one of boards, straw or a mushroom, or nothing
var roof := &""
# Whether the player flies, or falls from up there
var flies := false
# Whether it's the home screen, where the fire is only there behind the music
var is_home := false
# How high the flames of the closest fire are, from 0 to 1: one that was just lit crackles as little as it burns
var flames := 1.0
# Whether there are animals at all, where the birds and gulls are that are awake, and the closest bee, or null
var animals := true
var birds := PackedVector3Array()
var gulls := PackedVector3Array()
var bee: Variant = null

# From how far away they can be heard, in metres
const REACH := {
	&"fire": 26.0, &"sizzle": 11.0, &"sea": 34.0, &"river": 17.0, &"hot_spring": 13.0, &"leaves": 34.0, &"bird": 42.0, &"gull": 75.0, &"owl": 75.0,
	&"crickets": 26.0, &"grasshopper": 16.0, &"bee": 4.5,
}
# Up to how far above the ground there are leaves, and owls in them, in metres
const TREETOPS := 6.0
# Whoever flies has air around their ears, which is the wind of a calm day, but louder: how loud it is at the usual and at the highest speed
# up there, in metres per second. It's gone for whoever hovers, and down between the trees there's a little less of it.
const AIR := Vector2(9.0, 40.0)
const AIR_LOUD := Vector2(0.257, 0.4)
const AIR_FROM := 1.0
const AIR_LOW := 0.8
const AIR_HIGH := 25.0
# How quickly it follows, as a share of the rest of the way per second
const AIR_EASE := 5.0
# How far inland, in metres, trees begin, and there are as many as anywhere
const NO_TREES := -5.0
const ALL_TREES := 5.0
# On calm days the wind is only just there, and it gets louder quicker than it gets stronger
const BREEZE := 0.04
const BREEZE_POWER := 2.5
# There's never less of it than this in the first three seasons, more of it up on a hill, where hardly anything else is heard, and in winter. Or
# there would be nothing at all to hear away from the water and the fires, above all in the snow.
const LEAST_BREEZE := 0.095
const HILL_BREEZE := 0.12
const WINTER_BREEZE := 0.12
# How high up that is, in metres
const HILL := Vector2(3.0, 6.5)
# How many of them there are in each season, from 0 to 1
const CRICKETS := { "spring": 0.6, "summer": 1.0, "fall": 0.5, "winter": 0.0 }
const BIRDS := { "spring": 1.0, "summer": 0.8, "fall": 0.5, "winter": 0.25 }
const GRASSHOPPERS := { "spring": 0.3, "summer": 1.0, "fall": 0.4, "winter": 0.0 }
const LEAVES := { "spring": 0.8, "summer": 1.0, "fall": 1.0, "winter": 0.25 }
# One of a kind calls once in so many seconds, when there are as many as there can be: at some moment that is up to the time. Whoever
# comes later than `LATE`, in seconds, has missed it.
const EVERY := { &"gull": 7.0, &"owl": 52.0, &"grasshopper": 6.0 }
const LATE := 0.5
# How many turns birds have in a minute while the sun comes up in spring. This is the one number to change for more or fewer of them: at the
# camp, about 11 a minute are heard then with those that answer, and 6 later in the day.
const SONGS := 16.0
# The island is in squares this wide for them, in metres, and one of nine next to each other has its turn, in this order, for everyone who is
# close to it. One without any stays quiet: if a bird from next to it sang instead, that would sing everything around it, and answer itself.
const PARTS := 20.0
const ORDER: Array[int] = [0, 2, 1, 6, 8, 7, 4, 3, 5]
# The files are of so many kinds of songs, one after the other: three made by code, two of robins and two of blackcaps, see `inTurns` in
# tools/bakery/choose.ts. In this order, few are like the one before, and never two from one square.
const KINDS := 7
const TAKES := 60
# In how many turns it's worked out which ones are left out later in the day, in rain and in winter, and in which share of its turn one begins,
# for the answer to come before the next one
const TURNS := 64
const BEGINS := 0.3
# Nobody hears one louder than this, from however close, which is about as loud as rain. From where one is `NEAR_BIRD` on, it only gets a little
# louder for those who come closer.
const LOUDEST_BIRD := 0.4
const NEAR_BIRD := 0.3
# When they sing the most, as hours that it begins, is at its most, and is over again, and how much is left of it for the rest of the day
const DAWN: Array[float] = [4.5, 5.0, 6.5, 7.5]
const AFTER_DAWN := 0.62
# From how much wind on birds and gulls begin to wait for better weather, and when all of them do: in a storm and a blizzard none is heard
const HIDES := Vector2(0.45, 0.75)
# How far the fire is heard on the home screen, in metres, how much of it is left there, and how long it takes to get all of it back at a camp, in seconds
const HOME_REACH := 17.0
const HOME_FIRE := 0.5
const FIRE_COMES := 1.5
# In heavy rain, a drop hits the fire every so many seconds
const SIZZLES := 0.28
# The island is in squares this wide, in metres, for each kind that calls around the player, wherever that is. One of the nine squares
# around them has its turn, for everyone who is close to it, so what's too far away to be heard doesn't take the turn of what's close.
const SQUARES := { &"gull": 34.0, &"grasshopper": 8.0 }
# Grasshoppers stop as soon as it's less dry than this, from 0 to 1, and stay this far away from tents, in metres
const DRY := 0.9
const NEXT_TO_TENT := 0.5
# How likely another bird of that part answers, and after how long, in seconds
const ANSWERS := 0.5
const ANSWER_AFTER := 1.6
# Two that are closer to each other than this seem to be one, in metres
const NEXT_TO_EACH_OTHER := 3.0
# Thunder comes this long after its lightning, in seconds, for the closest and the furthest, and whoever comes after `MISSED` hasn't
# seen it. Off the beach, the strike itself is heard, and only its rumbling from further away, down to `FAINT`.
const THUNDER_FIRST := 0.15
const THUNDER_LAST := 6.0
const MISSED := 1.0
const FAINT := 0.6
# How much of what's outside is left in a tent, all of it together about 5 dB less. Cloth takes the most away from what's high, so it gets
# duller as well.
const IN_TENT := {
	&"wind": 0.65, &"gale": 0.55, &"blizzard": 0.5, &"leaves": 0.4, &"rain": 0.4, &"sea": 0.55, &"river": 0.55, &"fire": 0.8, &"crickets": 0.55,
	&"bird": 0.55, &"gull": 0.55, &"owl": 0.65, &"thunder": 0.6, &"strike": 0.5,
}
# How loud the rain is on its cloth, and how much of the rain is left below any other roof, which is open to all sides
const ON_CLOTH := 0.4
const IN_SHELTER := 0.8
# How far sound gets, in metres per second: a rocket is seen before it's heard
const SOUND := 343.0
# From how far away fireworks can be heard, in metres, and how much of them is left in a tent
const FIREWORKS := 420.0
const FIREWORKS_IN_TENT := 0.55
# What's left of those behind the player, who hears best what they see
const BEHIND_THEM := 0.3
const HEARD_BEHIND := 0.35
# How likely someone hears one go up, and what's left of all of them on the home screen, behind the music
const RISES := 0.3
const CRACKLES_HEARD := 0.6
const HOME_FIREWORKS := 0.35
# The crackling ones fall apart at this part of their life, and big golden ones crackle more quietly on their way down
const CRACKLES_AT := 0.42
const WILLOW_CRACKLES_AT := 0.3
const WILLOW_CRACKLES := 0.55
# Wind gets rough from here on, up to where it's a storm, and then waves break
const ROUGH := 0.3
# How much louder a gust that gets here is than a lull, in decibels, on a calm day and in a storm: the same gusts that bend the trees. The
# wind is as loud as it should be when there's this much of one, from 0 to 1.
const GUSTS := 10.0
const STORM_GUSTS := 9.0
const USUAL_GUST := 0.38
# The rain of a storm comes down harder in one, or it would cover the wind
const RAIN_GUSTS := 9.0
# Most of those are weak and a few strong, or they would come and go like breath. What's left of a gust that is as weak as it can be is as much as
# in a lull, and for so much of its length each turns into the next one.
const LULL := 0.22
const STRONG := 2.0
# On a calm day each is at least this strong, as nothing else tells of the ones that are seen in the trees
const CALM_STRONG := 0.25
const TURNS_INTO := 0.2
# How much of the breeze and of the usual waves is left in one
const LEFT_BREEZE := 0.2
const LEFT_WAVES := 0.35
# How often it looks where the player is, in seconds
const LOOKS := 0.25
# Which way the coast is gets worked out from how much closer it is this far away, in metres
const ASIDE := 1.0
# Further inland than this, in metres, water is that of the river, and that's heard as it is everywhere so much further
const INLAND := 4.0
const CALMS := 8.0
# What's left of the waves for someone far out, as they break at the beach
const OUT_AT_SEA := 0.25
# What's around whoever swims or stands on a dock: the same waves, but quiet ones right there. How loud, from how far off the coast on,
# in metres, and up to how far above the water.
const LAPS := 0.5
const LAPS_FROM := 1.0
const LAPS_ALL := 8.0
const LAPS_HIGH := 14.0
# How quickly the sea and the river get louder and quieter, as a share of the rest of the way per second
const EASE := 2.5
# What's only in some direction is this far away, in metres
const SOMEWHERE := 20.0

var _wind := Sounds.loop(&"wind")
var _air := Sounds.loop(&"wind", false, 0.5)
var _gale := Sounds.loop(&"gale")
var _blizzard := Sounds.loop(&"blizzard")
var _leaves := Sounds.loop(&"leaves")
var _rain := Sounds.loop(&"rain")
var _rain_on_tent := Sounds.loop(&"rain_on_tent")
var _waves := Sounds.loop(&"waves", true)
var _lapping := Sounds.loop(&"waves", false, 0.5)
var _surf := Sounds.loop(&"surf", true)
var _river := Sounds.loop(&"river", true)
var _bubbles := Sounds.loop(&"hot_spring", true)
var _crickets := Sounds.loop(&"crickets")
var _bee := Sounds.loop(&"bee", true)
var _fire := Sounds.loop(&"fire", true)
# The last call of each kind that was due
var _called: Dictionary[StringName, int] = {}
# The bird that answers in a moment, or nothing
var _answer := {}
var _drops := 0
var _hissed := 0
var _next_look := 0.0
# How loud each is where the player is, and where it comes from
var _trees := 0.0
var _meadow := 0.0
var _treetops := 0.0
var _shore := 0.0
var _shore_at := Vector3.ZERO
var _sea := 0.0
var _around := 0.0
var _laps := 0.0
var _bank := 0.0
var _bank_at := Vector3.ZERO
var _stream := 0.0
var _spring := 0.0
var _bubbling := 0.0
var _spring_at := Vector3.ZERO
var _flames := Vector3.ZERO
var _fire_share := 1.0
# Where the player was, how fast they are, in metres per second, and how much of the island is below them
var _was_at := Vector3.INF
var _speed := 0.0
var _height := 0.0
var _hill := 0.0
# Whether any fire burns at all. Without one, `_flames` is where the last one went out.
var _burns := false
# Which gust is around the player, and how strong the one before it and that one are, from 0 to 1
var _front := -1
var _strong: Array[float] = [0.0, 0.0]
# How much the player is in a tent, and below another roof
var _tented := 0.0
var _sheltered := 0.0
# How much the river flows at each of its bends, for the island they belong to
var _flows: PackedFloat32Array
var _flows_on: Land
# The last lightning that was seen, and the thunder that's on its way, with the seconds until it's there
var _struck: Variant = null
var _coming: Array[Dictionary] = []
# Until when all of the fireworks were heard, in seconds of `SharedTime`
var _celebrated := 0.0

func update(seconds: float) -> void:
	if Here.land == null: return
	var ears := Sounds.the().ears.position
	_next_look -= seconds
	if _next_look <= 0.0:
		_next_look = LOOKS
		_look(ears)
	_blow(seconds, ears)
	_rush(seconds, ears)
	_flow(seconds)
	_fire_share = move_toward(_fire_share, HOME_FIRE if is_home else 1.0, seconds * (1.0 - HOME_FIRE) / FIRE_COMES)
	_burn(ears)
	_thunder(seconds, ears)
	_celebrate(ears)
	_live(ears)

func _look(ears: Vector3) -> void:
	var land := Here.land
	var ground := maxf(0.0, land.terrain_height(ears.x, ears.z))
	_height = ears.y - ground
	_hill = smoothstep(HILL.x, HILL.y, ground)
	# In a bay as well as further out
	var coast := land.coast_distance(ears.x, ears.z)
	var out := maxf(0.0, maxf(coast, land.out_at_sea(ears.x, ears.z)))
	# All over the island, up to so many metres above the ground, for someone in the air or out at sea
	var from_land := func(reach: float, tall: float) -> float:
		return Sounds.fading(Vector2(out, maxf(0.0, ears.y - ground - tall)).length(), reach)
	# The woods would go on over the sea
	var woods := land.woods(ears.x, ears.z) * smoothstep(NO_TREES, ALL_TREES, -coast)
	_trees = (0.35 + 0.65 * woods) * from_land.call(REACH[&"leaves"], TREETOPS)
	_treetops = from_land.call(REACH[&"owl"], TREETOPS)
	_meadow = from_land.call(REACH[&"crickets"], 0.0)
	_look_for_sea(ears)
	_look_for_river(ears)
	_look_for_spring(ears)
	_around = LAPS * smoothstep(LAPS_FROM, LAPS_ALL, coast) * Sounds.fading(ears.y, LAPS_HIGH)
	var fire := Here.burning_near(ears.x, ears.z)
	_burns = fire != null
	if fire: _flames = Vector3(fire.x, land.terrain_height(fire.x, fire.z), fire.z)

# The closer the beach is, the louder, and from where the water is, or the land for someone out on it
func _look_for_sea(ears: Vector3) -> void:
	var land := Here.land
	var out := land.coast_distance(ears.x, ears.z)
	var way := Vector2(land.coast_distance(ears.x + ASIDE, ears.z), land.coast_distance(ears.x, ears.z + ASIDE)) - Vector2(out, out)
	way = way.normalized() * -out
	_shore_at = Vector3(ears.x + way.x, 0.0, ears.z + way.y)
	_shore = Sounds.fading(_shore_at.distance_to(ears), REACH[&"sea"])
	if out > 0.0: _shore = maxf(_shore, OUT_AT_SEA * Sounds.fading(ears.y, REACH[&"sea"]))

# Where the river is the loudest: towards the sea it slows down and gets quiet
func _look_for_river(ears: Vector3) -> void:
	_bank = 0.0
	var land := Here.land
	if land.river == null: return
	var bends := land.river.bends
	if _flows_on != land:
		_flows_on = land
		_flows = PackedFloat32Array()
		for bend in bends: _flows.append(clampf((-land.coast_distance(bend.x, bend.z) - INLAND) / CALMS, 0.0, 1.0))
	for i in bends.size():
		var at := Vector3(bends[i].x, 0.0, bends[i].z)
		var loud := Sounds.fading(at.distance_to(ears), REACH[&"river"]) * _flows[i]
		if loud <= _bank: continue
		_bank = loud
		_bank_at = at

# How much gets to the player of something outside
func _outside(what: StringName) -> float: return lerpf(1.0, IN_TENT[what], _tented)

func _blow(seconds: float, ears: Vector3) -> void:
	# Snow swallows a lot of it
	var clear := 1.0 - 0.4 * snow
	# Nor is there much to hear of it in the rain, unless it's a storm
	var drowned := (1.0 - rain * (1.0 - wind)) ** 2
	var rough := smoothstep(ROUGH, 1.0, wind)
	var gets_there := 1.0 - exp(-6.0 * seconds)
	_tented += (float(roof == &"tent") - _tented) * gets_there
	_sheltered += (float(roof == &"shelter") - _sheltered) * gets_there
	var strong := _gust_at(ears, lerpf(CALM_STRONG, 0.0, rough)) - USUAL_GUST
	var gust := db_to_linear(lerpf(GUSTS, STORM_GUSTS, rough) * strong)
	_gale.set_volume(rough * gust * _outside(&"gale"))
	_blizzard.set_volume(rough * snow * gust * _outside(&"blizzard"))
	var breeze := (1.0 - (1.0 - LEFT_BREEZE) * rough) * (BREEZE + (1.0 - BREEZE) * wind ** BREEZE_POWER) * clear * drowned
	var least := WINTER_BREEZE if nature == "winter" else lerpf(LEAST_BREEZE, HILL_BREEZE, _hill) * drowned
	_wind.set_volume(maxf(breeze, least) * gust * _outside(&"wind"))
	_leaves.set_volume(LEAVES[nature] * (0.3 + 0.7 * wind) * _trees * clear * drowned * gust * _outside(&"leaves"))
	var pours := rain * db_to_linear(RAIN_GUSTS * rough * strong)
	_rain.set_volume(pours * _outside(&"rain") * lerpf(1.0, IN_SHELTER, _sheltered))
	_rain_on_tent.set_volume(pours * _tented * ON_CLOTH)

# How much of a gust is heard somewhere, from 0 to 1, where the weakest is `least` strong
func _gust_at(place: Vector3, least: float) -> float:
	var fronts := Wind.front_at(place) / TAU + 0.25
	var one := floori(fronts)
	if one != _front:
		_front = one
		_strong = [_strength_of(one - 1), _strength_of(one)]
	return LULL + lerpf(least, 1.0, lerpf(_strong[0], _strong[1], smoothstep(0.0, TURNS_INTO, fronts - one))) * (Wind.gust_at(place) - LULL)

static func _strength_of(front: int) -> float: return Rounds.Chance.new(Rounds.seed_of(["gust", posmod(front, Wind.FRONTS)])).next() ** STRONG

# The air around whoever flies, up and down as well
func _rush(seconds: float, ears: Vector3) -> void:
	# Whoever is suddenly somewhere else didn't fly there
	var went := ears.distance_to(_was_at) / seconds if flies and _was_at.is_finite() else 0.0
	_was_at = ears
	_speed = lerpf(_speed, minf(went, AIR.y), 1.0 - exp(-AIR_EASE * seconds))
	var loud := AIR_LOUD.x * (maxf(_speed, AIR.x) / AIR.x) ** (log(AIR_LOUD.y / AIR_LOUD.x) / log(AIR.y / AIR.x))
	_air.set_volume(loud * smoothstep(AIR_FROM, AIR.x, _speed) * lerpf(AIR_LOW, 1.0, clampf(_height / AIR_HIGH, 0.0, 1.0)))

func _flow(seconds: float) -> void:
	var ease_by := 1.0 - exp(-EASE * seconds)
	var rough := smoothstep(ROUGH, 1.0, wind)
	_sea = lerpf(_sea, _shore, ease_by)
	_stream = lerpf(_stream, _bank, ease_by)
	_laps = lerpf(_laps, _around, ease_by)
	_lapping.set_volume(_laps)
	var sea := _sea * _outside(&"sea")
	_waves.set_volume(sea * (0.75 + 0.25 * wind) * (1.0 - (1.0 - LEFT_WAVES) * rough), _shore_at)
	_surf.set_volume(sea * rough, _shore_at)
	_bubbling = lerpf(_bubbling, _spring, ease_by)
	_bubbles.set_volume(_bubbling, _spring_at)
	_river.set_volume(_stream * _outside(&"river"), _bank_at)

# The closest hot spring, which bubbles all over: whoever is in it hears it in the middle of all of it
func _look_for_spring(ears: Vector3) -> void:
	_spring = 0.0
	for spring in Here.land.springs:
		var middle := Vector3(spring.x, spring.water, spring.z)
		var loud := Sounds.fading(middle.distance_to(ears), REACH[&"hot_spring"])
		if loud <= _spring: continue
		_spring = loud
		_spring_at = middle

func _burn(ears: Vector3) -> void:
	# All of it once all of the sound is back
	var reach := remap(_fire_share, HOME_FIRE, 1.0, HOME_REACH, REACH[&"fire"])
	_fire.set_volume(Sounds.fading(_flames.distance_to(ears), reach) * _fire_share * flames * _outside(&"fire") if _burns else 0.0, _flames)
	if not _burns: return
	_hiss()
	var drops := floori(SharedTime.exact / SIZZLES)
	if drops == _drops: return
	_drops = drops
	var random := Rounds.Chance.new(Rounds.seed_of(["drop", roundi(_flames.x), roundi(_flames.z), drops]))
	if random.next() >= rain: return
	# Most drops are small
	Sounds.play_at(&"sizzle", _flames, REACH[&"sizzle"], (0.2 + 0.8 * random.next() ** 2) * _fire_share, 1.0, random.next() * SIZZLES)

# Together with the steam, see `Things`
func _hiss() -> void:
	var turn := Hisses.round_of(SharedTime.exact)
	if turn == _hissed: return
	var hiss := Hisses.at(_flames.x, _flames.z, turn, rain, snow)
	var since := SharedTime.exact - hiss.from
	if since < 0.0: return
	_hissed = turn
	if since < LATE: Sounds.play_take(&"hiss_in_snow" if snow > rain else &"hiss", hiss.take, hiss.higher, _flames, REACH[&"sizzle"], hiss.strength * _fire_share)

# Everyone hears it as late and as loud as they see it far away
func _thunder(seconds: float, ears: Vector3) -> void:
	if lightning and lightning.shape != _struck:
		_struck = lightning.shape
		var far: float = lightning.far
		var ago: float = lightning.ago / 1000.0
		if ago < MISSED: _coming.append({ left = lerpf(THUNDER_FIRST, THUNDER_LAST, far ** 2) - ago, far = far, turn = lightning.turn })
	for one: Dictionary in _coming.duplicate():
		one.left -= seconds
		if one.left > 0.0: continue
		_coming.erase(one)
		var is_close: bool = one.far < Weather.STRIKES.close
		var way := Vector3(sin(one.turn), 0.0, cos(one.turn))
		# From where it's seen, which is off the beach as seen from the middle of the island
		if is_close: way = ((LightningBolt.off_the_beach(one.turn, Here.land) - ears) * Vector3(1, 0, 1)).normalized()
		var place := ears + way * SOMEWHERE
		if is_close: Sounds.play_from(&"strike", place, _outside(&"strike"))
		else: Sounds.play_from(&"thunder", place, (1.0 - (1.0 - FAINT) * one.far) * _outside(&"thunder"))

# Everything of a rocket is heard as much later than it's seen as it's far away
func _celebrate(ears: Vector3) -> void:
	var from := _celebrated
	var sees := Basis(Vector3.UP, Sounds.the().ears.rotation.y) * Vector3.FORWARD
	_celebrated = SharedTime.exact
	# Whoever just came hears those from now on
	if not is_instance_valid(fireworks) or not fireworks.visible or absf(_celebrated - from) > LATE: return
	for one in fireworks.rockets:
		var away := ears.distance_to(one.spot)
		var volume := Sounds.fading(away, FIREWORKS) * lerpf(1.0, FIREWORKS_IN_TENT, _tented) * (HOME_FIREWORKS if is_home else 1.0)
		var ahead := smoothstep(-0.4, 0.6, (one.spot - ears).normalized().dot(sees))
		# Not all of those that nobody looks at, or they become a barrage
		if one.any > lerpf(HEARD_BEHIND, 1.0, ahead): continue
		volume *= lerpf(BEHIND_THEM, 1.0, ahead)
		var burst := one.at / 1000.0 + Fireworks.RISE
		if one.any < RISES: _hear(&"firework_rises", one, ears, from, burst - Fireworks.RISE, volume)
		_hear(&"firework_big" if one.is_big else &"firework", one, ears, from, burst, volume)
		# Those of a whole row would be a barrage again
		if one.any > CRACKLES_HEARD: continue
		if one.kind == Fireworks.CRACKLE: _hear(&"firework_crackle", one, ears, from, burst + one.glow * CRACKLES_AT, volume)
		elif one.kind == Fireworks.WILLOW: _hear(&"firework_crackle", one, ears, from, burst + one.glow * WILLOW_CRACKLES_AT, volume * WILLOW_CRACKLES)

func _hear(name: StringName, one: Fireworks.Rocket, ears: Vector3, from: float, at: float, volume: float) -> void:
	var way := one.spot - ears
	var comes := at + way.length() / SOUND
	if comes <= from or comes > _celebrated: return
	# The same one on every screen
	Sounds.play_take(name, floori(one.any * 997.0), one.any * 2.0 - 1.0, ears + way.normalized() * SOMEWHERE, INF, volume)

func _live(ears: Vector3) -> void:
	# Whoever doesn't see them doesn't want to hear them either
	var out := float(animals)
	var day := out * (1.0 - dark)
	var dry := 1.0 - maxf(rain, snow)
	_crickets.set_volume(out * CRICKETS[nature] * maxf(0.0, dark * 2.0 - 1.0) * dry * _meadow * _outside(&"crickets"))
	if bee is Vector3 and animals: _bee.set_volume(Sounds.fading(ears.distance_to(bee), REACH[&"bee"]), bee)
	else: _bee.set_volume(0.0)
	var stays_out := 1.0 - smoothstep(HIDES.x, HIDES.y, wind)
	_sing(ears, BIRDS[nature] * out * _songs() * (0.15 + 0.85 * dry) * stays_out)
	var random := _calls(&"gull", day * (0.3 + 0.7 * dry) * stays_out)
	if random:
		var gull := _one_around(&"gull", gulls, ears, random)
		if gull >= 0: Sounds.play_at(&"gull", gulls[gull], REACH[&"gull"], _outside(&"gull"))
	# Somewhere in the woods, wherever that is
	random = _calls(&"owl", out * dry if dark > 0.7 else 0.0)
	if random:
		var volume := random.between(0.4, 1.0)
		var turn := random.next() * TAU
		Sounds.play_from(&"owl", ears + Vector3(sin(turn), 0.0, cos(turn)) * SOMEWHERE, volume * _treetops * _outside(&"owl"))
	random = _calls(&"grasshopper", GRASSHOPPERS[nature] * day if dry > DRY else 0.0)
	if random:
		var square := _square_around(&"grasshopper", ears, random)
		var lives := Flock.chances_of(["grasshopper", _called[&"grasshopper"], square.x, square.y])
		var wide: float = SQUARES[&"grasshopper"]
		var place := Vector3((square.x + lives.next()) * wide, 0.0, 0.0)
		place.z = (square.y + lives.next()) * wide
		place.y = Here.land.terrain_height(place.x, place.z)
		if _is_meadow(place): Sounds.play_at(&"grasshopper", place, REACH[&"grasshopper"])

# One bird after the other, as often as there are `many` of them, from 0 to 1
func _sing(ears: Vector3, many: float) -> void:
	if many <= 0.0: _answer = {}
	if _answer and SharedTime.exact >= _answer.at:
		if SharedTime.exact < _answer.at + LATE: _sing_from(_answer.place, _answer.kind, _answer.random)
		_answer = {}
	var lasts := 60.0 / SONGS
	var turn := floori(SharedTime.exact / lasts)
	if _called.get(&"bird", -1) == turn: return
	var since: float = SharedTime.exact - (turn + Flock.chances_of(["bird", turn]).next() * BEGINS) * lasts
	if since < 0.0: return
	_called[&"bird"] = turn
	# How many there were before
	var song := floori(turn % TURNS * many)
	if since > LATE or floori((turn % TURNS + 1) * many) == song: return
	song += turn / TURNS * floori(TURNS * many)
	var which := ORDER[song % ORDER.size()]
	var part := Vector2i(which % 3, which / 3)
	var kind := part.x + part.y + 2 * (song / ORDER.size())
	part = Vector2i(square_near(ears.x / PARTS, part.x), square_near(ears.z / PARTS, part.y))
	var random := Flock.chances_of(["bird", song, part.x, part.y])
	var there := _birds_of(part)
	if there.is_empty(): return
	var first: Vector3 = there.pop_at(int(random.next() * there.size()))
	_sing_from(first, kind, random)
	# Another one, with another song. One that is alone has nobody to answer it.
	there = there.filter(func(bird: Vector3) -> bool: return bird.distance_to(first) >= NEXT_TO_EACH_OTHER)
	if there.is_empty() or random.next() >= ANSWERS: return
	_answer = { at = SharedTime.exact + ANSWER_AFTER * (0.6 + random.next()), place = there[int(random.next() * there.size())], kind = kind + 1, random = random }

# Where those in some part of the island are
func _birds_of(part: Vector2i) -> Array[Vector3]:
	var there: Array[Vector3] = []
	for bird in birds: if floori(bird.x / PARTS) == part.x and floori(bird.z / PARTS) == part.y: there.append(bird)
	return there

func _sing_from(place: Vector3, kind: int, random: PawRandom) -> void:
	var loud := Sounds.fading(Sounds.the().ears.position.distance_to(place), REACH[&"bird"])
	var most := remap(loud, NEAR_BIRD, 1.0, NEAR_BIRD, LOUDEST_BIRD) / loud if loud > NEAR_BIRD else 1.0
	var take := kind % KINDS + KINDS * int(random.next() * TAKES)
	Sounds.play_take(&"bird", take, random.next() * 2.0 - 1.0, place, REACH[&"bird"], most * _outside(&"bird"))

# How much of all that there can be birds sing at this time of day. At night most sleep, and don't count as birds that are there.
func _songs() -> float: return lerpf(AFTER_DAWN, 1.0, smoothstep(DAWN[0], DAWN[1], hour) * (1.0 - smoothstep(DAWN[2], DAWN[3], hour)))

# One of the squares around the player, the same one for everyone who is close to it
static func _square_around(kind: StringName, ears: Vector3, random: PawRandom) -> Vector2i:
	return Vector2i(square_near(ears.x / SQUARES[kind], int(random.next() * 3)), square_near(ears.z / SQUARES[kind], int(random.next() * 3)))

# Whether there's grass at a spot, instead of sand, the ground of a camp, a tent or another roof
static func _is_meadow(place: Vector3) -> bool:
	return Footing.ground_at(Here.land, place.x, place.z) == &"grass" and not Surfaces.is_under_roof(Here.land, place.x, place.z, NEXT_TO_TENT)

static func square_near(at: float, one: int) -> int:
	var first := floori(at) - 1
	return first + posmod(one - first, 3)

# Which one of those that are there calls: any in the square whose turn it is, or -1 if that has none
static func _one_around(kind: StringName, all: PackedVector3Array, ears: Vector3, random: PawRandom) -> int:
	var square := _square_around(kind, ears, random)
	var there: Array[int] = []
	for i in all.size():
		if floori(all[i].x / SQUARES[kind]) == square.x and floori(all[i].z / SQUARES[kind]) == square.y: there.append(i)
	return there[int(random.next() * there.size())] if there else -1

# Whether one of a kind calls now, as often as there are `many` of it, from 0 to 1. When it does, and everything about it, is up to
# the time, so that everyone hears the same: it comes with the chances for that.
func _calls(kind: StringName, many: float) -> PawRandom:
	var count := floori(SharedTime.exact / EVERY[kind])
	if _called.get(kind, -1) == count: return null
	var random := Flock.chances_of([kind, count])
	var since: float = SharedTime.exact - (count + random.next()) * EVERY[kind]
	if since < 0.0 or since > LATE: return null
	_called[kind] = count
	return random if random.next() < many else null

func stop() -> void:
	for one: SoundLoop in [_wind, _air, _gale, _blizzard, _leaves, _rain, _rain_on_tent, _waves, _lapping, _surf, _river, _bubbles, _crickets, _bee, _fire]: one.stop()
