extends "res://tests/checks.gd"
# What someone at a table does there, as in boards.test.ts of Pawfire, and how they sit down and get up

const ANN := "ann"
const BEN := "ben"
# The tables of everyone's island: where they are, how they are turned and which game is on them
const TABLES := [[-5.8859, 7.5839, 0.9108, 3], [6.1845, 7.3425, 2.2708, 2], [6.1225, -7.3942, 4.0208, 1], [-8.5187, -4.4263, -0.4792, 0]]
const GROUND := 1.6
const STEP := 1.0 / 60

# Remembers what would be sent
class Quiet extends Session:
	var sent: Array[Dictionary] = []
	func send(event: Dictionary) -> void: sent.append(event)

var boards: Boards
var session: Quiet
var heard: Array[StringName] = []
var camera := Camera3D.new()

static func make_land() -> Land:
	var land := Land.new(&"small", 1)
	land.props.clear()
	for one: Array in TABLES: land.props.append(Prop.make(&"table", one[0], GROUND, one[1], 1.4, one[2], 1.0, one[3]))
	return land

func run() -> void:
	Here.land = make_land()
	root.size = Vector2i(1280, 720)
	camera.fov = 50
	root.add_child(camera)
	Sounds.the()
	await process_frame
	await process_frame
	boards_have_their_games()
	another_board()
	nobody_plays_alone()
	with_keys()
	not_their_turn()
	not_allowed()
	pawns()
	full_columns()
	same_column()
	who_won()
	await long_names()
	moves_one_piece()
	points()
	is_in_front()
	sits_down()
	how_it_ends()
	who_hears_the_end()
	heard_once_it_lands()
	boards.free()
	session.free()
	camera.free()

func new_boards() -> void:
	if boards: boards.free()
	if session: session.free()
	boards = Boards.new()
	root.add_child(boards)
	boards.make(Here.land)
	heard = []
	boards.piece_moved.connect(func(_at: Vector3, how: StringName) -> void: heard.append(how))
	session = Quiet.new(Storage.new("user://test-boards"))
	session.you = ANN

# Ann and Ben at a table for a game, where Ann begins. Any table will do.
func sit_at(game: String, moves: Variant = [], change := {}) -> void:
	new_boards()
	var state := TableRules.empty_table(game).merged({ seats = [ANN, BEN], moves = moves }, true).merged(change, true)
	session.updates.set_table(2, state)
	for at in 2: session.updates.set_table(at, TableRules.empty_table("chess"))
	session.updates.set_table(3, TableRules.empty_table("chess"))
	for at in 4: boards.set_table(at, session.tables[at])

func play(move: Dictionary) -> void:
	is_true(session.tables[2].match.play(move), "%s can be played" % move)
	session.tables[2].state = session.tables[2].state.merged({ moves = session.tables[2].match.moves }, true)
	boards.played(2, session.tables[2])

# Goes there with the keys, from wherever the cursor is
@warning_ignore("integer_division")
func go_to(choice: BoardChoice, cell: int, way := 1) -> void:
	choice.steer(0, 0)
	var from := choice.cursor
	var x := cell % 8 - from % 8
	var y := cell / 8 - from / 8
	for i in absi(x): choice.steer(signi(x) * way, 0)
	for i in absi(y): choice.steer(0, signi(y) * way)

func move(from: int, to: int) -> Dictionary: return { from = from, to = to }

func boards_have_their_games() -> void:
	new_boards()
	is_equal(boards.views.map(func(view: BoardView) -> String: return view.game), ["chess", "checkers", "connectFour", "ticTacToe"], "the first games")

func another_board() -> void:
	sit_at("checkers")
	is_equal(boards.views[2].game, "checkers", "the board that's there")
	session.updates.set_table(2, TableRules.empty_table("connectFour").merged({ seats = [ANN, BEN], moves = [] }, true))
	boards.set_table(2, session.tables[2])
	is_equal(boards.views[2].game, "connectFour", "another board")
	is_equal(drawn(), 0, "none of the pieces before")

