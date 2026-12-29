class_name Causes
extends RefCounted
# Finds what `Happenings` need to know: birds that take off, who arrives, the weather, lightning, ghosts, fireworks and all that.
# Only what is the same for everyone: what the server said, what it's like at the camp, and where things are by the server's clock.
# Nothing here is up to what the player sees, as they may have picked another sky for themselves. Only those who switched animals off
# don't see anyone react to one.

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
# It takes a rocket so many turns to be seen, and there's one in one of those before that
const ROCKETS_AFTER := 4
const ROCKETS_BACK := 8
# What animals do
const ANIMALS: Array[StringName] = [&"bird", &"butterfly"]

var happenings: Happenings
var wildlife: Wildlife
var surroundings: Surroundings
var _people: Dictionary
var _camp: CampNow
var _weather := ""
var _lightning := -1
var _owed := 0.0


func _init(its_happenings: Happenings, camp: CampNow, people: Dictionary) -> void:
	happenings = its_happenings
	_camp = camp
	_people = people
	wildlife = Wildlife.new(camp)
	surroundings = Surroundings.new(camp, people)


# Someone comes to the camp, to a spot. Also for whoever comes themselves, as others look at them.
func arrive(id: String, spot: Vector3, now: float) -> void:
	var find := func(one: Avatar) -> Variant:
		var them: Avatar = _people.get(id)
		return head(them) if them and them != one else null
	happenings.happen(&"arrives", "arrives " + id, now / 1000.0, find, _people, spot)


# Whoever comes to a camp doesn't wonder about the weather there
func forget_weather() -> void: _weather = ""


# `now` is the server's clock in ms
func update(seconds: float, now: float, decorations: Decorations) -> void:
	_strike(now)
	_owed += seconds
	if _owed < LOOKS: return
	_owed = 0.0
	wildlife.update(decorations)
	_change_weather(now)
	if wildlife.are_shown(): for one in wildlife.scared(_people, now / 1000.0): _fly_up(one)
	else: happenings.stop(ANIMALS)
	var is_clear := _camp.is_clear()
	happenings.show(&"ghost", _find_ghost if wildlife.ghosts else Callable())
	happenings.show(&"butterfly", _find_butterfly if wildlife.are_shown() else Callable())
	happenings.show(&"fireworks", _find_rocket if _camp.season == "newyear" and _camp.dark > FIREWORKS_SEEN and is_clear else Callable())
	happenings.show(&"aurora", _find_aurora if _camp.aurora > AURORA_SEEN and is_clear else Callable())
	surroundings.follow(happenings)


func _fly_up(one: Wildlife.Flight) -> void:
	var find := func(_who: Avatar) -> Variant: return one.place()
	happenings.happen(&"bird", one.key, one.since, find, _people, one.from)


# A bush rustles, and something flies out of it if there's a `flight`
func stir(one: Stirs.Stir, since: float, flight: Flushed.Flight) -> void:
	var kind := &"bird" if flight else &"rustle"
	var far: float = Happenings.KINDS[kind].far
	if not _people.values().any(func(who: Avatar) -> bool: return who.at().distance_squared_to(one.middle) < far * far): return
	var find := func(_who: Avatar) -> Variant: return flight.place() if flight else one.middle
	happenings.happen(kind, "%s %s" % [kind, one.key], since, find, _people, one.middle)


func _strike(now: float) -> void:
	var one := _camp.lightning
	if not one or one.shape == _lightning: return
	_lightning = one.shape
	if one.ago > LIGHTNING_LATE or one.far > Weather.STRIKES.seen: return
	var kind := &"lightning" if one.far < Weather.STRIKES.close else &"flash"
	var way: float = one.turn
	happenings.happen(kind, "lightning %d" % one.shape, (now - one.ago) / 1000.0, func(who: Avatar) -> Variant: return _from(who, way, STRIKES_AT), _people)


func _change_weather(now: float) -> void:
	var before := _weather
	_weather = _camp.weather
	if before == _weather or not before: return
	var was: StringName = Happenings.WEATHERS.get(StringName(before), &"clears")
	var kind: StringName = Happenings.WEATHERS.get(StringName(_weather), &"clears")
	if was == kind: return
	var find := func(one: Avatar) -> Variant: return null if has_roof(one) else _from(one, one.pose.yaw, DROPS_FROM)
	happenings.happen(kind, "%s %d" % [kind, _camp.spell], minf(now, _camp.weather_since) / 1000.0, find, _people)


func _find_ghost(one: Avatar, at: float) -> Happenings.Sight:
	var ghosts := wildlife.ghosts
	var here := one.at()
	var best := Vector3.INF
	var which := 0
	for i in Ghosts.COUNT:
		var there := ghosts.spot(i, at)
		if there.distance_squared_to(here) >= best.distance_squared_to(here): continue
		best = there
		which = i
	return Happenings.Sight.new(best, func(_one: Avatar) -> Variant: return wildlife.ghosts.spot(which, SharedTime.exact) if wildlife.ghosts else null)


func _find_butterfly(one: Avatar, at: float) -> Happenings.Sight:
	var trip := wildlife.butterfly_near(one.at(), at, Happenings.KINDS[&"butterfly"].far)
	if not trip: return null
	return Happenings.Sight.new(Wildlife.place_on(trip, at), func(_one: Avatar) -> Variant: return Wildlife.place_on(trip, SharedTime.exact))


# The last one that went up by then
func _find_rocket(one: Avatar, at: float) -> Happenings.Sight:
	if has_roof(one): return null
	var turn := floori(at * 1000.0 / Fireworks.EVERY) - ROCKETS_AFTER
	for back in ROCKETS_BACK:
		var rockets := Fireworks.rockets_of(turn - back)
		if not rockets: continue
		return Happenings.Sight.new(rockets[floori(Rounds.chance_of([one.animal.who(), "rocket", turn]) * rockets.size())].spot)
	return null


func _find_aurora(one: Avatar, at: float) -> Happenings.Sight:
	if has_roof(one): return null
	var way := Rounds.chance_of([one.animal.who(), "aurora", floori(at)]) * TAU
	return Happenings.Sight.new(_from(one, way, AURORA_AT))


static func _from(one: Avatar, way: float, far: Vector2) -> Vector3: return head(one) + Vector3(sin(way) * far.x, far.y, cos(way) * far.x)

static func head(one: Avatar) -> Vector3: return one.animal.head_place().origin

static func has_roof(one: Avatar) -> bool: return Surfaces.has_roof_above(Here.land, one.at())
