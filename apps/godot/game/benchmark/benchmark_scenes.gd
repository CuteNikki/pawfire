class_name BenchmarkScenes
# Everything a player goes through, or could, in the order of how much there is to it (benchmark/scenes.ts)

# How fast the camera turns, for all there is around the player to be seen, in radians a second
const TURNS := 0.5
# Runs along a way, always to the first spot that's further ahead than this, in metres
const AHEAD := 3.0
# How high and in how wide a circle someone flies, in metres, and how long one takes, in seconds
const FLIGHT := { high = 22.0, wide = 45.0, lap = 24.0 }
const FLIGHT_PITCH := 0.45
const FLIGHT_ASIDE := 0.6
# How often something else is picked, in seconds
const SEASON_EVERY := 0.8
const PAGE_EVERY := 0.5
const CROWDS: Array[int] = [10, 30, 60, 99]
const SOME := 30
const MANY := 60
# Everyone there can be at a camp
const FULL := 99
const FEW := 10
# How far beyond the end of the longest dock everyone swims, and how far from the middle of the flowers someone stands, in metres
const SWIM_OUT := 16.0
const FLOWERS_AWAY := 5.0
# How often everyone throws a snowball, for every second
const FIGHTS := 0.35
# Where the camera looks for what's up in the sky
const LOOKS_UP := 0.02
# How far from the fire the player is, in metres, for a crowd around it to be in the picture
const CROWD_AWAY := 8.0
const CHRISTMAS := { &"time": &"night", &"season": &"christmas", &"aurora": &"on" }
const TABS: Array[String] = ["Graphics", "View", "Audio", "Controls"]
# Those that don't ask the server for anything
const PAGES: Array[StringName] = [&"list", &"character", &"catches", &"map"]
const FIRST := "Camp by day"
# The first scene comes once more at the end, by the same name with this after it
const AGAIN := ", once more"

static func _turn(actor: BenchmarkActor, _since: float, seconds: float) -> void: actor.turn(seconds * TURNS)
static func _at_fire(actor: BenchmarkActor) -> void: actor.put_at(actor.fire())

# In this order, as what's bound to it comes last
static func _with(actor: BenchmarkActor, count: int, more := {}) -> void:
	await actor.arrive(count, {}, more)
	actor.put_at(actor.fire(), CROWD_AWAY)

# Calls something as often as that, and with a number that goes up
static func _every(seconds: float, run: Callable) -> Callable:
	var last := [-1]
	return func(actor: BenchmarkActor, since: float, _seconds: float) -> void:
		var time := floori(since / seconds)
		if time != last[0]: run.call(actor, time)
		last[0] = time

static func _around(name: String, sky := {}, more := {}) -> BenchmarkScene: return BenchmarkScene.new(name, { sky = sky, begin = _at_fire, go = _turn }.merged(more, true))

static func first(name := FIRST) -> BenchmarkScene: return _around(name)