# How many pieces there are at the third table
func drawn() -> int: return boards.views[2]._own.size() + boards.views[2]._gone.size()

func nobody_plays_alone() -> void:
	sit_at("chess", null, { seats = [ANN, null] })
	is_equal(BoardChoice.new(boards, ANN).pick(true), {}, "nothing to pick")
	is_equal(boards.watched_by(ANN), null, "nothing to look at")
	is_equal(session.play_of(ANN).turn, "", "nobody's turn")
	is_equal(session.play_of(BEN), {}, "nobody who isn't there")

func with_keys() -> void:
	sit_at("chess")
	is_true(boards.watched_by(BEN) is Vector3, "Ben looks at the board")
	var ann := BoardChoice.new(boards, ANN)
	go_to(ann, 12)
	is_equal(ann.pick(true), {}, "only picked up")
	is_true(ann.holds(), "holds it")
	is_equal(boards.views[2].targets, [20, 28], "where it can go")
	go_to(ann, 28)
	is_equal(ann.pick(true), move(12, 28), "Ann's move")
	play(move(12, 28))
	ann.refresh()
	is_equal(ann.cursor, 28, "the next one starts there")
	var ben := BoardChoice.new(boards, BEN)
	ben.refresh()
	go_to(ben, 52, -1)
	ben.pick(true)
	go_to(ben, 36, -1)
	is_equal(ben.pick(true), move(52, 36), "Ben's move from the other side")

func not_their_turn() -> void:
	sit_at("chess")
	var ben := BoardChoice.new(boards, BEN)
	go_to(ben, 52, -1)
	is_equal(ben.pick(true), {}, "it isn't Ben's turn")
	is_true(not ben.holds(), "nothing in Ben's paw")
	var ann := BoardChoice.new(boards, ANN)
	go_to(ann, 52)
	ann.pick(true)
	is_true(not ann.holds(), "nothing of Ben's in Ann's paw")

# Where they can't do anything they are told so, but not for putting something back or picking up another piece
func not_allowed() -> void:
	var picks := func(who: String, cells: Array) -> Array:
		var choice := BoardChoice.new(boards, who)
		return cells.map(func(cell: int) -> bool:
			choice.cursor = cell
			choice.pick(false)
			return choice.is_refused)
	sit_at("chess")
	is_equal(picks.call(ANN, [12, 12, 12, 11, 27]), [false, false, false, false, false], "picks up, puts back, picks up, another one, and a move")
	is_equal(picks.call(ANN, [36, 52, 12, 44, -1]), [true, true, false, true, false], "nothing there, Ben's, one of hers, too far for it, and next to the board")
	is_equal(picks.call(BEN, [52, 36, -1]), [true, true, false], "it isn't Ben's turn")
	sit_at("ticTacToe", [{ from = null, to = 4 }])
	is_equal(picks.call(BEN, [4, 0]), [true, false], "a taken one, and a free one")
	session.updates.set_table(2, session.tables[2].state.merged({ ended = { winner = 0, how = "gaveUp" } }, true))
	boards.set_table(2, session.tables[2])
	is_equal(picks.call(BEN, [4, 0]), [false, false], "it's over")
	sit_at("connectFour", [3, 10, 17, 24, 31, 38].map(func(to: int) -> Dictionary: return { from = null, to = to }))
	var view := boards.views[2]
	var over := func(cell: int) -> int: return view.cell_at(view.board * (BoardSizes.spot_of("connectFour", cell) + Vector3(0, 0, 1)), view.board.basis * Vector3.FORWARD)
	is_equal(picks.call(ANN, [over.call(24), over.call(2)]), [true, false], "a full column, and one that isn't")

func pawns() -> void:
	sit_at("chess", [move(8, 24), move(49, 33), move(24, 33), move(48, 40), move(33, 40), move(62, 45), move(40, 48), move(45, 62)])
	var ann := BoardChoice.new(boards, ANN)
	go_to(ann, 48)
	ann.pick(true)
	go_to(ann, 57)
	is_equal(ann.pick(true), {}, "it isn't clear yet what it becomes")
	is_true(not ann.promoting.is_empty() and ann.into == "q", "a queen at first")
	ann.steer(1, 0)
	is_equal(ann.into, "r", "or a rook")
	is_equal(ann.pick(true), { from = 48, to = 57, into = "r" }, "it becomes a rook")
	is_true(ann.promoting.is_empty(), "nothing to say anymore")

