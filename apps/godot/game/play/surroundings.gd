class_name Surroundings
extends RefCounted
# Little things around people that are worth a look now and then: a leaf that comes off a tree, a puddle, the sea, someone's food over
# a fire, what's put up for a holiday, fireflies, the sun as it sets, and stars. Only from what the camp has in common, and only
# what's ahead of them, as nobody turns around for these. See `Causes` for all the rest.
#
#   surroundings.follow(happenings)        # which of these there are right now
#   surroundings.drop = _drop_leaf         # lets a leaf go that someone looks at, so everyone sees that one

# How far away these may be, in metres, and how far from straight ahead, in radians
const LEAVES := 5.0
const PUDDLES := 2.4
const FOOD := 4.5
const FESTIVE := 8.0
const FIREFLIES := 4.5
const AHEAD := 1.5
# How much water it takes to look at, how strong the weather is that puts fireflies out, how dark it has to be for them, for what's
# spooky and for stars, from 0 to 1
const WATER := 0.45
const FIREFLIES_HIDE := 0.25
const FIREFLIES_FROM := 0.75
const SPOOKY_FROM := 0.4
const STARS_FROM := 0.92
# How high the sun is while it's worth watching, as the height of the way to it, and how far away to look for it, in metres
const SUN_LOW := Vector2(-0.04, 0.24)
const SKY := 60.0
# How high to look for stars, and how far aside, in radians
const STARS_UP := 0.75
const STARS_ASIDE := 0.9
# The sea is this far away, in metres, in one of so many ways, and this deep there. They look out this far.
const SHORE := 5.0
const SHORE_WAYS := 8
const SHORE_DEEP := -0.35
const SEA := 14.0
# How they blink, as `fireflies.gdshader` has it, and how bright one has to be for someone to turn to it
const BLINKS := Vector2(1.1, 7.0)
const GLOWS := 0.5
# What's put up for holidays, and how high up to look at it, in metres. The others are at everyone's feet, or only poles.
const PUT_UP: Dictionary[StringName, float] = {
	&"christmasTree": 2.5, &"snowman": 0.9, &"balloons": 2.0, &"heart": 1.4, &"eggTree": 1.6, &"eggBasket": 0.4, &"arch": 2.4,
}
const SPOOKY: Dictionary[StringName, float] = { &"pumpkins": 0.35, &"grinningTree": 1.8 }

# How hard a gust has to be, from 0 to 1, to make someone brace themselves, and where to look for it, against `Wind.WAY`, in metres
const GUST := 0.62
const GUST_FROM := Vector3(-8.6, 0.4, -5.0)
const WINDY: Array[String] = ["storm", "blizzard"]

# How hard a gust blows at a spot right now, from 0 to 1, the same on every screen: `Wind.gust_at`, once there is one
var gust_at := func(_place: Vector3) -> float: return 0.0
# Called with the tree, the spot and the camp's nature
var drop := Callable()
# Where fireflies live, when each blinks, and where one is by its number and `SharedTime.short`. None, until `know_fireflies`.
var _homes := PackedVector3Array()
var _beats := PackedFloat32Array()
var _firefly_at := Callable()
var _camp: CampNow
var _people: Dictionary
# Those with leaves, on the island they were found on
var _trees: Array[Prop] = []
var _land: Land


func _init(camp: CampNow, people: Dictionary) -> void:
	_camp = camp
	_people = people


# They have to live at the same spots on every screen, whatever season and how many plants someone picked for themselves
func know_fireflies(homes: PackedVector3Array, beats: PackedFloat32Array, spot: Callable) -> void:
	_homes = homes
	_beats = beats
	_firefly_at = spot


func follow(happenings: Happenings) -> void:
	var is_dry := not _camp.weather in Happenings.WEATHERS
	var is_out := _camp.is_clear() and is_dry
	happenings.show(&"leaf", _find_leaf if _camp.nature == "fall" or _camp.nature == "spring" else Callable())
	happenings.show(&"puddle", _find_puddle if _camp.puddles() > WATER else Callable())
	happenings.show(&"sea", _find_sea)
	happenings.show(&"gust", _find_gust if _camp.weather in WINDY else Callable())
	happenings.show(&"cooking", _find_food)
	happenings.show(&"festive", _find_festive if Here.extras.in_season(_camp.season) else Callable())
	happenings.show(&"spooky", _find_spooky if _camp.season == "halloween" and _camp.dark > SPOOKY_FROM else Callable())
	var glows := _homes and _camp.dark > FIREFLIES_FROM and _camp.nature != "winter" and maxf(_camp.weather_now.rain, _camp.weather_now.snow) < FIREFLIES_HIDE
	happenings.show(&"firefly", _find_firefly if glows else Callable())
	var sun := Daylight.way_to(true, _camp.hour).y
	happenings.show(&"sunset", _find_sun if is_out and sun > SUN_LOW.x and sun < SUN_LOW.y else Callable())
	happenings.show(&"stars", _find_stars if is_out and _camp.dark > STARS_FROM else Callable())


# Whether it's ahead of someone
static func _is_ahead(one: Avatar, at: Vector3) -> bool:
	return absf(angle_difference(one.pose.yaw, atan2(at.x - one.pose.x, at.z - one.pose.z))) < AHEAD


static func _away(one: Avatar, x: float, z: float) -> float: return Vector2(x - one.pose.x, z - one.pose.z).length()


static func _sight(one: Avatar, at: Vector3) -> Happenings.Sight: return Happenings.Sight.new(at) if _is_ahead(one, at) else null


