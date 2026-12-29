class_name Awareness
extends RefCounted
# Lets everyone take notice of what others around them do: they look, and are happy or sorry along with them (awareness.ts), and of
# whatever else happens there, see `Happenings`

# Something that others look up for: the feeling, how hard it is to sit still then, from 0 to 1, how much it matters, from how far
# away it's noticed, in metres, and for how long it's interesting, in seconds
const SIGHTS := {
	# They caught something
	&"rare": [&"thrilled", 1.0, 9, 14.0, 4.2],
	&"fish": [&"delighted", 0.75, 8, 10.0, 3.4],
	&"boot": [&"amused", 0.3, 8, 10.0, 3.4],
	# Something is on their line
	&"tugs": [&"hopeful", 0.0, 5, 8.0, 6.0],
	&"missed": [&"sorry", 0.0, 5, 7.0, 2.4],
	# Their tail burns, they go under, or their food burns
	&"hurt": [&"worried", 0.0, 9, 9.0, 3.4],
	&"sinks": [&"worried", 0.0, 9, 16.0, 6.0],
	&"chars": [&"worried", 0.0, 4, 5.0, 2.6],
	# A snowball got them
	&"pelted": [&"amused", 0.25, 6, 10.0, 2.2],
	&"cries": [&"sorry", 0.0, 6, 7.0, 4.0],
	&"waves": [&"glad", 0.0, 5, 10.0, 2.6],
	&"cheers": [&"glad", 0.5, 4, 8.0, 2.6],
	&"laughs": [&"amused", 0.0, 4, 7.0, 2.6],
	&"loves": [&"glad", 0.0, 3, 6.0, 2.4],
	&"dances": [&"glad", 0.0, 2, 8.0, 3.6],
	&"talks": [&"curious", 0.0, 3, 7.0, 5.0],
	# They throw a snowball
	&"throws": [&"curious", 0.0, 4, 9.0, 1.6],
	# They come close
	&"comes": [&"glad", 0.0, 1, CLOSE, 1.8],
}
const FEELING := 0
const JOY := 1
const WEIGHT := 2
const FAR := 3
const LASTS := 4
const EMOTES := {
	&"wave": &"waves", &"cheer": &"cheers", &"laugh": &"laughs", &"cry": &"cries", &"kiss": &"loves", &"love": &"loves",
	&"hug": &"loves", &"dance": &"dances",
}
# What goes on for longer is worth another look after a while, in seconds
const AGAIN := Vector2(9, 20)
# Nobody notices right away, or at the same time as the others, in seconds
const DELAY := Vector2(0.08, 0.45)
# How much sooner or later than usual someone has seen enough
const ENOUGH := Vector2(0.85, 1.15)
# Whoever was this far away is greeted again, in metres
const GONE := 9.0
# Someone this close can't be missed
const CLOSE := 3.0
# What's this much higher or lower is out of sight, in metres
const LEVEL := 3.5
# How long two of them look at each other after one gave something to the other, in seconds
const THANKS := 1.5
# Little things that not everyone cares for, how many do, and for how long they stay with that, in seconds
const LITTLE: Array[StringName] = [&"waves", &"cheers", &"laughs", &"loves", &"dances", &"talks", &"throws", &"comes"]
const CARES := 0.75
const CARES_FOR := 12.0
# How many of those who watch a dance bob along
const BOBS := 0.35
# Of so many of them someone keeps in mind how long they look at their dances
const DANCERS := 64
# Whoever goes faster than this, in m/s, has no time for what happens around them
const STILL := 0.1

# How often they look around, in seconds, not all of them in the same frame. What they look at already is followed all the time.
const LOOKS := 0.2