func full_columns() -> void:
	sit_at("connectFour", [3, 10, 17, 24, 31, 38].map(func(to: int) -> Dictionary: return { from = null, to = to }))
	var ann := BoardChoice.new(boards, ANN)
	ann.steer(-1, 0)
	var first := ann.cursor
	ann.steer(1, 0)
	is_true(first != 3 and ann.cursor != 3 and first >= 0, "past the full column")
	is_true(ann.pick(true).has("to"), "puts one there")

# With keys, the next one goes on top of the last without looking for that column again. A mouse is somewhere by itself.
func same_column() -> void:
	sit_at("connectFour")
	var ann := BoardChoice.new(boards, ANN)
	go_to(ann, 2)
	var column := ann.cursor % 7
	var first := ann.pick(true)
	play(first)
	ann.refresh()
	play({ from = null, to = (column + 1) % 7 })
	ann.refresh()
	is_equal(ann.cursor, column + 7, "right above the first one")
	is_equal(ann.pick(true).get("to"), column + 7, "puts it there")
	ann.steer(1, 0)
	ann.pick(false)
	is_equal(ann.cursor, -1, "nowhere after a click")

# Whoever has got up after a game still has a name in how it ended
func who_won() -> void:
	var board := { game = "checkers", outcome = { result = "lost", how = "played" }, wants = { mine = null, theirs = null }, turn = "", other = null }
	is_equal(TablePanel.describe(board, "", "Ben"), "Ben won", "the winner has got up")
	is_equal(TablePanel.describe(board, "Ben"), "Ben won", "the winner still sits there")
	for how: Array in [["left", "Ben left, you won"], ["slow", "Ben took too long, you won"]]:
		is_equal(TablePanel.describe(board.merged({ outcome = { result = "won", how = how[0] } }, true), "", "Ben"), how[1], "whoever is gone")
	is_equal(TablePanel.describe(board.merged({ outcome = {}, turn = "theirs", other = "gone" }, true), "", "Ben"), "Ben may come back", "whoever lost the connection")

# On the narrowest phone, the panel is as wide as ever
func long_names() -> void:
	const LONG := "Wilhelmina Moonwhale"
	var state := UiState.the
	var before := [Ui.size, Ui.game, state.players, state.board]
	Ui.game = UiGame.new()
	var ui := GameUi.new()
	root.add_child(ui)
	await process_frame
	Ui.size = Vector2(320, 640)
	state.change({ &"players": { w = { id = "w", name = LONG } } })
	var holder := Control.new()
	ui.add_child(holder)
	var board := { game = "connectFour", outcome = {}, wants = { mine = null, theirs = null }, turn = "theirs", other = "w", check = true, until = Ui.game.now() + 20_000, looks = "board" }
	var over := func(result: String, how: String, wants := {}) -> Dictionary:
		return board.merged({ turn = "", until = null, outcome = { result = result, how = how }, wants = { mine = null, theirs = null }.merged(wants, true) }, true)
	var hers := board.merged({ outcome = {} }, true)
	for one: Array in [[hers, "'s turn, check!"], [over.call("won", "slow"), " took too long, you won"], [over.call("won", "gaveUp"), " gave up, you won"], [over.call("won", "left"), " left, you won"], [over.call("lost", "played"), " won"],
			[over.call("won", "played", { theirs = "connectFour" }), " wants to play again"], [over.call("won", "played", { theirs = "ticTacToe" }), " wants to play tic-tac-toe"], [over.call("won", "played", { mine = "connectFour" }), "You won!"], [hers.merged({ other = "gone" }, true), " may come back"]]:
		state.change({ &"board": one[0] })
		if not holder.get_child_count(): H.fill(holder, H.view(TablePanel, { &"open": func(_wheel: StringName) -> void: pass }))
		await process_frame
		await process_frame
		var labels := holder.find_children("*", "Label", true, false)
		var said: String = labels[0].text
		is_true(said.ends_with(one[1]) and (said.begins_with("Wilhelmin") or said == one[1]), "says who it is: " + said)
		is_equal(holder.find_children("*", "PanelContainer", true, false)[0].get_combined_minimum_size().x, 288.0, "no wider than before for: %s" % [labels.map(func(label: Label) -> String: return label.text)])
	is_equal(TablePanel.fitting(func(most: int) -> String: return LONG.left(most), 1000), LONG, "all of it where there's room")
	ui.free()
	state.change({ &"players": before[2], &"board": before[3] })
	Ui.size = before[0]
	Ui.game = before[1]

