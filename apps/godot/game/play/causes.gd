class_name Causes
extends RefCounted
# Finds what `Happenings` need to know: birds that take off, who arrives, the weather, lightning, ghosts, fireworks and all that.
# Only what is the same for everyone: where it is by the server's clock, or what the server said.

# How often it looks around, in seconds
const LOOKS := 0.2
# How long ago lightning may have been to still be a surprise, in ms
const LIGHTNING_LATE := 800.0
# Where to look for what's in the sky, away from whoever looks and up, in metres
const STRIKES_AT := Vector2(60, 12)
const AURORA_AT := Vector2(60, 50)
const DROPS_FROM := Vector2(1.0, 1.5)
# How strong northern lights have to be, and how dark it is for fireworks, from 0 to 1
const AURORA_SEEN := 0.3
const FIREWORKS_SEEN := 0.4
# How thick the haze may be to still see anything of either, from 0 to 1
const HAZE := 0.5
# It takes a rocket so many turns to be seen, and there's one in one of those before that
const ROCKETS_AFTER := 2
const ROCKETS_BACK := 6

var happenings: Happenings
var _people: Dictionary
var _heaven: Heaven
var _creatures: Creatures
var _ghosts: Ghosts
var _party: Node
var _weather := ""
var _lightning := -1
var _owed := 0.0


func _init(its_happenings: Happenings, heaven: Heaven, people: Dictionary) -> void:
	happenings = its_happenings
	_heaven = heaven
	_people = people


# There are others on every island
func settle(creatures: Creatures) -> void:
	_creatures = creatures
	creatures.flew_up.connect(_fly_up)


# Someone comes to the camp. Also for whoever comes themselves, as others look at them.
func arrive(id: String, now: float) -> void:
	var find := func(one: Avatar) -> Variant:
		var them: Avatar = _people.get(id)
		return _head(them) if them and them != one else null
	happenings.happen(&"arrives", "arrives " + id, now / 1000.0, find, _people)


# Whoever comes to a camp doesn't wonder about the weather there
func forget_weather() -> void: _weather = ""


# `now` is the server's clock in ms, and `weather` how it changes at the camp, as `Weather` has it, or empty without one
func update(seconds: float, now: float, weather: Dictionary, decorations: Decorations) -> void:
	_strike(now)
	_owed += seconds
	if _owed < LOOKS: return
	_owed = 0.0
	_change_weather(now, weather)
	if decorations.party != _party:
		_party = decorations.party
		_ghosts = null
		if decorations.party: for one: Node in decorations.party.moving: if one is Ghosts: _ghosts = one
	var is_clear := _heaven.weather_now.haze < HAZE
	_show(&"ghost", _ghosts != null and _ghosts.visible, _find_ghost)
	_show(&"butterfly", _creatures != null and _creatures.are_shown, _find_butterfly)
	_show(&"fireworks", _heaven.fireworks != null and _heaven.dark > FIREWORKS_SEEN and is_clear, _find_rocket)
	_show(&"aurora", _heaven.curtains.strength > AURORA_SEEN and is_clear, _find_aurora)


func _show(kind: StringName, is_there: bool, find: Callable) -> void:
	if is_there: happenings.shows[kind] = find
	else: happenings.shows.erase(kind)


func _fly_up(critter: Critter, to: Vector3) -> void:
	# The same bird may be scared again, but never to the same place at once
	var key := "bird %d %d %d %d" % [critter.number, critter.trip.count, roundi(to.x * 10), roundi(to.z * 10)]
	happenings.happen(&"bird", key, SharedTime.exact, func(_one: Avatar) -> Variant: return critter.at, _people)


func _strike(now: float) -> void:
	var one := _heaven.lightning
	if not one or not _heaven.weather_now.is_stormy() or one.shape == _lightning: return
	_lightning = one.shape
	if one.ago > LIGHTNING_LATE or one.far > Weather.STRIKES.seen: return
	var kind := &"lightning" if one.far < Weather.STRIKES.close else &"flash"
	var way: float = one.turn
	happenings.happen(kind, "lightning %d" % one.shape, (now - one.ago) / 1000.0, func(who: Avatar) -> Variant: return _from(who, way, STRIKES_AT), _people)


func _change_weather(now: float, weather: Dictionary) -> void:
	var before := _weather
	_weather = _heaven.weather
	if before == _weather or not before: return
	var was: StringName = Happenings.WEATHERS.get(StringName(before), &"clears")
	var kind: StringName = Happenings.WEATHERS.get(StringName(_weather), &"clears")
	if was == kind: return
	var spell := Weather.spell_at(weather, now) if weather else 0
	var find := func(one: Avatar) -> Variant: return null if _has_roof(one) else _from(one, one.pose.yaw, DROPS_FROM)
	happenings.happen(kind, "%s %d" % [kind, spell], now / 1000.0, find, _people)


func _find_ghost(one: Avatar, at: float) -> Callable:
	if not is_instance_valid(_ghosts): return Callable()
	var ghosts := _ghosts
	var here := one.at()
	var best := 0
	var least := INF
	for i in Ghosts.COUNT:
		var away := ghosts.place_of(i, at).distance_squared_to(here)
		if away >= least: continue
		least = away
		best = i
	return func(_one: Avatar) -> Variant: return ghosts.place_of(best, SharedTime.exact) if is_instance_valid(ghosts) else null


func _find_butterfly(one: Avatar, at: float) -> Callable:
	var here := one.at()
	var critter := _creatures.butterfly_near(here, at, Happenings.KINDS[&"butterfly"].far)
	return (func(_one: Avatar) -> Variant: return critter.at) if critter else Callable()


# The last one that went up by then
func _find_rocket(one: Avatar, at: float) -> Callable:
	if _has_roof(one): return Callable()
	var turn := floori(at * 1000.0 / Fireworks.EVERY) - ROCKETS_AFTER
	for back in ROCKETS_BACK:
		var rocket := Fireworks.rocket_of(turn - back)
		if rocket: return func(_one: Avatar) -> Variant: return rocket.spot
	return Callable()


func _find_aurora(one: Avatar, at: float) -> Callable:
	if _has_roof(one): return Callable()
	var way := Rounds.chance_of([one.animal.who(), "aurora", floori(at)]) * TAU
	return func(who: Avatar) -> Variant: return _from(who, way, AURORA_AT)


static func _from(one: Avatar, way: float, far: Vector2) -> Vector3: return _head(one) + Vector3(sin(way) * far.x, far.y, cos(way) * far.x)

static func _head(one: Avatar) -> Vector3: return one.animal.head_place().origin

static func _has_roof(one: Avatar) -> bool: return Surfaces.has_roof_above(Here.land, one.at())
