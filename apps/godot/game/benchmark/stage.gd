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
# How long everyone takes to write a message if that's all they do, in seconds
const WRITES := 3.0
# After a pause, no more than this many turns are made up for
const MOST_LATE := 4
const EMOTES: Array[String] = ["wave", "cheer", "laugh", "love", "kiss", "gasp"]
const NAMES: Array[String] = ["Maple", "Biscuit", "Pebble", "Clover", "Mochi", "Ember", "Willow", "Pumpkin", "Hazel", "Noodle"]
const WORDS: Array[String] = [
	"Hi everyone!", "Who wants a marshmallow?", "Look at the lights over there", "I caught a really big fish today, you should have seen it", "brb",
	"Anyone up for a game at the table by the fire?", "haha",
]

static var _made := 0

# Whether everyone writes, throws snowballs and so on
var is_busy := false
# Whether all of them write, one after the other
var is_writing := false
# Whether nothing happens for now
var is_paused := false
var count := 0

var _about: Dictionary
var _look: Dictionary
var _you := ""
var _others: Array[Dictionary] = []
var _random := PawRandom.new(SEED)
var _is_closed := false
var _began := 0.0
var _due := 0.0
var _turn := 1
# How many messages there have been, and how much of the next one is written
var _written := 0.0
# What comes later: [on the camp's clock, what to do]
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

# Where someone stands around the fire, or is by now if they walk
static func place_of(i: int, laps: float) -> Pose:
	var away: float = RING.from + sqrt(i) * RING.each
	var turn: float = i * RING.turn + laps * TAU
	var at := Vector3(cos(turn) * away, 0, sin(turn) * away)
	at.y = Here.land.floor_height(at.x, at.z)
	# Along the circle, or towards the fire
	return Pose.at(at, atan2(-sin(turn), cos(turn)) if laps else atan2(-at.x, -at.z), TAU * away / LAP if laps else 0.0)

func _welcome() -> Dictionary:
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
	match DOES[i % DOES.size()]:
		&"sit": one.emote = "sit"
		&"dance":
			one.emote = "dance"
			one.dance = { seed = i, since = time() }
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
	for i in count: if DOES[i % DOES.size()] == &"walk": moves.append([i + 1, place_of(i + 1, laps)])
	if moves: hear(Protocol.read(MovePackets.pack_moves(time(), moves), false), ServerClock.here())
	if is_writing:
		var before := floori(_written)
		_written += count / WRITES / Protocol.SEND_RATE
		for i in range(before, floori(_written)): _chat(i)
	if is_busy: for i in count: _act(_others[i], i)

func _chat(i: int) -> void:
	var from := _others[i % count]
	tell({ type = "chat", id = from.id, name = from.name, text = WORDS[i % WORDS.size()] })

func _happens(what: StringName) -> bool: return _random.next() < OFTEN[what] / Protocol.SEND_RATE
func _pick(from: Array) -> Variant: return from[floori(_random.next() * from.size())]

func _act(one: Dictionary, i: int) -> void:
	if _happens(&"chat"): _chat(i)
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
	_later.append([time() + SnowballRules.SCOOP * 1000, func() -> void:
		one.snowball = false
		var above := func(whose: Dictionary) -> Vector3: return Vector3(whose.pose.x, whose.pose.y + SnowballRules.HIGH, whose.pose.z)
		var from: Vector3 = above.call(one)
		var velocity: Variant = SnowballRules.aim_at(from, above.call(other))
		if velocity == null: tell({ type = "snowball", id = one.id, on = false })
		else: tell({ type = "throw", id = one.id, from = Session.place_of(from), velocity = Session.place_of(velocity) })])
