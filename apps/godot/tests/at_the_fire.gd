extends "res://tests/checks.gd"
# What someone can do at a fire, whatever is offered to them right then

class Listener extends Connection:
	var said: Array[Dictionary] = []
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(event: Dictionary) -> void: said.append(event)
	func ping() -> void: pass

# Finds none, as if someone stood in between
class NoSeats extends Seats:
	func find(_land: Land, _things: Array[Prop], _body: Body, _one: Animal, _others: Array[Animal], _micro := INF) -> Dictionary: return {}

const FRAME := 1.0 / 60
const TAKES := 4.0
# How many frames something is offered for at least
const SEEN := 11
const ISLANDS: Array[String] = ["huge:153", "small:7", "medium:9", "large:33"]
# How far from the fire they stand, beside a log, in metres
const BESIDE := 2.2

var session: Session
var world: World
var listener := Listener.new()

func run() -> void:
	session = Session.new(Storage.new("user://test-at-the-fire"), "http://127.0.0.1:1")
	root.add_child(session)
	session.connection = listener
	world = World.new(session)
	Ui.game = UiGame.new()
	world.player.is_playing = true
	# A wide hat doesn't fit between the bench of a hut and its wall
	world.me.animal.set_look(Looks.random_look(PawRandom.new(4).next).merged({ hat = "none" }, true))
	await _beside_a_log()
	_stays_a_moment()
	_passes_by()
	for island in ISLANDS: await _from_every_seat(StringName(island.get_slice(":", 0)), int(island.get_slice(":", 1)))
	world.free()
	session.free()

func _settle(size: StringName, land_seed: int) -> Land:
	var land := await Land.found(size, land_seed)
	Here.settle(land)
	for i in land.fires.size(): Here.set_lit(i, true)
	return land

func _stand(at: Vector2, facing: Vector2) -> void:
	var player := world.player
	player.leave_plans()
	world.me.animal.stop_looping()
	player.move_to(Pose.at(Vector3(at.x, Surfaces.surface_at(Here.land, at.x, at.y, Here.land.floor_height(at.x, at.y) + 0.1, 0.0).height, at.y), atan2(facing.x - at.x, facing.y - at.y)))
	world.me.place(player.pose())
	player.resting.seats = Seats.new()
	player.resting.stands_for = 100.0
	for i in 60: player.offers.find()

func _walk(until: Callable) -> void:
	for i in int(TAKES / FRAME):
		world.player.walk(FRAME)
		world.me.place(world.player.pose())
		if until.call(): return

# How far from its fire they said they cook, or INF if they never did
func _cooks(does: Callable) -> float:
	listener.said.clear()
	does.call()
	var cooks := func() -> bool: return listener.said.any(func(event: Dictionary) -> bool: return event.type == "cook")
	_walk(cooks)
	var fire := Here.land.fire_near(world.player.body.x, world.player.body.z)
	return Exact.hypot(world.player.body.x - fire.x, world.player.body.z - fire.z) if cooks.call() else INF

func _beside_a_log() -> void:
	var land := await _settle(&"huge", 153)
	for prop in land.props:
		var from := Vector2(prop.x - land.fires[0].x, prop.z - land.fires[0].z)
		if prop.kind != &"log" or from.length() > 4.0: continue
		_stand(from.normalized() * BESIDE, Vector2.ZERO)
		is_equal(world.player.offers.offer.get("kind"), &"sit", "beside a log they're offered to sit")
		is_true(_cooks(func() -> void: world.player.at_fire.cook("marshmallow")) < Cooking.COOK_REACH, "someone can cook while they're offered to sit")