func settle(seconds: float) -> void:
	camera.position = boards.views[2].middle() + Vector3(0, 2, 2)
	for i in ceili(seconds / STEP): boards.update(STEP, camera)

func moves_one_piece() -> void:
	sit_at("chess")
	settle(2)
	is_true(heard.size() > 1 and not &"takes" in heard, "they are put there at the beginning: %s" % [heard])
	var view := boards.views[2]
	is_equal(view._moving.size(), 0, "nothing moves for long")
	for one: Array in [[12, 28], [51, 35]]:
		heard.clear()
		play(move(one[0], one[1]))
		is_equal(view._moving.filter(func(piece: BoardView.Piece) -> bool: return piece.is_on_its_way).size(), 1, "only one goes somewhere")
		settle(1)
		is_equal(heard, [&"put"], "it's put down")
	heard.clear()
	play(move(28, 35))
	is_equal(view._gone.size(), 1, "one is taken")
	settle(1)
	is_equal(heard, [&"takes"], "that's heard")
	is_equal(drawn(), 31, "one less")
	is_equal(view.marks.map(func(mark: BoardMarks.Mark) -> StringName: return mark.tint), [&"last", &"last"], "from where to where it went")
	# With the king, the rook goes along
	sit_at("chess", [move(12, 28), move(52, 36), move(6, 21), move(62, 45), move(5, 12), move(61, 52)])
	settle(2)
	play(move(4, 6))
	is_equal(boards.views[2]._moving.filter(func(piece: BoardView.Piece) -> bool: return piece.is_on_its_way).size(), 2, "castling moves two")
	# From too far away nothing is drawn, and it's all there again after that
	camera.position = Vector3(0, 60, 0)
	boards.update(STEP, camera)
	is_true(boards.pieces.kinds.values().all(func(kind: PieceSet.Kind) -> bool: return kind.used == 0), "nothing to see from far away")
	settle(1)
	var used := 0
	for kind: PieceSet.Kind in boards.pieces.kinds.values(): used += kind.used - kind.free.size()
	is_equal(used, 32, "all are there again")
	for far: float in [40, 33.8, 33, 6.2, 5, 6.2, 7]:
		camera.position = boards.views[2].root.origin + Vector3(far, 0, 0)
		boards.update(STEP, camera)
		heard.append(StringName(str(boards.views[2].level())))
	is_equal(heard.slice(-7), [&"0", &"0", &"1", &"1", &"2", &"2", &"1"], "how much there is to see from further and further, and back")
	# Two tables full of the same discs take more room than there is at first
	sit_at("connectFour", range(35).map(func(i: int) -> Dictionary: return { from = null, to = i }))
	settle(1)

# Whatever cell is in the middle of the picture is the one that's pointed at
func points() -> void:
	for game in BoardGames.GAMES:
		sit_at(game)
		settle(2)
		for seat in 2:
			var view := boards.views[2]
			camera.global_transform = view.view_from(seat, camera, 0.86)
			var rules := view.play.rules
			for cell in rules.columns * rules.rows:
				# A piece in front hides those behind it
				if game == "chess" or game == "checkers": if cell % 8 != 3 or view._cells[cell] == "." and not cell in [27, 35]: continue
				var spot := view.board * BoardSizes.spot_of(game, cell)
				var got := view.cell_at(camera.position, camera.position.direction_to(spot))
				if game == "connectFour": is_equal(got % 7, cell % 7, "%s: column of %d" % [game, cell])
				else: is_equal(got, cell, "%s: from seat %d" % [game, seat])
				is_true(camera.is_position_in_frustum(spot), "%s: cell %d is in the picture" % [game, cell])

