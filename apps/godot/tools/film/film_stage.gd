extends Stage
# A camp for a film: everyone there is who the film wants, where it wants them, and they only do what it says (film.ts)

# Everyone's messages come from here
const FIRST := 1

var film: Dictionary
# Who walks right now, by their number: { from, to, at, seconds } on the camp's clock
var _walks := {}

func _init(its_film: Dictionary, about: Dictionary, look: Dictionary) -> void:
	film = its_film
	super(film.guests.size(), about, look)

static func id_of(i: int) -> String: return "other-%d" % (i + FIRST)

func _find_places() -> void: pass
func place_of(_i: int, _laps: float) -> Pose: return _pose(film.me)
func walks(_i: int) -> bool: return false

static func _pose(at: Dictionary) -> Pose:
	return Pose.at(Vector3(at.x, at.get("y", Here.land.floor_height(at.x, at.z)), at.z), at.get("yaw", 0.0))

func _welcome() -> Dictionary:
	var event := super()
	event.campTime.hour = film.sky.hour
	event.campWeather.merge({ picked = film.sky.weather, auroras = "always" if film.sky.get("aurora", false) else "never" }, true)
	event.campSeason.season = film.sky.season
	for at: String in film.get("tables", {}): event.tables[int(at)] = _table_of(film.tables[at])
	return event

# A table with a game on it, of which there's only where each piece went to, and from where if it had been on the board
func _table_of(about: Dictionary) -> Dictionary:
	var on := BoardMatch.new(about.game)
	var moves := []
	for spot: Variant in about.moves:
		var from: Variant = int(spot[0]) if spot is Array else null
		var to := int(spot[1] if spot is Array else spot)
		var found := on.options.filter(func(option: Dictionary) -> bool: return option.from == from and option.to == to)
		if not found: push_error("Nobody can play ", spot)
		else:
			moves.append(found[0])
			on.play(found[0])
	var seats: Array = about.seats.map(func(i: float) -> String: return id_of(int(i)))
	return TableRules.empty_table(about.game).merged({ seats = seats, moves = moves, until = CLOCK * 2 }, true)

func _make_other(i: int) -> Dictionary:
	var guest: Dictionary = film.guests[i]
	var one := _make_player(i + FIRST)
	one.look = look_of(guest.look)
	one.pose = _pose(guest).to_message()
	one.name = guest.get("name", one.name)
	for part: String in ["emote", "light"]: if guest.has(part): one[part] = guest[part]
	if guest.has("dance"): one.dance = { seed = guest.dance, since = CLOCK }
	return one

# "fox/Red fox" is one of the characters to start with
static func look_of(name: String) -> Dictionary:
	var parts := name.split("/")
	for one: Dictionary in Presets.ALL[parts[0]]: if one.name == parts[1]: return Looks.parse_saved_look(one.look)
	push_error("There's no ", name)
	return {}

func _tick() -> void:
	var moves := []
	for i: int in _walks.keys():
		var walk: Dictionary = _walks[i]
		var part := clampf((time() - walk.at) / 1000.0 / walk.seconds, 0.0, 1.0)
		var from := _pose(walk.from)
		var to := _pose(walk.to)
		var pose := Pose.at(from.place().lerp(to.place(), part), lerpf(from.yaw, to.yaw, part))
		pose.speed = 0.0 if part == 1.0 else Vector2(to.x - from.x, to.z - from.z).length() / walk.seconds
		moves.append([i + FIRST, pose])
		if part == 1.0: _walks.erase(i)
	if moves: hear(Protocol.read(MovePackets.pack_moves(time(), moves), false), ServerClock.here())

# What someone does at a moment of the film
func play(cue: Dictionary) -> void:
	var i := int(cue.who)
	if cue.has("to"):
		_walks[i] = cue.merged({ at = time() }, true)
		return
	var event: Dictionary = cue.event.duplicate(true)
	event.id = id_of(i)
	event.name = film.guests[i].get("name", "")
	for part: String in ["to", "other"]: if event.get(part) != null: event[part] = id_of(int(event[part]))
	if event.type == "emote": event.merge({ dance = null })
	if event.get("dance"): event.dance = { seed = event.dance, since = time() }
	if event.get("snack"):
		var snack: Dictionary = event.snack
		event.snack = { food = snack.food, since = time() - snack.age * 1000.0, taken = null if snack.isOver else time() }
	tell(event)