# What one of them has on their mind
class Mind:
	# How far ahead of the clock it is with looking around, as a share of `LOOKS`, and how often it did by now
	var ahead := 0.0
	var looked := -1
	# What `Avatar.changes` was when they last thought of anything, and when that was
	var changes := -1
	var thought := 0.0
	# What they look at, and for how much longer. It only starts once they noticed.
	var key := ""
	var sight := &""
	var who := ""
	var delay := 0.0
	var left := 0.0
	var time := 0.0
	# What they have seen enough of, and until when
	var bored: Dictionary[String, float] = {}
	# Who is close already
	var met: Dictionary[String, bool] = {}
	# See `_dance_times`
	var dances: Dictionary[String, Vector2] = {}
	# For how long there has been something between them and one other
	var between := &""
	var between_time := 0.0
	# What happened around them, and the number of that
	var happening: Happenings.Reaction
	# Which time it is that the one they look at does that, the number for it, and whether they bob along if it's a dance
	var which := -1
	var watched := ""
	var watches := ""
	var bobs := false
	var about := ""
	var notice := Notice.new()

var _time := 0.0
# The server's clock, in seconds: what goes on for long is looked at now and then by that, at the same times on every screen
var _now := 0.0
var _looked := 0.0
var _minds: Dictionary[String, Mind] = {}
# What there is to see about everyone, and how many things that were by now
var _sights: Dictionary[String, StringName] = {}
var _counts: Dictionary[String, int] = {}
# Everyone in the same order, to go through quickly: who they are, what `Avatar.changes` was when they were last looked at, where they
# are, and what there is to see about them
var _avatars: Array = []
var _ids: Array[String] = []
var _changes := PackedInt64Array()
var _places := PackedVector2Array()
var _heights := PackedFloat32Array()
# From how far away there's something to notice about them, in metres, how much that matters, which is 0 for nothing, and whether they
# stand
var _reaches := PackedFloat32Array()
var _weights := PackedInt32Array()
var _stands := PackedByteArray()
# Which of them it is by their id
var _which: Dictionary[String, int] = {}
var _seen: Array[StringName] = []
var _offers: Array[Dictionary] = []
var happenings := Happenings.new()

# Someone offers another what's on their stick, for so many seconds
func offer(from: String, to: String, seconds: float) -> void:
	_offers = _offers.filter(func(one: Dictionary) -> bool: return one.from != from)
	_offers.append({ from = from, to = to, since = _time, until = _time + seconds })

# How it goes for this one depends on who and what it is about, so it's the same on every screen
static func _pick(limits: Vector2, about: Array) -> float: return lerpf(limits.x, limits.y, Rounds.chance_of(about))

# What there is to see about someone, or nothing
static func sight_of(one: Avatar) -> StringName:
	var animal := one.animal
	if animal.is_burning(): return &"hurt"
	if animal.sinking() > 0: return &"sinks"
	if animal.snow.is_on(): return &"pelted"
	var angler := one.angler
	match angler.phase:
		&"carry": if angler.caught and angler.time < Angler.PROUD:
			if angler.caught.kind == "boot": return &"boot"
			return &"rare" if Fish.CATCH_INFO[angler.caught.kind].get("rare", false) else &"fish"
		&"bite", &"pull": return &"tugs"
		&"reel": return &"tugs" if angler.caught else &"missed"
	if one.thrower.phase == &"throw": return &"throws"
	if one.skewer.phase == &"roast" and one.skewer.stage == &"burning": return &"chars"
	if animal.emote in EMOTES: return EMOTES[animal.emote]
	return &"talks" if animal.is_talking() else &""

# Whether someone has an eye for others right now
static func _is_open(one: Avatar) -> bool:
	var emote := one.animal.emote
	if emote == &"sleep" or (emote and emote != &"sit" and not Animal.is_lying(emote)): return false
	if one.animal.sinking() > 0 or one.animal.is_burning() or one.animal.is_typing: return false
	if one.skewer.phase == &"eat" and one.skewer.time < Skewer.DONE: return false
	return one.angler.phase in [&"", &"wait", &"carry"]

static func _head(one: Avatar) -> Vector3: return one.animal.head_place().origin

# For how long someone has been looking at a dance this time, in seconds, which may be longer than they do
func _into_dance(id: String, who: String, dance: Choreography) -> float:
	var times := _dance_times(id, who)
	return fposmod(_now - dance.since / 1000.0, times.x + times.y)

