class_name Happenings
extends RefCounted
# What happens around people, and what each of them makes of it: some look up, some hide, and some don't care. It's all up to who
# they are, what it is and the server's clock, so it's the same on every screen, and never everyone at once. `Awareness` decides
# whether they have an eye for it, and `Reactions` has what it looks like.
#
#   happenings.happen(&"bird", "bird 3 1041", since, find, people)   # once for each. `find.call(who)` is where it is for an avatar, or null.
#   happenings.show(&"ghost", see)                                   # what goes on for longer: `see.call(who, at)` returns a `Sight`, or null

# For each kind: which share of people would react to it, and how many of those in one place do at most, from how far away, in metres,
# how long after it, and for how long, in seconds, how much it matters next to `Awareness.SIGHTS`, and what they do about it and
# feel, with how likely that is. What goes on for longer has `every`: each of them may look up once in so many seconds. With `later`
# that share of them only looks because the others do. What's `little` is for those with nothing else to do, and only now and then.
const KINDS := {
	# One takes off close by
	&"bird": { share = 0.75, most = 4, later = 0.4, far = 9.0, after = Vector2(0.08, 0.9), lasts = Vector2(1.3, 3.2), weight = 4, ways = [
		[0.45, &"", &"curious"], [0.2, &"leans", &"wonder"], [0.15, &"points", &"delighted"], [0.2, &"backs off", &"startled"],
	] },
	# Something is in a bush
	&"rustle": { share = 0.55, most = 3, later = 0.25, far = 8.0, after = Vector2(0.15, 1.1), lasts = Vector2(1.6, 3.6), weight = 2, ways = [
		[0.45, &"", &"curious"], [0.3, &"leans", &"curious"], [0.1, &"points", &"wonder"], [0.15, &"backs off", &"startled"],
	] },
	&"butterfly": { share = 0.6, far = 2.8, every = 15.0, lasts = Vector2(2.2, 5.0), weight = 2, ways = [
		[0.5, &"", &"curious"], [0.3, &"leans", &"wonder"], [0.1, &"feels", &"glad"], [0.1, &"points", &"delighted"],
	] },
	&"ghost": { share = 0.5, far = 15.0, every = 16.0, lasts = Vector2(2.0, 5.0), weight = 3, ways = [
		[0.35, &"", &"wonder"], [0.1, &"", &"curious"], [0.18, &"hides", &"spooked"], [0.12, &"backs off", &"startled"], [0.15, &"waves", &"glad"],
		[0.1, &"points", &"wonder"],
	] },
	&"fireworks": { share = 0.7, far = INF, every = 7.0, lasts = Vector2(2.2, 5.5), weight = 3, ways = [
		[0.55, &"", &"wonder"], [0.15, &"points", &"delighted"], [0.2, &"hops", &"delighted"], [0.1, &"ducks", &"spooked"],
	] },
	&"aurora": { share = 0.35, far = INF, every = 30.0, lasts = Vector2(3.5, 8.0), weight = 2, ways = [
		[0.75, &"", &"wonder"], [0.15, &"points", &"wonder"], [0.1, &"leans", &"glad"],
	] },
	# What there is around them anyway, see `Surroundings`
	&"leaf": { share = 0.5, little = true, far = INF, every = 21.0, lasts = Vector2(2.6, 4.6), weight = 1, ways = [
		[0.45, &"", &"wonder"], [0.3, &"feels", &"glad"], [0.25, &"", &"curious"],
	] },
	&"puddle": { share = 0.5, little = true, far = INF, every = 23.0, lasts = Vector2(2.2, 4.0), weight = 1, ways = [
		[0.4, &"dips", &"glad"], [0.35, &"leans", &"curious"], [0.25, &"", &"curious"],
	] },
	&"sea": { share = 0.5, little = true, far = INF, every = 27.0, lasts = Vector2(3.0, 7.0), weight = 1, ways = [
		[0.55, &"", &"wonder"], [0.25, &"", &"glad"], [0.2, &"leans", &"curious"],
	] },
	&"cooking": { share = 0.6, little = true, far = INF, every = 19.0, lasts = Vector2(2.4, 4.4), weight = 1, ways = [
		[0.6, &"sniffs", &"hungry"], [0.25, &"leans", &"hungry"], [0.15, &"", &"hopeful"],
	] },
	&"festive": { share = 0.5, little = true, far = INF, every = 25.0, lasts = Vector2(2.4, 5.5), weight = 1, ways = [
		[0.45, &"", &"wonder"], [0.25, &"leans", &"glad"], [0.18, &"points", &"delighted"], [0.12, &"hops", &"delighted"],
	] },
	&"spooky": { share = 0.5, little = true, far = INF, every = 25.0, lasts = Vector2(2.0, 4.0), weight = 1, ways = [
		[0.4, &"", &"curious"], [0.25, &"leans", &"wonder"], [0.2, &"backs off", &"startled"], [0.15, &"hides", &"spooked"],
	] },
	&"firefly": { share = 0.5, little = true, far = INF, every = 22.0, lasts = Vector2(2.6, 5.0), weight = 1, ways = [
		[0.5, &"", &"wonder"], [0.35, &"feels", &"glad"], [0.15, &"leans", &"curious"],
	] },
	&"sunset": { share = 0.6, little = true, far = INF, every = 34.0, lasts = Vector2(5.0, 11.0), weight = 1, ways = [
		[0.6, &"", &"wonder"], [0.3, &"", &"glad"], [0.1, &"points", &"wonder"],
	] },
	# Only while it blows hard enough
	&"gust": { share = 0.6, little = true, far = INF, every = 13.0, lasts = Vector2(1.6, 3.2), weight = 1, ways = [
		[0.6, &"braces", &"grumbles"], [0.2, &"ducks", &"spooked"], [0.2, &"", &"startled"],
	] },
	&"stars": { share = 0.5, little = true, far = INF, every = 38.0, lasts = Vector2(3.5, 8.0), weight = 1, ways = [
		[0.8, &"", &"wonder"], [0.2, &"points", &"wonder"],
	] },
	# Right off the beach, or further out
	&"lightning": { share = 0.92, most = 7, later = 0.35, far = INF, after = Vector2(0.02, 0.7), lasts = Vector2(1.2, 2.8), weight = 9, ways = [
		[0.35, &"backs off", &"startled"], [0.25, &"ducks", &"spooked"], [0.2, &"hides", &"spooked"], [0.1, &"", &"startled"], [0.1, &"", &"wonder"],
	] },
	&"flash": { share = 0.45, most = 4, later = 0.3, far = INF, after = Vector2(0.15, 1.2), lasts = Vector2(1.2, 2.6), weight = 4, ways = [
		[0.6, &"", &"wonder"], [0.25, &"", &"curious"], [0.15, &"ducks", &"spooked"],
	] },
	# Someone new
	&"arrives": { share = 0.7, most = 3, later = 0.3, far = 11.0, after = Vector2(0.2, 1.8), lasts = Vector2(1.6, 3.4), weight = 5, ways = [
		[0.45, &"", &"glad"], [0.3, &"", &"curious"], [0.15, &"leans", &"glad"], [0.1, &"hops", &"delighted"],
	] },
	# It begins, and it's over
	&"rain": { share = 0.7, most = 6, far = INF, after = Vector2(0.4, 9.0), lasts = Vector2(1.7, 3.2), weight = 4, ways = [
		[0.35, &"feels", &"curious"], [0.35, &"", &"grumbles"], [0.2, &"", &"wonder"], [0.1, &"hops", &"glad"],
	] },
	&"snow": { share = 0.75, most = 7, far = INF, after = Vector2(0.4, 10.0), lasts = Vector2(1.8, 3.8), weight = 4, ways = [
		[0.35, &"feels", &"wonder"], [0.4, &"", &"wonder"], [0.25, &"hops", &"delighted"],
	] },
	&"blizzard": { share = 0.8, most = 6, far = INF, after = Vector2(0.3, 7.0), lasts = Vector2(1.5, 3.0), weight = 4, ways = [
		[0.6, &"", &"grumbles"], [0.4, &"ducks", &"spooked"],
	] },
	&"clears": { share = 0.5, most = 5, far = INF, after = Vector2(1.0, 11.0), lasts = Vector2(1.6, 3.4), weight = 3, ways = [
		[0.6, &"", &"glad"], [0.25, &"", &"wonder"], [0.15, &"hops", &"glad"],
	] },
}
# From this share of how far it can be noticed on, fewer do
const FADES_FROM := 0.6
# Who is this close together, in metres, is in one place. One of them reacts, and one more for every so many there.
const TOGETHER := 12.0
const ONE_IN := 4
# What goes on for longer has no more than this share of those in one place looking at once, on average, and no more than so many
const LOOKING := 0.17
const LOOKING_MOST := 1.8
# This much of that for what's little, as there are several of those at a time
const LITTLE := 0.3
# How long it takes until someone looks where the others do, in seconds
const LATER := Vector2(1.4, 5.0)
# Some always react to a kind of thing in the way they are, and it's up to chance otherwise
const IS_USUAL := 0.6
# Whoever is only made now may still have to know about what happened so many seconds ago
const RECENT := 8.0
# What changes with the weather
const WEATHERS: Dictionary[StringName, StringName] = { &"rain": &"rain", &"storm": &"rain", &"snow": &"snow", &"blizzard": &"blizzard" }

