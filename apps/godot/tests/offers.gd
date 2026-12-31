extends "res://tests/checks.gd"
# Whoever walks against a log, a post at the water or up to a fire and presses the key gets what it says there, however soon after
# they stopped, or while they still walk.

class Listener extends Connection:
	var said: Array[Dictionary] = []
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(event: Dictionary) -> void: said.append(event)
	func ping() -> void: pass

const FRAME := 1.0 / 60
# From how far away they come, for how long at most, and how long whatever they do takes, in metres and seconds
const FROM := 1.8
const COMES := 1.5
const TAKES := 4.0
# How long after they stopped they press the key, in frames
const PRESSES: Array[int] = [0, 1, 4, 9, 13, 15, 16, 17, 18, 20, 23, 26, 30, 36, 45, 70]
# How much longer than that they hold the key for walking who press the other one on the way, in frames
const HOLDS: Array[int] = [1, 8, 30, 400]
# How far from the place it's shown at they may sit, in metres
const THERE := 0.05

var session: Session
var world: World
var listener := Listener.new()
var problems: Array[String] = []
# How many times each was offered, and how many times nothing was
var offered: Dictionary[StringName, int] = {}
var on_the_way: Dictionary[StringName, int] = {}

func run() -> void:
	session = Session.new(Storage.new("user://test-offers"), "http://127.0.0.1:1")
	root.add_child(session)
	session.connection = listener
	world = World.new(session)
	Ui.game = UiGame.new()
	world.player.is_playing = true
	world.me.animal.set_look(Looks.random_look(PawRandom.new(4).next).merged({ hat = "none" }, true))
	Here.settle(await Land.found(&"huge", 153))
	for i in Here.land.fires.size(): Here.set_lit(i, true)
	var fire := Vector2(Here.land.fires[0].x, Here.land.fires[0].z)
	var logs := Here.land.props.filter(func(one: Prop) -> bool: return one.kind == &"log" and Vector2(one.x, one.z).distance_to(fire) < 7.0)
	for i in range(0, logs.size(), 3):
		var at := Vector2(logs[i].x, logs[i].z)
		_try_all("a log", at, (at - fire).normalized())
	for i in 3: _try_all("the fire", fire, Vector2.from_angle(i * 2.0 + 0.4))
	var posts := Here.land.props.filter(func(one: Prop) -> bool: return one.kind == &"post")
	for i in range(0, posts.size(), 4):
		var post: Prop = posts[i]
		for dock in Here.land.decks:
			if dock.kind != &"dock" or not Vector2(post.x, post.z).distance_to(Vector2(dock.x, dock.z)) < dock.length + 1.0: continue
			var out := Vector2(sin(dock.rotation), cos(dock.rotation)).orthogonal()
			var side := signf((Vector2(post.x, post.z) - Vector2(dock.x, dock.z)).dot(out))
			_try_all("a post", Vector2(post.x, post.z), -out * side)
	_turns_back(posts)
	print("  offered: %s, and on the way: %s" % [offered, on_the_way])
	for kind: StringName in [&"sit", &"cook"]: is_true(on_the_way.get(kind, 0) > HOLDS.size(), "'%s' was offered on the way" % kind)
	for kind: StringName in [&"sit", &"cook", &"cast"]: is_true(offered.get(kind, 0) > PRESSES.size(), "'%s' was offered often enough" % kind)
	for problem in problems: is_true(false, problem)
	world.free()
	session.free()