# The camera leaves out what's closest to it, further so from high up. Over a board that would be all of it.
func is_in_front() -> void:
	var orbit := OrbitCamera.new()
	root.add_child(orbit)
	orbit.pitch = 1.0
	orbit.snap(Vector3(0, GROUND + 1, 0))
	for i in 2: orbit.follow(Vector3(0, GROUND + 1, 0), STEP)
	is_true(orbit.camera.near > OrbitCamera.NEAR, "leaves out more from high up")
	orbit.gets_closer = true
	orbit.follow(Vector3(0, GROUND + 1, 0), STEP)
	is_near(orbit.camera.near, OrbitCamera.NEAR, "and less over a board", 0.0001)
	for game in BoardGames.GAMES:
		sit_at(game)
		var view := boards.views[2]
		for seat in 2:
			var from := view.view_from(seat, camera, 0.86)
			for side: float in [-0.5, 0.5]:
				var closest := view.root * Vector3(side * TableRules.TABLE.half, BoardSizes.TOP + (0.6 if view.stands() else 0.0), (-1 if seat == 1 else 1) * (BoardSizes.RACK.thick / 2.0 if view.stands() else TableRules.TABLE.depth))
				is_true((from.affine_inverse() * closest).z < -orbit.camera.near, "%s: all of it is in front of the camera" % game)
	orbit.queue_free()