# What one of them does about something
class Reaction:
	var kind := &""
	var key := ""
	# On the server's clock, in seconds
	var from := 0.0
	var until := 0.0
	var weight := 0
	var manner := &""
	var feeling := &""
	var find: Callable
	var is_little := false

# Where something is when someone looks up for it, and from then on, if it moves
class Sight:
	var at := Vector3.ZERO
	var find: Callable

	func _init(its_at: Vector3, its_find := Callable()) -> void:
		at = its_at
		find = its_find if its_find else func(_one: Avatar) -> Variant: return its_at

class Recent:
	var kind := &""
	var key := ""
	var since := 0.0
	var find: Callable
	# Where it was then, if everyone knows that, or null
	var spot: Variant
	# How many people there were when it was last decided who reacts, and those who do
	var count := 0
	var chosen: Dictionary[String, bool] = {}

# What goes on right now, by kind
var _shows: Dictionary[StringName, Callable] = {}
# All of theirs that are still to come or go on
var _reactions: Dictionary[String, Array] = {}
var _recent: Array[Recent] = []
# In which of its turns someone is for each of the shows, and how much sooner theirs begin than those of others
var _turns: Dictionary[String, Dictionary] = {}
var _sooner: Dictionary[String, Dictionary] = {}
# When it's someone's turn again for any of them
var _due: Dictionary[String, float] = {}

