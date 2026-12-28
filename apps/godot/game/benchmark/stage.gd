class_name Stage
extends Connection
# Acts like the server and everyone at a camp, without either, for the benchmark to have the same to do each time
# (benchmark/stage.ts). A session that has this for a connection doesn't know the difference.

# Makes the same players do the same things every time
const SEED := 7
# What the camp's clock begins with, in ms, and what the calendar says
const CLOCK := 1000000.0
const TODAY := "2026-08-15T12:00:00"
# How far from the fire the first ones are, in metres, how much further the others, and how far they are turned from each other
const RING := { from = 3.0, each = 1.0, turn = 2.4 }
# How far the ropes of a tent reach, and how much room someone needs, in metres. How many spots are tried for everyone, and in how
# many places it looks whether a circle is free.
const ROPES := 3.4
const ELBOWS := 0.45
const TRIES := 6
const LAP_STEPS := 90
# How long someone takes to walk around the fire, in seconds
const LAP := 60.0
# How many different things they do: every third of them walks
const DOES: Array[StringName] = [&"walk", &"sit", &"dance", &"walk", &"stand", &"cook"]
# One of so many has a light
const LIT := 5
# How often everyone hears how good the others' connections are, in seconds, and how long those take at most, in ms
const PINGS_EVERY := 3
const PINGS_MOST := 300.0
# How often something happens in a busy camp, for every player and second
const OFTEN: Dictionary[StringName, float] = { &"chat": 0.04, &"emote": 0.08, &"snowball": 0.06, &"light": 0.03, &"floatie": 0.01 }
# How long everyone takes from one message to the next if that's all they do, and how much of that they are seen to write, in seconds
const WRITES := 3.0
const TYPES := 2.0
# How often someone leaves for someone else to come, or puts on something else, one after the other, in seconds
const TURNS_OVER := 0.3
# After a pause, no more than this many turns are made up for
const MOST_LATE := 4
const EMOTES: Array[String] = ["wave", "cheer", "laugh", "love", "kiss", "gasp"]
const NAMES: Array[String] = ["Maple", "Biscuit", "Pebble", "Clover", "Mochi", "Ember", "Willow", "Pumpkin", "Hazel", "Noodle"]
const WORDS: Array[String] = [
	"Hi everyone!", "Who wants a marshmallow?", "Look at the lights over there", "I caught a really big fish today, you should have seen it", "brb",
	"Anyone up for a game at the table by the fire?", "haha",
]

static var _made := 0
static var _tents_of: Land
static var _all_tents: Array[Prop] = []

# Whether everyone writes, throws snowballs and so on
var is_busy := false
# Whether all of them write, one after the other
var is_writing := false
# Whether they come and go, and change their clothes
var is_turning_over := false
# What all of them do instead of everything in DOES: "dance", each their own one, "dance along", all the same at the same time, or
# "swim", half of them around and the others in one place
var doing := &""
# How often they do what they do in a busy camp
var often := OFTEN
# What they are around
var middle := Point.new()
# Whether nothing happens for now
var is_paused := false
var count := 0

# Where they stand, how far from the middle those walk who do, with nothing in the way, and which of them has which of those
var _places: Array[Point] = []
var _laps: Array[float] = []

var _about: Dictionary
var _look: Dictionary
var _you := ""
var _others: Array[Dictionary] = []
var _random := PawRandom.new(SEED)
var _is_closed := false
var _began := 0.0
var _due := 0.0
var _turn := 1
# How many messages there have been, and how much of the next one is written, and the same for those that someone began to write
var _written := 0.0
var _begun := 0.0
# How many came, went or changed, and how much of the time until the next one is over
var _turned := 0.0
# What comes later, the first one first: [on the camp's clock, what to do]
var _later: Array[Array] = []

# How many others are at the camp, what it's like there, and what the player looks like. Its island has to be there already.
func _init(its_count: int, about: Dictionary, look: Dictionary) -> void:
	count = its_count
	_about = about
	_look = look
	_made += 1
	# Someone new each time, as after the game was closed
	_you = "you-%d" % _made
	super(Callable(), "")

func open() -> void: pass
func close() -> void: _is_closed = true
func is_open() -> bool: return not _is_closed
func ping() -> void: pass
# Whatever the player does stays between them and the game
func send(_event: Dictionary) -> void: pass

func time() -> float: return CLOCK + ServerClock.here() - _began