# For how long someone looks at the dances of another one, and for how long they don't after that. It's always the same for the two.
func _dance_times(id: String, who: String) -> Vector2:
	var known := _minds[id].dances
	if known.has(who): return known[who]
	if known.size() >= DANCERS: known.clear()
	known[who] = Vector2(_long(id, who, &"dances"), _pick(AGAIN, [id, who, &"dances"]))
	return known[who]

# For how long they look at it, with what it takes to notice
static func _long(id: String, who: String, sight: StringName) -> float:
	return _pick(DELAY, [id, who, sight]) + SIGHTS[sight][LASTS] * _pick(ENOUGH, [id, who, sight, "lasts"])

# `now` is the server's clock in ms, and `people` are all avatars by id. `boards.call(id)` is where those who play look, while nothing else happens, or null.
func update(seconds: float, now: float, people: Dictionary, boards: Callable) -> void:
	_time += seconds
	_now = now / 1000.0
	if _sights.size() > people.size() or not people.has_all(_ids): _forget_gone(people)
	if _offers: _offers = _offers.filter(func(one: Dictionary) -> bool: return _time < one.until and people.has(one.from) and people[one.from].skewer.phase == &"hold")
	var avatars := people.values()
	# The player's own only has an id once they are at a camp
	if avatars != _avatars or people.keys() != _ids: _get_to_know(people, avatars, seconds)
	# Most of them only stand around. Nothing about whoever didn't move is different, and they only look somewhere else when they
	# move the next time.
	var moved: Array[int] = []
	for i in _avatars.size():
		var one: Avatar = _avatars[i]
		var changes := one.changes
		if changes == _changes[i]: continue
		_changes[i] = changes
		moved.append(i)
		var id := _ids[i]
		var sight := sight_of(one)
		if not id in _sights: _counts[id] = 0
		elif _sights[id] != sight: _counts[id] += 1
		_sights[id] = sight
		var at := one.at()
		_places[i] = Vector2(at.x, at.z)
		_heights[i] = at.y
		_seen[i] = sight
		_reaches[i] = SIGHTS[sight][FAR] if sight else CLOSE
		_weights[i] = SIGHTS[sight][WEIGHT] if sight else 0
		_stands[i] = int(not one.pose.speed)
	_looked += seconds
	if _looked >= LOOKS:
		_looked = 0.0
		happenings.update(_now, people)
	for i in moved:
		var id := _ids[i]
		var one: Avatar = _avatars[i]
		var mind := _minds[id]
		if mind.changes == _changes[i]: continue
		mind.changes = _changes[i]
		one.animal.notice = null if (one is RemoteAvatar and one.is_away) or one.pose.dozes else _think(id, one, people, _time - mind.thought, boards)
		mind.thought = _time

# Someone came or went: everyone is looked at again
func _get_to_know(people: Dictionary, avatars: Array, seconds: float) -> void:
	_avatars = avatars
	_ids.assign(people.keys())
	_changes.resize(_ids.size())
	_changes.fill(-1)
	_places.resize(_ids.size())
	_heights.resize(_ids.size())
	_reaches.resize(_ids.size())
	_weights.resize(_ids.size())
	_stands.resize(_ids.size())
	_which.clear()
	for i in _ids.size(): _which[_ids[i]] = i
	_seen.resize(_ids.size())
	for id in _ids:
		if id in _minds: continue
		var mind := Mind.new()
		mind.ahead = Rounds.chance_of([id, "looks"])
		mind.thought = _time - seconds
		_minds[id] = mind

func _forget_gone(people: Dictionary) -> void:
	for id: String in _sights.keys():
		if people.has(id): continue
		_minds.erase(id)
		_sights.erase(id)
		_counts.erase(id)
		happenings.forget(id)