# Whoever throws a catch back faces the water where they had their line again, wherever it was thrown: the camera looks that way, and the
# next thing that's offered is there
func _turns_back(posts: Array) -> void:
	var player := world.player
	for post: Prop in posts:
		for i in 8:
			var way := i * PI / 4
			player.move_to(Pose.at(Vector3(post.x + sin(way), Here.land.floor_height(post.x + sin(way), post.z + cos(way), 2.5), post.z + cos(way)), way))
			for frame in 5: _step()
			var spot: Variant = player.angling.find_fish()
			if spot == null: continue
			player.offers.offered_fish = spot
			player.angling.cast()
			world.me.angler.carry({ kind = "perch", size = 20, style = 0 })
			var fished := Vector2(world.me.angler.spot.x, world.me.angler.spot.z)
			is_equal(fished, spot, "the line is where it was cast")
			# As they show it to the camera
			player.yaw = way + PI
			player.angling.let_go(player.flat() - Vector2(sin(way), cos(way)) * 3.0)
			is_near(angle_difference(player.heading, atan2(spot.x - player.body.x, spot.y - player.body.z)), 0.0, "back to where they fished", 0.001)
			player.heading = null
			world.me.angler.carry({ kind = "perch", size = 20, style = 0 })
			world.me.angler.spot = Vector3(player.body.x + 30.0, 0.0, player.body.z)
			var to := player.flat() - Vector2(sin(way), cos(way)) * 3.0
			player.angling.let_go(to)
			is_near(angle_difference(player.heading, atan2(to.x - player.body.x, to.y - player.body.z)), 0.0, "but not once they walked far from there", 0.001)
			player.heading = null
			world.me.angler.stop()
			return
	is_true(false, "nobody could fish anywhere")

func _try_all(what: String, at: Vector2, from: Vector2) -> void:
	for after in PRESSES:
		_come(at, from)
		for i in after: _step()
		var kind: StringName = world.player.offers.offer.get("kind", &"")
		offered[kind] = offered.get(kind, 0) + 1
		if kind: _press(kind, "%s at %s, %d frames after they stopped" % [what, at, after])

	for held in HOLDS:
		_come(at, from, true)
		var kind: StringName = world.player.offers.offer.get("kind", &"")
		if kind not in [&"sit", &"cook"]: continue
		on_the_way[kind] = on_the_way.get(kind, 0) + 1
		_press(kind, "%s at %s, who walk on for %d frames" % [what, at, held], held)
	world.controls._held.clear()
	for i in 2: _step()

# Walks there from that side until something is in the way, or only until something is offered
func _come(at: Vector2, from: Vector2, is_brief := false) -> void:
	var player := world.player
	player.leave_plans()
	player.offers.offered_seat = {}
	player.offers.offer = {}
	player.resting.stands_for = 0.0
	if world.me.angler.phase: world.me.angler.stop()
	world.me.animal.stop_looping()
	world.controls._held.clear()
	player.walk(FRAME)
	var begins := at + from * FROM
	player.move_to(Pose.at(Vector3(begins.x, Here.land.floor_height(begins.x, begins.y, 2.5), begins.y), atan2(-from.x, -from.y)))
	world.orbit.yaw = atan2(from.x, from.y)
	world.controls._held[Keys.of(&"forward")] = true
	for i in int(COMES / FRAME):
		_step()
		if is_brief and player.offers.offer: return
		if i > 20 and player.speed < 0.05: break
	world.controls._held.clear()

func _step() -> void:
	var player := world.player
	player.walk(FRAME)
	world.me.place(player.pose())
	player.offers.find(FRAME)

func _press(kind: StringName, when: String, held := 0) -> void:
	var player := world.player
	var shown := world.above._spots[AboveWorld.offer_slot]
	listener.said.clear()
	if kind == &"cook": player.at_fire.cook("corn")
	else: player.offers.take()
	for i in int(TAKES / FRAME):
		if i >= held: world.controls._held.clear()
		if held == 0 and (player.emote_now() == &"sit" or _has_said(kind)): break
		_step()
	if kind != &"sit": if not _has_said(kind): problems.append("%s: offered to %s, and they don't" % [when, kind])
	if kind == &"sit" and (player.emote_now() != &"sit" or Vector2(player.body.x - shown.x, player.body.z - shown.z).length() > THERE or absf(player.body.y - (shown.y)) > Offers.ABOVE_SEAT + THERE):
		problems.append("%s: they %s at %s instead of below %s" % [when, player.emote_now(), player.body.place(), shown])

func _has_said(kind: StringName) -> bool: return listener.said.any(func(event: Dictionary) -> bool: return event.type == String(kind))