func step() -> void:
	if _is_closed or is_paused: return
	var now := ServerClock.here()
	if not was_welcomed:
		_began = now
		_due = now + RemoteMotion.INTERVAL
		tell(_welcome())
		return
	_due = maxf(_due, now - MOST_LATE * RemoteMotion.INTERVAL)
	while now >= _due and not _is_closed:
		_due += RemoteMotion.INTERVAL
		_tick()
	while _later and _later[0][0] <= time(): _later.pop_front()[1].call()

# Written and read again, as if it came from there
func tell(event: Dictionary) -> void: hear(Protocol.read(JSON.stringify(event).to_utf8_buffer(), true), ServerClock.here())

# Puts the player somewhere, or has them fly
func put(pose: Pose) -> void: tell({ type = "correct", pose = pose.to_message() })
func fly(on: bool) -> void: tell({ type = "ghost", hidden = false, flying = on })

func does(i: int) -> StringName: return doing if doing else DOES[i % DOES.size()]
func walks(i: int) -> bool: return i % 2 == 0 if doing == &"swim" else does(i) == &"walk"

# Where someone stands around the middle, or is by now if they walk
func place_of(i: int, laps: float) -> Pose:
	var away: float = RING.from + sqrt(i) * RING.each
	var turn: float = i * RING.turn + laps * TAU
	var is_walking := i > 0 and walks(i - 1)
	if is_walking and _laps: away = _laps[i % _laps.size()]
	var at := Vector3(middle.x + cos(turn) * away, 0, middle.z + sin(turn) * away)
	if i < _places.size() and not is_walking: at = Vector3(_places[i].x, 0, _places[i].z)
	at.y = Here.land.floor_height(at.x, at.z)
	if doing == &"swim": at.y = maxf(at.y, -Movement.FLOAT_DEPTH)
	# Along the circle, or towards the middle
	return Pose.at(at, atan2(-sin(turn), cos(turn)) if laps else atan2(middle.x - at.x, middle.z - at.z), TAU * away / LAP if laps else 0.0)

# Finds a place for everyone where nothing else is, further and further out, and circles to walk on
func _find_places() -> void:
	_places.clear()
	_laps.clear()
	if doing == &"swim": return
	var i := 0
	while _places.size() <= count and i < (count + 1) * TRIES:
		var away: float = RING.from + sqrt(i) * RING.each
		var spot := Point.new(middle.x + cos(i * RING.turn) * away, middle.z + sin(i * RING.turn) * away)
		if has_room(spot): _places.append(spot)
		i += 1
	var end: float = RING.from + sqrt(count) * RING.each
	var away: float = RING.from
	while away <= end:
		if range(LAP_STEPS).all(func(k: int) -> bool: return has_room(middle.beside(k * TAU / LAP_STEPS, away))): _laps.append(away)
		away += RING.each / 2

# Whether someone can stand there, out of everything's way: also of the ropes of a tent
static func has_room(spot: Point) -> bool:
	var land := Here.land
	if land.is_blocked(spot.x, spot.z): return false
	for prop in land.near(spot.x, spot.z): if prop.kind != &"rail" and prop.distance_to(spot) < prop.radius + ELBOWS: return false
	return _tents(land).all(func(tent: Prop) -> bool: return tent.distance_to(spot) > ROPES + ELBOWS)

static func _tents(land: Land) -> Array[Prop]:
	if _tents_of != land:
		_tents_of = land
		_all_tents = land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"tent")
	return _all_tents

func _welcome() -> Dictionary:
	_find_places()
	var land := Here.land
	_others.clear()
	for i in count: _others.append(_make_other(i))
	var here := Pose.at(Vector3(land.spawn.x, land.floor_height(land.spawn.x, land.spawn.z), land.spawn.z), land.heading)
	var you := _make_player(0).merged({ id = _you, name = "You", look = _look, pose = here.to_message() }, true)
	var sky := CampSky.open_sky(time(), Time.get_unix_time_from_datetime_string(TODAY) * 1000.0, PawRandom.new(SEED).next)
	var tables := land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"table")
	return {
		type = "welcome", time = time(), you = _you, players = [you] + _others, about = _about, mayChange = false,
		campTime = sky.time.merged({ moves = false }, true), campWeather = sky.weather.merged({ picked = "clear", auroras = "never" }, true),
		campSeason = sky.season.merged({ moves = false }, true), lit = range(land.fires.size()),
		tables = tables.map(func(table: Prop) -> Dictionary: return TableRules.empty_table(TableRules.first_game(table.shape))),
	}

func _make_player(number: int) -> Dictionary:
	return {
		id = "other-%d" % number, number = number, name = "%s %d" % [NAMES[number % NAMES.size()], number], isOwner = false, role = null, look = _look,
		pose = place_of(number, 0).to_message(), emote = null, dance = null, floatie = false, light = false, fishing = null, carries = null, snack = null,
		snowball = false,
	}