func _think(id: String, one: Avatar, people: Dictionary, seconds: float, boards: Callable) -> Notice:
	var mind := _minds[id]
	if _find_between(id, one, people, mind.notice):
		if mind.between != mind.notice.feeling:
			mind.between = mind.notice.feeling
			mind.between_time = 0.0
		mind.between_time += seconds
		return _with(mind.notice, mind.between_time)
	mind.between = &""
	if not _is_open(one):
		mind.key = ""
		happenings.drop(id, _now)
		return null
	var turn := floori(_now / LOOKS + mind.ahead)
	if turn != mind.looked:
		mind.looked = turn
		_look_around(id, one, people, mind)
	var watches := _watch(id, one, mind, people, seconds)
	# Whoever plays looks at the board
	var board: Variant = boards.call(id)
	var is_busy := board != null or one.skewer.phase or one.angler.phase or one.thrower.phase
	if _find_happening(id, one, mind, SIGHTS[mind.sight][WEIGHT] if watches else 0, is_busy) or watches: return mind.notice
	return _with(_note(mind.notice, &"curious", board), _now) if board != null else null

# What happens around someone, if it matters at least that much
func _find_happening(id: String, one: Avatar, mind: Mind, weight: int, is_busy: bool) -> bool:
	if not one.pose.grounded or one.pose.speed > STILL:
		happenings.drop(id, _now)
		return false
	var its := happenings.of(id, _now)
	if not its or its.weight < weight or (its.is_little and is_busy): return false
	var at: Variant = its.find.call(one)
	if at == null: return false
	if mind.happening != its:
		mind.happening = its
		mind.about = str(Rounds.seed_of([its.key]))
	_with(_note(mind.notice, its.feeling, at), _now - its.from, mind.about)
	mind.notice.manner = its.manner
	mind.notice.lasts = its.until - its.from
	return true

static func _note(notice: Notice, feeling: StringName, at: Vector3, joy := 0.0) -> Notice:
	notice.feeling = feeling
	notice.at = at
	notice.joy = joy
	notice.manner = &""
	notice.lasts = 0.0
	return notice

static func _with(notice: Notice, time: float, about := "0") -> Notice:
	notice.time = time
	notice.about = about
	return notice

# What there is between someone and who they share their food with
func _find_between(id: String, one: Avatar, people: Dictionary, notice: Notice) -> bool:
	var skewer := one.skewer
	var other: Avatar = null
	if skewer.bond: for person: Avatar in people.values(): if person.skewer == skewer.bond: other = person
	if other and skewer.bond_gave:
		var theirs := other.skewer
		var is_theirs: bool = theirs.bond == skewer
		if skewer.phase == &"give" or (not skewer.phase and is_theirs and theirs.phase == &"hold" and theirs.time < THANKS):
			_note(notice, &"glad", _head(other))
			return true
		# Do they like it?
		if not skewer.phase and is_theirs and theirs.phase == &"eat":
			if theirs.time < Skewer.DONE: _note(notice, &"hopeful", _head(other))
			elif theirs.stage == &"golden": _note(notice, &"delighted", _head(other), 0.5)
			else: _note(notice, &"glad" if theirs.stage == &"warm" else &"sorry", _head(other))
			return true
	elif other:
		if skewer.phase == &"get": _note(notice, &"hungry", other.skewer.at)
		elif skewer.phase == &"hold" and skewer.time < THANKS: _note(notice, &"delighted", _head(other), 0.6)
		elif skewer.phase == &"eat" and skewer.time > Skewer.DONE: _note(notice, &"glad", _head(other))
		else: other = null
		if other: return true
	for one_offer in _offers:
		var giver: Avatar = people.get(one_offer.from)
		var taker: Avatar = people.get(one_offer.to)
		if not giver or not taker: continue
		if one_offer.to == id and not skewer.phase:
			_note(notice, &"hungry", giver.skewer.at, 0.4)
			return true
		if one_offer.from == id and _time - one_offer.since < THANKS * 2:
			_note(notice, &"glad", _head(taker))
			return true
	return false