# Something happened at `since`, on the server's clock in seconds. The key is the same for it on every screen. Who is close enough is up
# to where it was then, which is the `spot`, or else where it can be found at first.
func happen(kind: StringName, key: String, since: float, find: Callable, people: Dictionary, spot: Variant = null) -> void:
	var one := Recent.new()
	one.kind = kind
	one.key = key
	one.since = since
	one.find = find
	one.spot = spot
	_recent.append(one)
	_tell(one, people, since)

# What goes on for as long as `see` is something to call
func show(kind: StringName, see: Callable) -> void:
	if see.is_valid() == (kind in _shows): return
	if see: _shows[kind] = see
	else: _shows.erase(kind)
	_due.clear()

# Nobody does anything about these anymore
func stop(kinds: Array[StringName]) -> void:
	var goes_on := func(one: Variant) -> bool: return one.kind not in kinds
	_recent = _recent.filter(goes_on)
	for id: String in _reactions: if not _reactions[id].all(goes_on): _reactions[id] = _reactions[id].filter(goes_on)

func forget(id: String) -> void:
	_due.erase(id)
	_reactions.erase(id)
	_turns.erase(id)
	_sooner.erase(id)

# What someone does about something right now, or null. Of two at once it's the one that matters more, or began earlier, and nobody
# gets back to the other one: that doesn't depend on which of them was known first, which may differ from screen to screen.
func of(id: String, now: float) -> Reaction:
	var all: Array = _reactions.get(id, [])
	if not all: return null
	var its: Reaction = null
	var others := 0
	for one: Reaction in all:
		if now < one.from: continue
		others += 1
		if now < one.until and (not its or one.weight > its.weight or (one.weight == its.weight and one.from < its.from)): its = one
	if others > int(its != null): _reactions[id] = all.filter(func(one: Reaction) -> bool: return now < one.from or one == its)
	return its

# Whoever has something else to do is done with it, unless it's still to come
func drop(id: String, now: float) -> void:
	if of(id, now): _reactions[id] = _reactions[id].filter(func(one: Reaction) -> bool: return now < one.from)

# Now and then is enough: everything begins a moment after it's known
func update(now: float, people: Dictionary) -> void:
	for one: Recent in _recent: _tell(one, people, now)
	if _recent and now - _recent[0].since > RECENT: _recent.pop_front()
	for id: String in people:
		if now < _due.get(id, 0.0): continue
		var turns: Dictionary = _turns.get_or_add(id, {})
		var due := INF
		for kind: StringName in _shows:
			var every: float = KINDS[kind].every
			var sooner: float = _sooner.get_or_add(id, {}).get_or_add(kind, Rounds.chance_of([id, kind, "sooner"]))
			var turn := floori(now / every + sooner)
			due = minf(due, (turn + 1 - sooner) * every)
			if turns.get(kind) == turn: continue
			turns[kind] = turn
			_look_up(kind, id, people, turn, (turn - sooner) * every)
		_due[id] = due