func _make_other(i: int) -> Dictionary:
	var one := _make_player(i + 1)
	one.look = Looks.random_look(_random.next)
	match does(i):
		&"swim": one.floatie = true
		&"sit": one.emote = "sit"
		&"dance", &"dance along":
			one.emote = "dance"
			one.dance = { seed = i if does(i) == &"dance" else SEED, since = CLOCK }
		&"cook": one.snack = { food = Cooking.FOODS[i % Cooking.FOODS.size()], since = time() - i * 100.0, taken = null }
	one.light = i % LIT == 0
	return one

# What the server sends all the time
func _tick() -> void:
	if _turn % (PINGS_EVERY * Protocol.SEND_RATE) == 0:
		var pings := { _you: _random.between(0, PINGS_MOST) }
		for one in _others: pings[one.id] = _random.between(0, PINGS_MOST)
		tell({ type = "pings", pings = pings })
	_turn += 1
	var laps := (ServerClock.here() - _began) / 1000 / LAP
	var moves := []
	for i in count: if walks(i): moves.append([i + 1, place_of(i + 1, laps)])
	if moves: hear(Protocol.read(MovePackets.pack_moves(time(), moves), false), ServerClock.here())
	if is_writing:
		var each := count / WRITES / Protocol.SEND_RATE
		var before := floori(_begun)
		_begun += each
		for i in range(before, floori(_begun)): _type(i)
		if _begun > count * TYPES / WRITES:
			before = floori(_written)
			_written += each
			for i in range(before, floori(_written)): _chat(i)
	if is_turning_over:
		var before := floori(_turned)
		_turned += 1 / TURNS_OVER / Protocol.SEND_RATE
		for i in range(before, floori(_turned)): _turn_over(i)
	if is_busy: for i in count: _act(_others[i], i)

func _type(i: int) -> void: tell({ type = "typing", id = _others[i % count].id, on = true })

# They are done writing by then, which the server says first
func _chat(i: int) -> void:
	var from := _others[i % count]
	tell({ type = "typing", id = from.id, on = false })
	tell({ type = "chat", id = from.id, name = from.name, text = WORDS[i % WORDS.size()] })

# Someone puts on something else, or leaves, for someone else to come to the same place
func _turn_over(turn: int) -> void:
	var i := turn * 7 % count
	var one := _others[i]
	if turn % 2:
		one.look = Looks.random_look(_random.next)
		tell({ type = "look", id = one.id, look = one.look })
		return
	tell({ type = "left", id = one.id })
	_others[i] = _make_other(i).merged({ id = "other-%d-%d" % [i + 1, turn] }, true)
	tell({ type = "joined", player = _others[i] })

# Does something in so many seconds
func _in(seconds: float, what: Callable) -> void:
	var at := time() + seconds * 1000
	var place := _later.size()
	while place > 0 and _later[place - 1][0] > at: place -= 1
	_later.insert(place, [at, what])

func _happens(what: StringName) -> bool: return _random.next() < often[what] / Protocol.SEND_RATE
func _pick(from: Array) -> Variant: return from[floori(_random.next() * from.size())]

func _act(one: Dictionary, i: int) -> void:
	if _happens(&"chat"):
		_type(i)
		_in(TYPES, _chat.bind(i))
	if _happens(&"emote") and not one.emote: tell({ type = "emote", id = one.id, emote = _pick(EMOTES), dance = null })
	for what: String in ["light", "floatie"]:
		if not _happens(StringName(what)): continue
		one[what] = not one[what]
		tell({ type = what, id = one.id, on = one[what] })
	if _happens(&"snowball") and not one.snack: _throw(one, _pick(_others))

func _throw(one: Dictionary, other: Dictionary) -> void:
	if other == one or one.snowball: return
	one.snowball = true
	tell({ type = "snowball", id = one.id, on = true })
	_in(SnowballRules.SCOOP, func() -> void:
		one.snowball = false
		var above := func(whose: Dictionary) -> Vector3: return Vector3(whose.pose.x, whose.pose.y + SnowballRules.HIGH, whose.pose.z)
		var from: Vector3 = above.call(one)
		var velocity: Variant = SnowballRules.aim_at(from, above.call(other))
		if velocity == null: tell({ type = "snowball", id = one.id, on = false })
		else: tell({ type = "throw", id = one.id, from = Session.place_of(from), velocity = Session.place_of(velocity) }))