# One that comes off on their side of the tree as soon as they look there
func _find_leaf(one: Avatar, at: float) -> Happenings.Sight:
	if _land != Here.land:
		_land = Here.land
		_trees.assign(_land.props.filter(func(prop: Prop) -> bool: return prop.kind in Particles.CROWNS and prop.kind != &"pine"))
	for tree in _trees:
		var away := _away(one, tree.x, tree.z)
		if away > LEAVES: continue
		var crown: Array = Particles.CROWNS[tree.kind]
		var chance := Rounds.chance_of([one.animal.who(), "leaf", floori(at)])
		var side := Vector2(one.pose.x - tree.x, one.pose.z - tree.z) / away * minf(crown[0].x * tree.scale, away)
		var from := Vector3(tree.x + side.x, tree.y + lerpf(crown[1].x, crown[1].y, chance) * tree.scale, tree.z + side.y)
		if not _is_ahead(one, from): continue
		var fell := [false]
		var falls := func(_one: Avatar) -> Variant:
			if not fell[0] and drop: drop.call(tree, from, StringName(_camp.nature), at)
			fell[0] = true
			return Particles.leaf_at(from, at, SharedTime.exact - at)
		return Happenings.Sight.new(from, falls)
	return null


func _find_puddle(one: Avatar, _at: float) -> Happenings.Sight:
	if not Avatar.puddles: return null
	for puddle in Avatar.puddles.all:
		if _away(one, puddle.x, puddle.z) > PUDDLES or not Avatar.puddles.is_in(puddle.x, puddle.z, _camp.puddles()): continue
		return _sight(one, Vector3(puddle.x, Here.land.terrain_height(puddle.x, puddle.z), puddle.z))
	return null


func _find_sea(one: Avatar, _at: float) -> Happenings.Sight:
	var out := Vector2.ZERO
	for i in SHORE_WAYS:
		var way := Vector2.from_angle(TAU * i / SHORE_WAYS)
		if Here.land.terrain_height(one.pose.x + way.x * SHORE, one.pose.z + way.y * SHORE) < SHORE_DEEP: out += way
	if out.length_squared() < 1.0: return null
	out = out.normalized() * SEA
	return _sight(one, Vector3(one.pose.x + out.x, 0.0, one.pose.z + out.y))


# Whoever it is that turns to it only does so in the gust itself
func _find_gust(one: Avatar, _at: float) -> Happenings.Sight:
	if Causes.has_roof(one): return null
	var blows := func(who: Avatar) -> Variant: return Causes.head(who) + GUST_FROM if gust_at.call(who.pose.place()) > GUST else null
	return Happenings.Sight.new(one.pose.place() + GUST_FROM, blows)


func _find_food(one: Avatar, _at: float) -> Happenings.Sight:
	for other: Avatar in _people.values():
		if other == one or not _is_cooking(other) or _away(one, other.pose.x, other.pose.z) > FOOD: continue
		if not _is_ahead(one, other.skewer.at): continue
		return Happenings.Sight.new(other.skewer.at, func(_one: Avatar) -> Variant: return other.skewer.at if is_instance_valid(other) and _is_cooking(other) else null)
	return null


static func _is_cooking(one: Avatar) -> bool: return one.skewer.phase == &"roast" and one.skewer.stage != &"burning"


func _find_festive(one: Avatar, _at: float) -> Happenings.Sight: return _find_prop(one, PUT_UP)

func _find_spooky(one: Avatar, _at: float) -> Happenings.Sight: return _find_prop(one, SPOOKY)


func _find_prop(one: Avatar, kinds: Dictionary[StringName, float]) -> Happenings.Sight:
	for prop in Here.extras.in_season(_camp.season):
		if prop.kind not in kinds or _away(one, prop.x, prop.z) > FESTIVE: continue
		var at := Vector3(prop.x, prop.y + kinds[prop.kind] * prop.scale, prop.z)
		if _is_ahead(one, at): return Happenings.Sight.new(at)
	return null


# The closest one that glows. The last ones hide as soon as it drizzles, see `Fireflies.update`.
func _find_firefly(one: Avatar, at: float) -> Happenings.Sight:
	var time := fposmod(at, SharedTime.STARTS_OVER)
	var best := -1
	var least := FIREFLIES
	for i in floori(_homes.size() * (1.0 - FIREFLIES_HIDE)):
		var away := _away(one, _homes[i].x, _homes[i].z)
		if away >= least or sin(time * BLINKS.x + _beats[i] * BLINKS.y) < GLOWS or not _is_ahead(one, _homes[i]): continue
		least = away
		best = i
	if best < 0: return null
	return Happenings.Sight.new(_firefly_at.call(best, time), func(_one: Avatar) -> Variant: return _firefly_at.call(best, SharedTime.short()))


func _find_sun(one: Avatar, _at: float) -> Happenings.Sight:
	if Causes.has_roof(one): return null
	return _sight(one, Causes.head(one) + Daylight.way_to(true, _camp.hour) * SKY)


func _find_stars(one: Avatar, at: float) -> Happenings.Sight:
	if Causes.has_roof(one): return null
	var way := one.pose.yaw + (Rounds.chance_of([one.animal.who(), "stars", floori(at)]) - 0.5) * 2.0 * STARS_ASIDE
	return Happenings.Sight.new(Causes.head(one) + Vector3(sin(way) * cos(STARS_UP), sin(STARS_UP), cos(way) * cos(STARS_UP)) * SKY)