static func all() -> Array[BenchmarkScene]:
	var scenes: Array[BenchmarkScene] = [
		first(),
		_around("Camp at night with a lantern", { &"time": &"night" }, {
			begin = func(actor: BenchmarkActor) -> void:
				_at_fire(actor)
				actor.world.set_light(true),
			end = func(actor: BenchmarkActor) -> void: actor.world.set_light(false),
		}),
		_around("In the woods in fall", { &"time": &"evening", &"season": &"fall" }, { begin = func(actor: BenchmarkActor) -> void: actor.put(actor.woods) }),
		_around("Flowers and butterflies in spring", { &"season": &"spring" }, { begin = func(actor: BenchmarkActor) -> void: actor.put_at(actor.spot(&"flowers"), FLOWERS_AWAY) }),
		BenchmarkScene.new("Sunset at the sea", { sky = { &"time": &"sunset" }, begin = _on_dock }),
		_around("Thunderstorm", { &"weather": &"storm", &"season": &"spring" }),
		_around("Blizzard", { &"weather": &"blizzard", &"season": &"winter" }),
		_around("Christmas with northern lights", CHRISTMAS),
		_around("Halloween at night", { &"time": &"night", &"season": &"halloween", &"weather": &"fog" }),
		_around("New Year with fireworks", { &"time": &"night", &"season": &"newyear" }, {
			begin = func(actor: BenchmarkActor) -> void:
				_at_fire(actor)
				actor.look(actor.world.orbit.yaw + PI, LOOKS_UP),
		}),
		_around("One season after the other", {}, {
			settles = 0.0, lasts = Settings.SEASONS.size() * SEASON_EVERY,
			go = _every(SEASON_EVERY, func(actor: BenchmarkActor, time: int) -> void: actor.change({ &"season": Settings.SEASONS[time % Settings.SEASONS.size()] })),
		}),
		BenchmarkScene.new("Running across the island", { lasts = 8.0, begin = _start_running, go = _run, end = func(actor: BenchmarkActor) -> void: actor.legs.goal = null }),
		BenchmarkScene.new("Flying above the island", {
			lasts = 6.0, begin = func(actor: BenchmarkActor) -> void: actor.stage.fly(true), go = _fly,
			end = func(actor: BenchmarkActor) -> void:
				actor.stage.fly(false)
				_at_fire(actor),
		}),
	]
	for count in CROWDS: scenes.append(_around("With %d others" % count, {}, { begin = _with.bind(count) }))
	scenes.append_array([
		# The same as before, but for what they do
		_around("With %d others who all write" % FULL, {}, {
			begin = func(actor: BenchmarkActor) -> void:
				await _with(actor, FULL)
				actor.stage.is_writing = true,
			end = func(actor: BenchmarkActor) -> void: actor.stage.is_writing = false,
		}),
		_around("With %d others who all dance" % FULL, {}, { begin = _with.bind(FULL, { doing = &"dance" }) }),
		_around("With %d others who dance in sync" % FULL, {}, { begin = _with.bind(FULL, { doing = &"dance along" }) }),
		_around("With %d others who come and go" % MANY, {}, {
			lasts = 6.0, begin = _with.bind(MANY),
			go = func(actor: BenchmarkActor, since: float, seconds: float) -> void:
				# Not before all of them are there
				actor.stage.is_turning_over = actor.stage.is_turning_over or actor.is_all_there()
				_turn(actor, since, seconds),
			end = func(actor: BenchmarkActor) -> void: actor.stage.is_turning_over = false,
		}),
		_around("Swimming with %d others" % SOME, {}, { begin = _swim, end = func(actor: BenchmarkActor) -> void: actor.float_them(false) }),
		_around("Thunderstorm with %d others" % SOME, { &"weather": &"storm", &"season": &"spring" }, { begin = _with.bind(SOME) }),
		_around("Snowball fight with %d others" % SOME, { &"weather": &"snow", &"season": &"winter" }, {
			lasts = 6.0, begin = _with.bind(SOME, { is_busy = true, often = Stage.OFTEN.merged({ &"snowball": FIGHTS }, true) }),
			end = func(actor: BenchmarkActor) -> void: actor.stage.is_busy = false,
		}),
		_around("Full and busy camp at Christmas", CHRISTMAS, {
			lasts = 8.0,
			begin = func(actor: BenchmarkActor) -> void:
				await _with(actor, FULL)
				actor.stage.is_busy = true,
			end = func(actor: BenchmarkActor) -> void: actor.stage.is_busy = false,
		}),
		_in_menu("Going through the settings", &"settings", func(_actor: BenchmarkActor, time: int) -> void:
			var page := _find_settings(_ui())
			if page: page.open(TABS[time % TABS.size()])),
		_in_menu("Going through the menu", PAGES[0], func(_actor: BenchmarkActor, time: int) -> void:
			BenchmarkRun.note("%s for the %d. time" % [PAGES[time % PAGES.size()], time / PAGES.size() + 1])
			_ui().show_page(PAGES[time % PAGES.size()])),
		_around("On another island", {}, { loads = true, begin = func(actor: BenchmarkActor) -> void:
			await actor.arrive(FEW, { island = "large", seed = 42 })
			_at_fire(actor) }),
		_around("Back on the first island", {}, { loads = true, begin = func(actor: BenchmarkActor) -> void:
			await actor.arrive(0)
			_at_fire(actor) }),
	] as Array[BenchmarkScene])
	return scenes

