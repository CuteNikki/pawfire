extends Node
# The whole game, with a function `paw(what, ...)` on the page for steps of tools/play.ts that are about tables: it walks to one,
# says where on the screen a cell is, and what's going on. Everything else is done with the mouse and the keys, as players do.

var main := Main.new()
var _call: JavaScriptObject

func _ready() -> void:
	add_child(main)
	if not OS.has_feature("web"): return
	_call = JavaScriptBridge.create_callback(_do)
	JavaScriptBridge.get_interface("window").paw = _call

func _do(what: Array) -> void:
	var world := main.world
	var player := world.player
	match what[0]:
		"walk":
			# Straight behind one of its benches, as if someone held the keys for that
			var view: BoardView = world.scene.boards.views[int(what[1])]
			var to := view.root * Vector3(0, 0, -1.6 if int(what[2]) == 1 else 1.6)
			player.resting.seat = { x = to.x, z = to.z, yaw = 0.0, left = 20.0, arrive = func() -> void: player.resting.seat = {} }
		"play": player.way_to_table.play_game(what[1])
		"next": player.offers.take()
		"spot":
			var view: BoardView = world.scene.boards.views[int(what[1])]
			var at := world.orbit.camera.unproject_position(view.board * BoardSizes.spot_of(view.game, int(what[2])))
			JavaScriptBridge.eval("window.spot = [%f, %f]" % [at.x, at.y])
		"tell":
			var table := world.table
			JavaScriptBridge.eval("window.told = %s" % JSON.stringify({
				place = [player.body.x, player.body.y, player.body.z], offer = player.offers.offer.get("kind", ""), sits = table.sits, settled = table.is_settled, leans = table.leans,
				inside = table.is_inside, cursor = table.needs_cursor, held = HeldMouse.is_held(), emote = String(player.emote_now()),
				board = UiState.the.board, frames = Engine.get_frames_per_second(), seen = world.me.animal.visible,
			}))
