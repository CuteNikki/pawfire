extends "res://tests/checks.gd"
# From all around every log and bench of some islands: it's offered to sit there, and whoever takes that ends up on it, with their legs over
# its edge, facing the fire if there's one, and not on the ground beside it.

class Listener extends Connection:
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(_event: Dictionary) -> void: pass
	func ping() -> void: pass

const ISLANDS: Array[String] = ["huge:153", "small:7", "medium:9", "large:33"]
const FRAME := 1.0 / 60
const SIDES := 8
# Where they come from, in metres from its middle
const OUTSIDE := 4.0
const INSIDE := 0.7
# How high above the ground they sit at least, in metres
const HIGH := 0.15
# For how many frames it can look for a place
const FRAMES := 60
# On how many logs of each island two of them sit down
const LOGS := 3
# How long it takes them to sit at most, in seconds
const TAKES := 2.5
# From how much of the places around them it has to work: between two posts, or beside a tent, there isn't always room
const SHARE := 0.8
# How far off the fire someone may look, in radians, and from how far away they look at it, in metres: camps are smaller than that, and the
# next log is further away
const FACES := 1.0
const AT_A_FIRE := 15.0

var session: Session
var world: World

func run() -> void:
	session = Session.new(Storage.new("user://test-seats"), "http://127.0.0.1:1")
	root.add_child(session)
	session.connection = Listener.new()
	world = World.new(session)
	Ui.game = UiGame.new()
	world.player.is_playing = true
	# A wide hat doesn't fit between the bench of a hut and its wall
	world.me.animal.set_look(Looks.random_look(PawRandom.new(4).next).merged({ hat = "none" }, true))
	for island in ISLANDS: await _on(island)
	await _at_the_same_moment()
	# Hugs end by themselves only there
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await _after_touching()
	world.free()
	session.free()

func _on(island: String) -> void:
	var land := await Land.found(StringName(island.get_slice(":", 0)), int(island.get_slice(":", 1)))
	Here.settle(land)
	for i in land.fires.size(): Here.set_lit(i, true)
	var tried := {}
	var offered := {}
	var sat := {}
	var took := 0
	var looks := 0
	var problems: Array[String] = []
	for prop in land.props:
		if prop.kind not in [&"log", &"oldTree", &"shelter"] or (prop.kind == &"shelter" and not Shelters.benches(prop.shape)): continue
		var called := String(prop.kind) if prop.kind != &"shelter" else String(Shelters.NAMES[prop.shape])
		var fire := land.fire_near(prop.x, prop.z)
		for side in SIDES:
			var way := Vector2.from_angle(side * TAU / SIDES + 0.1)
			# In towards it until something is in the way, as someone would walk, and inside shelters from their middle to all sides
			var at := Vector2(prop.x, prop.z) + way * (-INSIDE if prop.kind == &"shelter" else OUTSIDE)
			var body := Body.new(at.x, Surfaces.surface_at(land, at.x, at.y, prop.y + 0.5, 0.0).height, at.y)
			if prop.kind != &"shelter" and (land.is_deep(at.x, at.y) or absf(body.y - prop.y) > 0.6 or land.is_blocked(at.x, at.y)): continue
			var intent := Intent.new()
			intent.x = -way.x
			intent.z = -way.y
			for i in 90: Movement.step(land, body, intent, FRAME, [])
			var player := world.player
			player.move_to(Pose.at(body.place(), atan2(-way.x, -way.y)))
			player.resting.looks = {}
			world.me.animal.stop_looping()
			world.me.place(player.pose())
			player.resting.seats = Seats.new()
			var began := Time.get_ticks_usec()
			player.offers.find()
			took += Time.get_ticks_usec() - began
			looks += 1
			for i in FRAMES: player.offers.find()
			if Seats._closest(land, Vector2(body.x, body.z), body.y) == null: continue
			tried[called] = tried.get(called, 0) + 1
			if player.offers.offer.get("kind") != &"sit": continue
			offered[called] = offered.get(called, 0) + 1
			var seat := player.offers.free_seat
			if Vector2(world.above._spots[AboveWorld.offer_slot].x - seat.x, world.above._spots[AboveWorld.offer_slot].z - seat.z).length() > 0.01: problems.append("%s: the hint is somewhere else" % called)
			player.offers.take()
			for i in int(TAKES / FRAME):
				player.walk(FRAME)
				world.me.place(player.pose())
				if player.emote_now() == &"sit": break
			var what := "%s at (%.2f, %.2f) from side %d" % [called, prop.x, prop.z, side]
			if player.emote_now() != &"sit": problems.append("%s: they don't sit, but are at %s from %s, to %s" % [what, player.body.place(), body.place(), seat])
			elif absf(player.body.y - seat.y) > 0.05 or player.body.y < land.floor_height(player.body.x, player.body.z, prop.y) + HIGH: problems.append("%s: they sit at %.2f instead of %.2f" % [what, player.body.y, seat.y])
			elif not Edges.dangles(player.body.place(), player.yaw): problems.append("%s: their legs aren't over the edge, at %s for %s, turned %.2f" % [what, player.body.place(), seat, player.yaw])
			elif Vector2(seat.x - prop.x, seat.z - prop.z).length() < 1.2 and prop.kind == &"log" and Vector2(fire.x - prop.x, fire.z - prop.z).length() < AT_A_FIRE and absf(angle_difference(player.yaw, atan2(fire.x - player.body.x, fire.z - player.body.z))) > FACES: problems.append("%s: they don't face the fire, from %s to %s" % [what, body.place(), seat])
			else: sat[called] = sat.get(called, 0) + 1
	print("  %s: beside %s, offered %s, sat %s, %.1f ms each" % [island, tried, offered, sat, took / 1000.0 / looks])
	for problem in problems: is_true(false, problem)
	for called: String in tried: is_true(offered.get(called, 0) >= tried[called] * SHARE, "%s, %s: offered from %d of %d places" % [island, called, offered.get(called, 0), tried[called]])
	_beside_others(island, land)