func sits_down() -> void:
	sit_at("chess", null, { seats = [null, BEN] })
	var at_table := AtTable.new(session)
	at_table.settle(boards)
	var told: Array[Dictionary] = []
	at_table.changed.connect(func(board: Dictionary) -> void: told.append(board))
	var view := boards.views[2]
	is_equal(at_table.find_seat(Vector3(0, GROUND, 0)), {}, "too far away")
	var from := view.root * Vector3(0.3, 0, -1.5)
	var seat := at_table.find_seat(from)
	is_equal([seat.at, seat.seat, seat.other, seat.game], [2, 0, BEN, "chess"], "the only free seat")
	is_equal(at_table.way_to(seat, from).size(), 2, "around the table")
	is_equal(at_table.way_to(seat, view.root * Vector3(0, 0, 1.4)).size(), 1, "right behind it")
	is_true(not at_table.sits, "stands")
	var body := Body.new()
	var behind := at_table.way_to(seat, from)[1]
	body.x = behind.x
	body.y = GROUND
	body.z = behind.y
	session.updates.set_table(2, TableRules.empty_table("chess").merged({ seats = [ANN, BEN], moves = [] }, true))
	boards.set_table(2, session.tables[2])
	at_table.check(2, Vector3(body.x, body.y, body.z))
	is_true(at_table.sits and not at_table.is_settled, "on the way onto the bench")
	var yaw := 0.0
	var arrived := 0
	for i in 60:
		var kept := at_table.keep(body, yaw, STEP, false)
		yaw = kept.yaw
		arrived += int(kept.arrived)
	is_equal(arrived, 1, "sits down once")
	is_near(body.y, GROUND + 0.24, "on the bench", 0.001)
	is_true(at_table.is_settled and at_table.wants_panel and absf(angle_difference(yaw, seat.yaw)) < 0.01, "looks at the board")
	is_true(not at_table.input(click(Vector2.ZERO, true)), "a click while the camera is still elsewhere isn't for the board")
	settle(2)
	for i in 60:
		camera.global_transform = Transform3D(Basis(), Vector3(0, 5, 0))
		at_table.look(STEP, false, camera)
	is_true(at_table.leans and at_table.is_inside and at_table.needs_cursor, "leans over it")
	is_equal([told.size(), told[-1].turn, told[-1].looks, told[-1].promotes, told[-1].other], [1, "mine", "board", "", BEN], "what the panel shows")
	# The picture is moved over to make room for the panel
	var high := 2.0 * camera.near * tan(deg_to_rad(camera.fov / 2.0))
	camera.set_frustum(high, Vector2(0, -high / 6.0), camera.near, camera.far)
	# With the mouse: picked up, and put down there
	session.sent.clear()
	for cell: int in [12, 28]:
		var spot := camera.unproject_position(view.board * BoardSizes.spot_of("chess", cell))
		var motion := InputEventMouseMotion.new()
		motion.position = spot
		is_true(at_table.input(motion), "the mouse is for the board")
		at_table.input(click(spot, true))
		at_table.input(click(spot, false))
	is_equal(session.sent, [{ type = "play", move = move(12, 28), at = 0 }], "a move with two clicks")
	# Clicks where nothing can be done are heard, but don't rattle
	var refused: Array[float] = []
	var hears := func(sound: StringName, volume: float, _pitch: float, _place: Variant) -> void: if sound == &"wrong": refused.append(volume)
	Sounds.the().played.connect(hears)
	for wait: int in [0, 0, AtTable.REFUSED_APART]:
		at_table._refused_at -= wait
		Sounds.the()._others_at.clear()
		Sounds.the()._own_at.clear()
		at_table.input(click(camera.unproject_position(view.board * BoardSizes.spot_of("chess", 36)), true))
	Sounds.the().played.disconnect(hears)
	is_equal(refused, [AtTable.REFUSED, AtTable.REFUSED], "twice, for three of them")
	# With a finger that drags it there
	session.sent.clear()
	at_table.input(touch(camera.unproject_position(view.board * BoardSizes.spot_of("chess", 11)), true))
	is_true(at_table.choice.holds(), "picked up right away")
	at_table.input(touch(camera.unproject_position(view.board * BoardSizes.spot_of("chess", 27)), false))
	is_equal(session.sent, [{ type = "play", move = move(11, 27), at = 0 }], "a move with a finger")
	# Around, and back to the board
	at_table.next()
	at_table.look(STEP, false, camera)
	is_true(not at_table.leans and told[-1].looks == "around", "looks around")
	at_table.next()
	session.sent.clear()
	at_table.keep(body, yaw, STEP, false, Vector2(0, -1))
	at_table.keep(body, yaw, STEP, false, Vector2(0, -1))
	is_equal(at_table.choice.cursor, 36, "one cell at a time")
	at_table.keep(body, yaw, STEP, false)
	# Keys that are still held when it ends don't mean to get up
	session.updates.set_table(2, session.tables[2].state.merged({ ended = { winner = 0, how = "played" } }, true))
	boards.set_table(2, session.tables[2])
	at_table.check(2, Vector3.ZERO)
	at_table.keep(body, yaw, STEP, false, Vector2(1, 0))
	is_equal(session.sent, [], "stays while a key is held")
	# The camera lets go of the board to see who they played with, and what to do next can still be clicked
	var friends: Array[Vector3] = []
	at_table.lifted.connect(func(friend: Vector3) -> void: friends.append(friend))
	at_table.next()
	session.sent.clear()
	is_true(at_table.wants_panel, "still sees how it ended")
	for i in 120: at_table.look(STEP, false, camera)
	is_true(at_table.leans and not friends, "for as long as it takes to understand a checkmate")
	for i in 90: at_table.look(STEP, false, camera)
	is_equal(friends, [TableRules.seat_at(view.root.origin, view.table.rotation, 1).place] as Array[Vector3], "lets go once, for the other one")
	is_true(not at_table.leans and not at_table.has_camera and at_table.needs_cursor, "no longer over the board")
	at_table.next()
	at_table.keep(body, yaw, STEP, false)
	at_table.keep(body, yaw, STEP, false, Vector2(1, 0))
	is_equal(session.sent, [{ type = "next-game", game = "chess" }, { type = "get-up" }], "plays again, or gets up")
	session.updates.set_table(2, session.tables[2].state.merged({ seats = [null, BEN], moves = null }, true))
	boards.set_table(2, session.tables[2])
	at_table.check(2, Vector3(body.x, body.y, body.z))
	for i in 60: at_table.keep(body, yaw, STEP, false)
	is_true(not at_table.sits and body.grounded, "stands again")
	is_near(Vector2(body.x, body.z).distance_to(behind), 0, "behind the bench", 0.001)
	for i in 60: at_table.look(STEP, false, camera)
	is_true(told[-1].is_empty() and not at_table.is_inside, "nothing to show")

