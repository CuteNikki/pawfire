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

const FRAME := 1.0 / 60
const TAKES := 4.0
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
	player._seats = Seats.new()
	player._stands_for = 100.0
	for i in 60: player.find_offer()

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
		is_equal(world.player.offer.get("kind"), &"sit", "beside a log they're offered to sit")
		is_true(_cooks(func() -> void: world.player.cook("marshmallow")) < Cooking.COOK_REACH, "someone can cook while they're offered to sit")