# Whoever comes to a log where someone sits already gets a place next to them
func _beside_others(island: String, land: Land) -> void:
	var other := Animal.new(world.me.animal.look)
	root.add_child(other)
	for prop in land.props.filter(func(one: Prop) -> bool: return one.kind == &"log").slice(0, LOGS): _beside_other(island, land, prop, other)
	other.free()

func _beside_other(island: String, land: Land, log_: Prop, other: Animal) -> void:
	var way := Vector2(-log_.x, -log_.z).normalized() * 0.7
	var body := Body.new(log_.x + way.x, log_.y, log_.z + way.y)
	var first := Seats.new().find(land, [], body, world.me.animal, []).duplicate()
	other.position = Vector3(first.x, first.y, first.z)
	other.rotation.y = first.yaw
	other.play(&"sit", null, "", 0)
	var second := Seats.new().find(land, [], body, world.me.animal, [other])
	is_true(not second.is_empty() and Vector2(second.x - first.x, second.z - first.z).length() >= Seats.APART, "%s: next to someone who sits there: %s, %s" % [island, first, second])

# Two press the key at the same moment and get the same place, and only see that once they sit, or while one is still on the way. The one
# who gives way sits down next to the other one, or gets off a log that's full.
func _at_the_same_moment() -> void:
	var land := await Land.found(&"huge", 153)
	Here.settle(land)
	for i in land.fires.size(): Here.set_lit(i, true)
	session.you = "z"
	for prop in land.props.filter(func(one: Prop) -> bool: return one.kind == &"log").slice(0, LOGS):
		for sits_after: float in [0.2, 10.0]: _clash(land, prop, sits_after, false)
		_clash(land, prop, 10.0, true)
	for id: String in world.others.keys(): _leaves(id)

func _joins(id: String, seat: Dictionary) -> RemoteAvatar:
	var pose := Pose.at(Vector3(seat.x, seat.y, seat.z), seat.yaw).to_message()
	var one := RemoteAvatar.new({ id = id, name = id, look = world.me.animal.look, pose = pose, floatie = false, light = false, fishing = null, carries = null, snack = null, snowball = false, emote = null, dance = null }, null)
	world.add_child(one)
	world.others[id] = one
	return one

func _leaves(id: String) -> void:
	world.others[id].free()
	world.others.erase(id)

func _clash(land: Land, prop: Prop, sits_after: float, is_full: bool) -> void:
	for id: String in world.others.keys(): _leaves(id)
	var player := world.player
	var from := Vector2(-prop.x, -prop.z).normalized()
	player.leave_plans()
	world.me.animal.stop_looping()
	player.move_to(Pose.at(Vector3(prop.x - from.x, prop.y, prop.z - from.y), 0.0))
	world.me.place(player.pose())
	player.resting.seats = Seats.new()
	# It only looks for so long at once, which isn't enough on a busy computer
	for i in FRAMES:
		player.offers.find()
		if player.offers.free_seat: break
	var seat := player.offers.free_seat.duplicate()
	player.offers.take()
	if is_full: _joins("c", _beside(land, prop, seat)).animal.play(&"sit", null, "", 0)
	var other: RemoteAvatar = null
	for i in int(6.0 / FRAME):
		if not other and (i * FRAME >= sits_after or player.emote_now() == &"sit"):
			other = _joins("b", seat)
			other.animal.play(&"sit", null, "", 0)
		player.walk(FRAME)
		world.me.place(player.pose())
		player.offers.find(FRAME)
	var what := "%s, %s%s" % [seat, player.body.place(), ", full" if is_full else ""]
	var apart := Vector2(player.body.x - seat.x, player.body.z - seat.z).length()
	is_true(other != null and apart >= Seats.APART, "one of two moves away: " + what)
	if is_full: is_true(player.emote_now() == &"" and player.body.y < seat.y - 0.2 and player.offers.offer.get("kind") != &"sit", "there's no room for a third, who gets off it: %s, offered %s" % [what, player.offers.offer])
	else: is_true(player.emote_now() == &"sit" and absf(player.body.y - seat.y) < 0.1, "who gives way sits next to the other one: " + what)

