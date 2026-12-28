extends "res://tests/checks.gd"
# Turning flying on and off with one key, also in the middle of the fall, with the real session, world and what the interface shows.
# The server is played here: it says yes to taking off, and calls it flying until it's told that they are down.

class Listener extends Connection:
	var said := []
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(event: Dictionary) -> void: if event.type == "ghost": said.append(event.duplicate(true))
	func ping() -> void: pass

const HIGH := 60.0
const FRAME := 1.0 / 60
# Falling from there takes less than this, in seconds
const FALLS := 20.0

var session: Session
var world: World
var bridge: SessionBridge
var game: PawfireGame
var line := Listener.new()

func run() -> void:
	session = Session.new(Storage.new("user://test-flying"), "http://127.0.0.1:1")
	root.add_child(session)
	session.connection = line
	world = World.new(session)
	bridge = SessionBridge.new(session)
	game = PawfireGame.new(session, world)
	Here.settle(await Land.found(&"small", 7))
	var fire := Here.land.fires[0]
	world.player.body.x = fire.x + 3
	world.player.body.z = fire.z + 3
	world.player.body.y = HIGH
	in_the_fall()
	unseen_in_the_fall()
	down_and_up_again()
	world.free()
	session.free()

func press() -> void: game.set_flying(not UiState.the.ghost.flying)

func answer(hidden: bool, flying: bool) -> void:
	session.apply({ type = "ghost", hidden = hidden, flying = flying }, 0.0)
	world.player.be_ghost(hidden, flying)

func walk(seconds: float) -> void: for i in roundi(seconds / FRAME): world.player.walk(FRAME)

func in_the_fall() -> void:
	press()
	is_equal([line.said, world.player.flight], [[{ type = "ghost", flying = true }], ""], "taking off waits for the server")
	answer(false, true)
	is_equal([world.player.flight, UiState.the.ghost.flying], ["up", true], "flies")
	walk(1.0)
	for time in 2:
		press()
		is_equal([world.player.flight, UiState.the.ghost.flying], ["landing", false], "comes down")
		var from := world.player.body.y
		walk(0.5)
		is_true(world.player.body.y < from - 1, "falls")
		press()
		is_equal([world.player.flight, UiState.the.ghost.flying], ["up", true], "caught in the middle of the fall")
		walk(1.0)
		from = world.player.body.y
		walk(1.0)
		is_near(world.player.body.y, from, "stays up there", 0.1)
	is_equal(line.said.size(), 1, "without asking the server again")

# The server still calls it flying when it answers something else on the way down
func unseen_in_the_fall() -> void:
	press()
	answer(true, true)
	is_equal([world.player.flight, UiState.the.ghost], ["landing", { hidden = true, flying = false }], "still comes down, unseen")
	press()
	is_equal([world.player.flight, UiState.the.ghost], ["up", { hidden = true, flying = true }], "and is caught")

func down_and_up_again() -> void:
	line.said.clear()
	press()
	walk(FALLS)
	is_equal([world.player.flight, line.said], ["", [{ type = "ghost", flying = false }]], "tells the server once they are down")
	answer(true, false)
	press()
	is_equal(line.said.back(), { type = "ghost", flying = true }, "and takes off again")