# Finds what matters most, and starts to look there if that's something else than now
func _look_around(id: String, one: Avatar, people: Dictionary, mind: Mind) -> void:
	var here := one.at()
	var now: int = SIGHTS[mind.sight][WEIGHT] if mind.key else 0
	var most := float(now)
	var best_key := ""
	var best := &""
	var best_who := ""
	var from := Vector2(here.x, here.z)
	if mind.met: _forget_far(mind, from)
	for i in _places.size():
		var away := _places[i].distance_to(from)
		# That's most of them
		if away > _reaches[i]: continue
		var is_close := away < CLOSE
		if absf(_heights[i] - here.y) > LEVEL: continue
		var who := _ids[i]
		if who == id: continue
		# Whoever sits there already doesn't have to be greeted
		if is_close and _stands[i]: mind.met[who] = true
		var weight := _weights[i]
		if not weight:
			if not is_close or who in mind.met: continue
			weight = SIGHTS[&"comes"][WEIGHT]
		if mind.key and weight <= now: continue
		# Of two that matter as much, the one that's closer
		var matters := weight + 0.9 * (1 - away / _reaches[i])
		if matters <= most: continue
		var sight := _seen[i] if _seen[i] else &"comes"
		var key := who + " comes" if sight == &"comes" else "%s %d" % [who, _counts[who]]
		if key == mind.key or mind.bored.get(key, 0.0) > _time: continue
		if sight == &"dances" and _into_dance(id, who, (people[who] as Avatar).animal.dance()) >= _dance_times(id, who).x: continue
		# Not worth it for some, this time
		if sight in LITTLE and Rounds.chance_of([id, who, sight, floori(_now / CARES_FOR)]) >= CARES:
			mind.bored[key] = _time + CARES_FOR - fposmod(_now, CARES_FOR)
			continue
		most = matters
		best_key = key
		best = sight
		best_who = who
	if not best: return
	# Whoever looks there already sees at once what comes next
	mind.delay = 0.0 if mind.key and mind.who == best_who else _pick(DELAY, [id, best_who, best])
	mind.left = SIGHTS[best][LASTS] * _pick(ENOUGH, [id, best_who, best, "lasts"])
	mind.time = 0.0
	if best == &"dances":
		# Whoever came later sees the rest of it
		var into := _into_dance(id, best_who, (people[best_who] as Avatar).animal.dance())
		mind.delay = maxf(0.0, _pick(DELAY, [id, best_who, best]) - into)
		mind.time = maxf(0.0, into - _pick(DELAY, [id, best_who, best]))
		mind.left -= mind.time
	mind.key = best_key
	mind.sight = best
	mind.who = best_who

# Whoever went away is greeted again when they come back
func _forget_far(mind: Mind, from: Vector2) -> void:
	for who: String in mind.met.keys():
		var i: int = _which.get(who, -1)
		if i >= 0 and _places[i].distance_squared_to(from) > GONE * GONE: mind.met.erase(who)

func _watch(id: String, one: Avatar, mind: Mind, people: Dictionary, seconds: float) -> bool:
	if not mind.key: return false
	var other: Avatar = people.get(mind.who)
	if not other:
		mind.key = ""
		return false
	mind.delay -= seconds
	if mind.delay > 0: return false
	mind.time += seconds
	mind.left -= seconds
	if mind.left <= 0:
		for key: String in mind.bored.keys(): if mind.bored[key] < _time: mind.bored.erase(key)
		if mind.sight != &"dances": mind.bored[mind.key] = _time + _pick(AGAIN, [id, mind.who, mind.sight])
		mind.met[mind.who] = true
		mind.key = ""
		return false
	var angler := other.angler
	# The fish on the line, where it's pulling, or whoever it is
	var at := _head(other)
	if angler.carried: at = angler.carried.global_position
	elif angler.phase == &"bite": at = angler.spot
	# Dances have a number that everyone knows, also those who came later
	var dance := other.animal.dance()
	var which := dance.seed_ if dance else other.animal.count
	if mind.which != which or mind.watched != mind.who:
		mind.which = which
		mind.watched = mind.who
		mind.watches = str(Rounds.seed_of([mind.who, which]))
		mind.bobs = Rounds.chance_of([id, mind.who, which, "bobs"]) < BOBS
	_with(_note(mind.notice, SIGHTS[mind.sight][FEELING], at, SIGHTS[mind.sight][JOY]), mind.time, mind.watches)
	if dance and one.pose.speed <= STILL and mind.bobs:
		mind.notice.manner = &"bobs"
		mind.notice.lasts = mind.time + mind.left
	return true