func _beside(land: Land, prop: Prop, seat: Dictionary) -> Dictionary:
	var one := _joins("d", seat)
	one.animal.play(&"sit", null, "", 0)
	var found := Seats.new().find(land, [], Body.new(seat.x, seat.y, seat.z), world.me.animal, [one.animal]).duplicate()
	_leaves("d")
	return found

# Whoever pats or hugs a friend beside them, or takes their food, gets up for it, and sits down again where they sat. Whoever walks off
# instead stays up.
func _after_touching() -> void:
	var land := await Land.found(&"huge", 153)
	Here.settle(land)
	session.you = "z"
	for prop in land.props.filter(func(one: Prop) -> bool: return one.kind == &"log").slice(0, LOGS):
		for what: StringName in [&"pat", &"hug", &"hug back", &"food"]: for walks_off: bool in [false, true]: _touches(prop, what, walks_off)
	for id: String in world.others.keys(): _leaves(id)

func _touches(prop: Prop, what: StringName, walks_off: bool) -> void:
	for id: String in world.others.keys(): _leaves(id)
	var player := world.player
	var from := Vector2(-prop.x, -prop.z).normalized()
	player.leave_plans()
	world.me.animal.stop_looping()
	player.move_to(Pose.at(Vector3(prop.x - from.x, prop.y, prop.z - from.y), 0.0))
	world.me.place(player.pose())
	player.resting.seats = Seats.new()
	for i in FRAMES: player.offers.find()
	player.offers.take()
	_goes_on(TAKES, func() -> bool: return player.emote_now() == &"sit")
	_goes_on(1.0, func() -> bool: return false)
	var sat := player.body.place()
	var faced := player.yaw
	var second := _beside(Here.land, prop, { x = sat.x, y = sat.y, z = sat.z, yaw = faced })
	if what == &"food":
		# Too far away to reach
		second.x += (second.x - sat.x)
		second.z += (second.z - sat.z)
	var friend := _joins("b", second)
	if what != &"food": friend.animal.play(&"sit", null, "", 0)
	if what == &"hug back": friend.animal.play(&"openArms", null, "z")
	player.neighbors.closest = { id = "b", treat = "corn" }
	if what == &"food": player.errands.accept_food()
	else: player.errands.touch(StringName(what.get_slice(" ", 0)))
	var is_up := func() -> bool: return player.emote_now() != &"sit"
	_goes_on(TAKES, is_up)
	is_true(is_up.call(), "gets up to %s" % what)
	_goes_on(1.0, func() -> bool: return false)
	if what.begins_with("hug"):
		world.me.animal.play(&"hug", null, "b")
		friend.animal.play(&"hug", null, "z")
	if walks_off:
		world.controls._held[Keys.of(&"forward")] = true
		_goes_on(0.3, func() -> bool: return false)
		world.controls._held.clear()
	_goes_on(8.0, func() -> bool: return player.emote_now() == &"sit")
	_goes_on(1.0, func() -> bool: return false)
	var far := Vector2(player.body.x - sat.x, player.body.z - sat.z).length()
	if walks_off: is_true(player.emote_now() != &"sit", "whoever walks off after a %s stays up" % what)
	else: is_true(player.emote_now() == &"sit" and far < 0.05 and absf(player.body.y - sat.y) < 0.05 and absf(angle_difference(player.yaw, faced)) < 0.3, "sits again after a %s: '%s' at %s instead of %s" % [what, player.emote_now(), player.body.place(), sat])
	player.neighbors.closest = {}
	player.errands.hands = {}

func _goes_on(most: float, until: Callable) -> void:
	for i in int(most / FRAME):
		if until.call(): return
		world.player.walk(FRAME)
		world.me.update(world.player.pose(), FRAME, i * FRAME, 0.0)