# Whoever comes to a camp only gets to know those there one after the other, and who reacts is up to all of them. So it's decided
# again with each, but for those who began already.
func _tell(one: Recent, people: Dictionary, now: float) -> void:
	if one.count == people.size(): return
	one.count = people.size()
	var way: Dictionary = KINDS[one.kind]
	var chosen := _choose(one, people)
	for id: String in one.chosen.keys():
		if id in chosen or id not in _reactions: continue
		var kept: Array = _reactions[id].filter(func(its: Reaction) -> bool: return its.key != one.key or its.from <= now)
		if kept.size() == _reactions[id].size(): continue
		_reactions[id] = kept
		one.chosen.erase(id)
	for id in chosen:
		if id in one.chosen: continue
		one.chosen[id] = true
		var after := _pick(way.after, [id, one.key, "after"])
		var is_later: bool = Rounds.chance_of([id, one.key, "later"]) < way.get("later", 0.0)
		if is_later: after += _pick(LATER, [id, one.key, "how much later"])
		_react(one.kind, one.key, id, one.since + after, one.find, is_later)

# Who of all of them reacts. It's everyone's turn in an order that's up to chance, until there are enough in their place: nobody has to
# know which of them were there first.
func _choose(one: Recent, people: Dictionary) -> Array[String]:
	var way: Dictionary = KINDS[one.kind]
	var order: Array[String] = []
	var chances: Dictionary[String, float] = {}
	for id: String in people:
		var chance := Rounds.chance_of([id, one.key])
		if chance >= way.share: continue
		chances[id] = chance
		order.append(id)
	order.sort_custom(func(a: String, b: String) -> bool: return chances[a] < chances[b])
	var everyone := PackedVector2Array()
	for id: String in people: everyone.append(_place(people[id]))
	var chosen: Array[String] = []
	var places := PackedVector2Array()
	for id in order:
		if chances[id] >= way.share * _nearness(way, people[id], one.find, one.spot): continue
		var at := _place(people[id])
		var others := _count(places, at, way.most)
		if others >= way.most or (others and _count(everyone, at, others * ONE_IN) < others * ONE_IN): continue
		chosen.append(id)
		places.append(at)
	return chosen

static func _place(one: Avatar) -> Vector2: return Vector2(one.at().x, one.at().z)

# How many of them are together with someone there, up to as many as matter
static func _count(places: PackedVector2Array, at: Vector2, most: int) -> int:
	var count := 0
	for place in places:
		if place.distance_squared_to(at) > TOGETHER * TOGETHER: continue
		count += 1
		if count == most: break
	return count

# From 1 right there to 0 where nobody notices it anymore
static func _nearness(way: Dictionary, one: Avatar, find: Callable, spot: Variant) -> float:
	if way.far == INF: return 1.0
	var at: Variant = spot if spot != null else find.call(one)
	if at == null: return 0.0
	return 1.0 - smoothstep(FADES_FROM, 1.0, Vector2(at.x, at.z).distance_to(_place(one)) / way.far)

func _look_up(kind: StringName, id: String, people: Dictionary, turn: int, begins: float) -> void:
	var key := "%s %d" % [kind, turn]
	var way: Dictionary = KINDS[kind]
	# Before looking for one, as most of the time there's no need to
	var chance := Rounds.chance_of([id, key])
	if chance >= way.share: return
	# In a crowd each of them looks less often
	var one: Avatar = people[id]
	var everyone := PackedVector2Array()
	for other: Avatar in people.values(): everyone.append(_place(other))
	var near := _count(everyone, _place(one), everyone.size())
	var share := minf(way.share, minf(LOOKING, LOOKING_MOST / near) * (LITTLE if "little" in way else 1.0) * way.every / ((way.lasts.x + way.lasts.y) / 2.0))
	if chance >= share: return
	var from: float = begins + Rounds.chance_of([id, key, "after"]) * (way.every - way.lasts.y)
	var sight: Sight = _shows[kind].call(one, from)
	if sight and chance < share * _nearness(way, one, sight.find, sight.at): _react(kind, key, id, from, sight.find, false)

# Whoever only looks because of the others doesn't do more than that
func _react(kind: StringName, key: String, id: String, from: float, find: Callable, is_later: bool) -> void:
	var way: Dictionary = KINDS[kind]
	var its := Reaction.new()
	its.kind = kind
	its.key = key
	its.weight = way.weight
	its.from = from
	its.until = from + _pick(way.lasts, [id, key, "lasts"])
	its.find = find
	its.is_little = "little" in way
	var is_usual := Rounds.chance_of([id, key, "usual"]) < IS_USUAL
	var left := Rounds.chance_of([id, kind, "way"] if is_usual else [id, key, "way"])
	for one_way: Array in way.ways:
		its.manner = one_way[1]
		its.feeling = one_way[2]
		left -= one_way[0]
		if left < 0.0: break
	if is_later:
		its.manner = &""
		its.feeling = &"curious"
	_reactions.get_or_add(id, []).append(its)

static func _pick(limits: Vector2, about: Array) -> float: return lerpf(limits.x, limits.y, Rounds.chance_of(about))