func click(at: Vector2, is_down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = is_down
	return event

func touch(at: Vector2, is_down: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = is_down
	return event

# Through the state the server sends. Whoever left or was too slow isn't in it anymore.
func who_hears_the_end() -> void:
	for one: Array in [
		[0, "played", [ANN, BEN], &"won", &"over"], [null, "played", [ANN, BEN], &"over", &"over"], [1, "gaveUp", [ANN, BEN], &"over", &"won"],
		[0, "left", [ANN, null], &"over", &""], [1, "slow", [null, BEN], &"over", &"won"],
	]:
		sit_at("ticTacToe")
		var state: Dictionary = session.tables[2].state.merged({ seats = one[2], ended = { winner = one[0], how = one[1] } }, true)
		is_equal([boards.end_for(ANN, 2, state), boards.end_for(BEN, 2, state), boards.end_for("cleo", 2, state)], [one[3], one[4], &""], "%s, %s: Ann, Ben and someone who watches" % [one[0], one[1]])
		is_equal(boards.end_for(ANN, 2, session.tables[2].state), &"", "not before that")
		session.updates.set_table(2, state)
		boards.set_table(2, session.tables[2])
		is_equal([boards.end_for(ANN, 2, state), boards.end_for(BEN, 2, state)], [&"", &""], "and only once")

# The last piece lands first, wherever the camera is, and whether it goes there from another cell, is put there or falls
func heard_once_it_lands() -> void:
	for one: Array in [["ticTacToe", { from = null, to = 2 }], ["connectFour", { from = null, to = 0 }], ["chess", move(12, 28)]]:
		sit_at(one[0])
		settle(2)
		heard.clear()
		play(one[1])
		boards.once_landed(2, func() -> void: heard.append(&"over"))
		is_equal(heard, [], "%s: not while it's in the air" % one[0])
		settle(2)
		is_equal([heard.find(&"over"), heard.count(&"over")], [1, 1], "%s: right after it's there: %s" % [one[0], heard])
		boards.once_landed(2, func() -> void: heard.append(&"now"))
		is_equal(heard.back(), &"now", "%s: at once without anything on its way" % one[0])
	sit_at("chess")
	settle(2)
	play(move(12, 28))
	heard.clear()
	boards.once_landed(2, func() -> void: heard.append(&"over"))
	camera.position = Vector3(0, 60, 0)
	boards.update(STEP, camera)
	is_equal(heard, [&"over"], "nobody waits for a piece they can't see")
	play(move(52, 36))
	boards.once_landed(2, func() -> void: heard.append(&"now"))
	is_equal(heard, [&"over", &"now"], "nor for one they never saw")

func how_it_ends() -> void:
	var line := [0, 3, 1, 4].map(func(to: int) -> Dictionary: return { from = null, to = to })
	sit_at("ticTacToe", line)
	play({ from = null, to = 2 })
	is_equal(boards.views[2].marked, [0, 1, 2], "the three that won")
	var ended: Dictionary = session.tables[2].state.merged({ ended = { winner = 0, how = "played" } }, true)
	is_true(not boards.has_ended(2), "goes on until the server says so")
	session.updates.set_table(2, ended)
	boards.set_table(2, session.tables[2])
	is_true(boards.has_ended(2), "it's over")
	settle(2)
	is_equal(drawn(), 5, "they are all still there")
	sit_at("ticTacToe")
	is_equal(boards.views[2].would_put(), false, "nobody points")
	BoardChoice.new(boards, ANN).steer(0, 0)
	is_true(boards.views[2].would_put(), "what would be put there")
	settle(0.1)
	is_true(boards.ghost.visible, "is seen")