# F sits down, and F again cooks, from every log around a fire but the outer ring
func _from_every_seat(size: StringName, land_seed: int) -> void:
	var land := await _settle(size, land_seed)
	var seats := 0
	var problems: Array[String] = []
	for prop in land.props:
		var fire := land.fire_near(prop.x, prop.z)
		var from := Vector2(prop.x - fire.x, prop.z - fire.z)
		if prop.kind not in Seats.KINDS or from.length() > AtFire.COOK_SEATED: continue
		for side: float in [-0.6, 0.6]:
			var middle := Vector2(prop.x, prop.z) + from.orthogonal().normalized() * side
			_stand(middle + from.normalized(), Vector2(fire.x, fire.z))
			if world.player.offers.offer.get("kind") != &"sit": continue
			world.player.offers.take()
			_walk(func() -> bool: return world.player.emote_now() == &"sit")
			for i in 60: world.player.offers.find()
			var far := Exact.hypot(world.player.body.x - fire.x, world.player.body.z - fire.z)
			if Vector2(fire.x - world.player.body.x, fire.z - world.player.body.z).dot(Vector2(sin(world.player.yaw), cos(world.player.yaw))) <= 0.0: continue
			seats += 1
			var what := "from %s, %.1f m from the fire" % [world.player.body.place(), far]
			# One that's out is only offered to be lit from where the camp believes that
			Here.set_lit(land.fires.find(fire), false)
			world.player.offers.find()
			var lights: bool = world.player.offers.offer.get("kind") == &"kindle"
			if lights != (far <= AtFire.KINDLES_SEATED) and not Here.burns_near(fire.x, fire.z): problems.append(what + ", out, they're offered %s" % world.player.offers.offer)
			Here.set_lit(land.fires.find(fire), true)
			world.player.offers.find()
			if world.player.offers.offer.get("kind") != &"cook": problems.append(what + ", they're offered %s" % world.player.offers.offer)
			else:
				var at := _cooks(func() -> void: world.player.at_fire.cook("corn"))
				if at >= Cooking.COOK_REACH: problems.append(what + ", they only get to %.1f m" % at)
	print("  %s:%d: %d seats at a fire" % [size, land_seed, seats])
	is_true(seats > 0, "there are seats at a fire")
	for problem in problems: is_true(false, problem)

# While no place is found for some frames, it stays offered, and whoever takes it then sits down there
func _stays_a_moment() -> void:
	var player := world.player
	_stand(Vector2(0, BESIDE), Vector2.ZERO)
	is_equal(player.offers.offer.get("kind"), &"sit", "offered to sit")
	var seat := player.offers.offered_seat
	player.resting.seats = NoSeats.new()
	for i in SEEN - 1: player.offers.find(FRAME)
	is_equal(player.offers.offer.get("kind"), &"sit", "that stays for a moment")
	player.offers.take()
	is_equal([player.resting.seat.get("x"), player.resting.seat.get("z")], [seat.x, seat.z], "and is still what the key does")
	player.leave_plans()
	for i in SEEN * 2: player.offers.find(FRAME)
	is_true(player.offers.offer.get("kind") != &"sit", "but not for longer")
	player.resting.seats = Seats.new()
	for i in SEEN * 2: player.offers.find(FRAME)
	is_equal(player.offers.offer.get("kind"), &"sit", "offered again")
	player.errands.errand = { touch = &"pat", to = "", left = 1.0 }
	player.offers.find(FRAME)
	is_true(player.offers.offer.get("kind") != &"sit", "gone at once for whoever is on their way to someone")
	player.leave_plans()
	for i in SEEN * 2: player.offers.find(FRAME)
	player.offers.take()
	player.offers.find(FRAME)
	is_equal(player.offers.offer.get("kind", &""), &"", "whoever takes it has it go away at once")
	player.leave_plans()

# Whoever walks around between the logs and the fire sees one hint after the other, and none that is gone again in a blink
func _passes_by() -> void:
	var shortest: Dictionary[StringName, int] = {}
	var changes := 0
	for far: float in [2.4, 2.8, 3.1, 3.6, 4.2, 5.2]:
		_stand(Vector2(0, far), Vector2.ZERO)
		var lasts := -1000
		for i in int(TAU * far / Movement.WALK_SPEED / FRAME):
			var at := Vector2(0, far).rotated(i * FRAME * Movement.WALK_SPEED / far)
			world.player.move_to(Pose.at(Vector3(at.x, Surfaces.surface_at(Here.land, at.x, at.y, 1.7, 0.0).height, at.y), 0.0))
			world.me.place(world.player.pose())
			var was: StringName = world.player.offers.offer.get("kind", &"")
			world.player.offers.find(FRAME)
			lasts += 1
			if world.player.offers.offer.get("kind", &"") == was: continue
			if lasts > 0: shortest[was] = mini(shortest.get(was, 1000), lasts)
			lasts = 0
			changes += 1
	is_true(changes > 10, "what's offered changes on the way")
	for kind in shortest: is_true(shortest[kind] >= SEEN, "'%s' is only offered for %d frames" % [kind, shortest[kind]])