# The same place with each quality, and where everything is left out, one after the other
static func for_quality() -> BenchmarkScene: return _around("Christmas with 30 others", CHRISTMAS, { begin = _with.bind(30) })
static func for_costs() -> BenchmarkScene: return _around("What costs how much", CHRISTMAS, { begin = _with.bind(60) })

static func _ui() -> GameUi: return Ui.root

static func _in_menu(name: String, page: StringName, go: Callable) -> BenchmarkScene:
	return BenchmarkScene.new(name, {
		begin = func(actor: BenchmarkActor) -> void:
			await actor.arrive(FEW)
			_ui().show_page(page),
		go = _every(PAGE_EVERY, go),
		end = func(_actor: BenchmarkActor) -> void: _ui().menu.close(),
	})

static func _find_settings(node: Node) -> SettingsPage:
	if node is SettingsPage: return node
	for child in node.get_children():
		var found := _find_settings(child)
		if found: return found
	return null

# Out where it's deep, all of them with a ring
static func _swim(actor: BenchmarkActor) -> void:
	var land := actor.land()
	var out := actor.hangout(&"cove")
	var longest := 0.0
	for deck in land.decks:
		if deck.kind != &"dock" or deck.length <= longest: continue
		longest = deck.length
		out = deck.beside(deck.rotation, deck.length + SWIM_OUT)
	await actor.arrive(SOME, {}, { doing = &"swim", middle = out })
	var at := out.beside(land.heading, CROWD_AWAY)
	actor.float_them(true)
	actor.put(Pose.at(Vector3(at.x, maxf(land.floor_height(at.x, at.z), -Movement.FLOAT_DEPTH), at.z), atan2(out.x - at.x, out.z - at.z)))

static func _on_dock(actor: BenchmarkActor) -> void:
	for deck in actor.land().decks:
		if deck.kind != &"dock": continue
		actor.put(BenchmarkActor.standing(deck.beside(deck.rotation, deck.length * 0.8), deck.rotation))
		return
	actor.put_at(actor.hangout(&"cove"))

static func _longest_way(land: Land) -> Array[Point]:
	var best: Array[Point] = []
	for way in land.ways: if way.spots.size() > best.size(): best = way.spots
	return best

static func _start_running(actor: BenchmarkActor) -> void:
	var way := _longest_way(actor.land())
	if way.size() < 2: return
	actor.put(BenchmarkActor.standing(way[0], atan2(way[1].x - way[0].x, way[1].z - way[0].z)))
	actor.legs.goal = way[1]

static func _run(actor: BenchmarkActor, _since: float, _seconds: float) -> void:
	var way := _longest_way(actor.land())
	var body := actor.world.player.body
	var here := Point.new(body.x, body.z)
	for i in range(maxi(0, way.find(actor.legs.goal)), way.size()):
		if way[i].distance_to(here) <= AHEAD: continue
		actor.legs.goal = way[i]
		actor.look(atan2(way[i].x - here.x, way[i].z - here.z))
		return

static func _fly(actor: BenchmarkActor, since: float, _seconds: float) -> void:
	var turn: float = since / FLIGHT.lap * TAU
	var pace: float = FLIGHT.wide * TAU / FLIGHT.lap
	var player := actor.world.player
	player.body.x = cos(turn) * FLIGHT.wide
	player.body.y = FLIGHT.high
	player.body.z = sin(turn) * FLIGHT.wide
	# As fast as it is, and looking there, or they would only hover
	player.flight._drift = Vector3(-sin(turn), 0, cos(turn)) * pace
	player.yaw = atan2(-sin(turn), cos(turn))
	actor.look(player.yaw + FLIGHT_ASIDE, FLIGHT_PITCH)
