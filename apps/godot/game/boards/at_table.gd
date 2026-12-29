class_name AtTable
extends RefCounted
# The player at a table: how they sit down and get up, what they point at, and the camera that looks at the board (at-table.ts of
# Pawfire). What it tells the server goes through the Session.
#
# To use: `settle` on an island once its boards are there. Then, for every frame while the player plays: `keep` instead of walking while `sits`, and `look` once the camera is where it
# would be otherwise. `check` after a table has changed, once `Boards.set_table` knows, and `input` for clicks and fingers.

# What there is to show around the board is something else now: what `Session.play_of` says, and
#   promotes: what their pawn becomes if they press the key for it, while they have to say so, or ""
#   looks: "board" or "around"
# Empty if they don't sit at one.
signal changed(board: Dictionary)
# The camera leaves the board after a game, for a look at whoever they played with, who sits there
signal lifted(friend: Vector3)

# From how far away someone can go to a table, from its middle, and how far above or below it, in metres
const NEAR := { away = 2.1, high = 0.6 }
# Where someone stands before they sit down, and where they go around the table, from its middle, in metres
const BEHIND := 1.24
const CORNER := 0.95
# The hop onto the bench: how long it takes, more for every metre, in seconds, and how high it goes, in metres
const HOP := { seconds = 0.36, further = 0.12, high = 0.26 }
const TURNS := 14.0
# How long the camera takes to lean over the board, in seconds, from where on the player's own body is in its way, and from where
# on the board has the mouse and the fingers for itself
const LEAN := { seconds = 0.9, inside = 0.55, points = 0.5 }
# How long it stays on the board once a game is over, in seconds: long enough to see how, if that was on the board
const SEES_END := 2.5
const SEES_NOTHING := 0.6
# The room at the bottom of the screen for what's going on, in pixels of the interface. The picture moves up by half of that while
# `wants_panel`.
const PANEL := 100.0
# How far a direction has to be held for the next cell, and how long until the one after that, in seconds
const STEER := { pushed = 0.5, first = 0.32, next = 0.13 }
# How loud it is for the player if they can't do anything where they pick, and how soon again, in ms
const REFUSED := 0.5
const REFUSED_APART := 500

var boards: Boards
var session: Session
# What they point at and hold. Nothing before there are boards.
var choice: BoardChoice

# Whether they sit at one, or are about to
var sits: bool:
	get: return not _seated.is_empty() or not _hop.is_empty()
# Whether they are on the bench
var is_settled: bool:
	get: return not _seated.is_empty() and _hop.is_empty()
# Whether the camera looks at the board, or is on its way there: the picture makes room for the panel
var wants_panel: bool:
	get: return is_settled and not _looks_around and not _is_lifted and boards.views[_seated.table].play != null
# Whether the camera is anywhere else than where the player has it
var has_camera: bool:
	get: return wants_panel or _leaning > 0
# Whether the camera looks at the board, which has the mouse and the fingers for itself then
var leans: bool:
	get: return wants_panel and _leaning > LEAN.points
# Whether the player's own body would be in the picture
var is_inside: bool:
	get: return _leaning > LEAN.inside
# Whether there has to be a cursor to point with
var needs_cursor := false

# { table, seat }, and on the way onto the bench or off it: { from, to, yaw, sits, time, lasts }
var _seated := {}
var _hop := {}
var _looks_around := false
# Whether they saw this game going on, how long it has been over, in seconds, and whether the camera has left the board for that
var _was_on := false
var _over_for := 0.0
var _is_lifted := false
# How much the camera leans over the board, from 0 to 1, and to where
var _leaning := 0.0
var _view := Transform3D.IDENTITY
var _camera: Camera3D
# Whether all keys were let go of since the game ended, as those who still press them don't mean to get up
var _has_rested := false
var _wait := 0.0
var _shown := {}
var _is_told := false
# Where a finger or a button of the mouse went down
var _pressed := -1
# When the last sound was that they can't do anything there, in ms
var _refused_at := -REFUSED_APART

func _init(its_session: Session) -> void: session = its_session

# On another island, where they stand at first
func settle(its_boards: Boards) -> void:
	boards = its_boards
	choice = BoardChoice.new(boards)
	forget()

# How much room there has to be at the bottom, in pixels of the interface
func panel() -> float: return PANEL

# The closest seat someone could take, or empty: { at: the number of its table, seat, table: the Prop, yaw: which way they look
# there, game: the one that's on it, which is what whoever sits there wants to play, other: the id of who sits there already, or null }
func find_seat(at: Vector3) -> Dictionary:
	var best := {}
	var least: float = NEAR.away
	if not boards: return best
	for table in boards.views.size():
		var view := boards.views[table]
		var away := Vector2(view.table.x - at.x, view.table.z - at.z).length()
		if away >= least or absf(view.table.y - at.y) >= NEAR.high or not view.is_known(): continue
		var seat := -1
		var closest := INF
		var faces := 0.0
		for one in TableRules.SEATS:
			if view.state.seats[one] != null: continue
			var spot := TableRules.seat_at(view.root.origin, view.table.rotation, one)
			var far := Vector2(spot.place.x - at.x, spot.place.z - at.z).length()
			if far >= closest: continue
			closest = far
			seat = one
			faces = spot.yaw
		if seat < 0: continue
		least = away
		best = { at = table, seat = seat, table = view.table, yaw = faces, game = view.game, other = view.state.seats[TableRules.other_seat(seat)] }
	return best

# The spots to walk to, one after the other, to sit down there: straight behind the bench, or around the table
func way_to(seat: Dictionary, from: Vector3) -> Array[Vector2]:
	var root := boards.views[seat.at].root
	var side := -1 if seat.seat == 1 else 1
	var bench: float = TableRules.TABLE.bench.to
	var spot := root.affine_inverse() * from
	var way: Array[Vector2] = [_flat(root * Vector3(0, 0, side * BEHIND))]
	if spot.z * side <= bench: way.push_front(_flat(root * Vector3(-CORNER if spot.x < 0 else CORNER, 0, side * bench)))
	return way

static func _flat(at: Vector3) -> Vector2: return Vector2(at.x, at.z)

# After something has changed at a table: sits down or gets up, whatever the server says. `at` is where the player is.
func check(table: int, at: Vector3) -> void:
	if not boards: return
	choice.who = session.you
	var found := boards.seat_of(session.you)
	if found and not _seated:
		var view := boards.views[found.table]
		_seated = { table = found.table, seat = found.seat }
		_looks_around = false
		var spot := TableRules.seat_at(view.root.origin, view.table.rotation, found.seat)
		_start(at, spot.place, spot.yaw, true)
		_refresh()
	elif not found and _seated and _seated.table == table:
		var view := boards.views[table]
		var side := -1 if _seated.seat == 1 else 1
		var to := view.root * Vector3(0, 0, side * BEHIND)
		to.y = boards.land.floor_height(to.x, to.z)
		var faces: float = TableRules.seat_at(view.root.origin, view.table.rotation, _seated.seat).yaw
		_seated = {}
		_start(at, to, faces, false)
		_refresh()
	elif _seated and _seated.table == table: _refresh()

func _start(from: Vector3, to: Vector3, yaw: float, will_sit: bool) -> void:
	_hop = { from = from, to = to, yaw = yaw, sits = will_sit, time = 0.0, lasts = HOP.seconds + from.distance_to(to) * HOP.further }

func _refresh() -> void:
	if choice: choice.refresh()
	_is_told = false

# They are somewhere else all of a sudden, such as after they come back without their seat
func forget() -> void:
	_seated = {}
	_hop = {}
	if choice: choice.who = session.you
	_refresh()

# Back to the menu
func stop() -> void:
	forget()
	_leaning = 0
	needs_cursor = false
	_tell()

# Keeps the player on the bench, or on their way there, instead of walking. `wants_up` is whether jump was pressed since the last
# time, which also picks a piece, and `direction` the keys or the stick: x to the right, y towards the camera. Returns which way
# they look, and whether they just sat down: the camera goes behind them then.
func keep(body: Body, yaw: float, seconds: float, wants_up: bool, direction := Vector2.ZERO) -> Dictionary:
	if not _hop:
		_steer(wants_up, direction, seconds)
		return { yaw = yaw, arrived = false }
	_hop.time += seconds
	var hop := _hop
	var part := minf(1, hop.time / hop.lasts)
	var at: Vector3 = hop.from.lerp(hop.to, part)
	body.put(at + Vector3.UP * sin(part * PI) * HOP.high)
	body.grounded = part == 1
	if part == 1: _hop = {}
	return { yaw = yaw + angle_difference(yaw, hop.yaw) * (1 - exp(-TURNS * seconds)), arrived = part == 1 and hop.sits }

# Goes over the board with keys or a stick, or gets up where there's no game to lose
func _steer(wants_up: bool, direction: Vector2, seconds: float) -> void:
	var steers: bool = maxf(absf(direction.x), absf(direction.y)) > STEER.pushed
	# The server doesn't know yet that they are back
	if not _seated or session.you != choice.who or not boards.seat_of(session.you): return
	var view := boards.views[_seated.table]
	if view.play == null or view.play.is_over() or view.state.ended != null:
		if not steers: _has_rested = true
		if wants_up or (steers and _has_rested):
			_has_rested = false
			session.get_up()
		return
	_has_rested = false
	if _looks_around: return
	if wants_up: _pick(true)
	if not steers:
		_wait = 0
		return
	var is_first := _wait == 0
	_wait -= seconds
	if not is_first and _wait > 0: return
	_wait = STEER.first if is_first else STEER.next
	choice.steer(_step(direction.x, direction.y), -_step(direction.y, direction.x))
	_is_told = false

# One way at a time, except for those who mean both
static func _step(value: float, other: float) -> int: return signi(roundi(signf(value))) if absf(value) * 2 > absf(other) else 0

func _pick(with_keys: bool) -> void:
	_send(choice.pick(with_keys))
	var now := Time.get_ticks_msec()
	if not choice.is_refused or now - _refused_at < REFUSED_APART: return
	_refused_at = now
	Sounds.play(&"wrong", REFUSED)

func _send(move: Dictionary) -> void:
	_is_told = false
	if move: session.play(move)

# What a pawn becomes, "q", "r", "b" or "n", or "" to leave it where it was
func promote(into: String) -> void: _send(choice.promote(into))

# Asks for that game, while there's nobody to play with, or for after this one
func want(game: String) -> void: session.want_game(game)

# Looks at the board or around, or plays what the other one wants when it's over, or else the same again
func next() -> void:
	var play := session.play_of()
	if not play: return
	if play.outcome:
		var game: String = play.wants.theirs if play.wants.theirs else play.game
		if play.other and play.wants.mine != game: want(game)
	elif play.turn:
		_looks_around = not _looks_around
		_is_told = false

# Leans over the board, or back to where the camera is otherwise. After that has been put where it goes for this frame.
func look(seconds: float, is_posing: bool, camera: Camera3D) -> void:
	_camera = camera
	_see_end(seconds)
	var is_on := wants_panel and not is_posing
	# What to do next is still there to be clicked
	needs_cursor = is_on or (_is_lifted and is_settled and not is_posing)
	if is_on or _leaning > 0:
		_leaning = clampf(_leaning + (1 if is_on else -1) * seconds / LEAN.seconds, 0, 1)
		if _seated and boards.views[_seated.table].play:
			_view = boards.views[_seated.table].view_from(_seated.seat, camera, 1 - (PANEL + Ui.safe.y + Ui.safe.w) / camera.get_viewport().get_visible_rect().size.y)
		var part := BoardView.smoother(_leaning)
		var before := camera.global_transform
		var turned := before.basis.get_rotation_quaternion().slerp(_view.basis.get_rotation_quaternion(), part)
		camera.global_transform = Transform3D(Basis(turned), before.origin.lerp(_view.origin, part))
	_tell()

# Lets the camera go once a game is over, unless the other one has left, and has it back for the next one
func _see_end(seconds: float) -> void:
	var is_on: bool = is_settled and _shown.get("turn", "") != ""
	if is_on or not sits:
		_was_on = is_on
		_over_for = 0.0
		_is_lifted = false
		return
	if not _was_on or _is_lifted or not wants_panel or not _shown.get("outcome") or _shown.other == null: return
	_over_for += seconds
	if _over_for < (SEES_END if _shown.outcome.how == "played" else SEES_NOTHING): return
	_is_lifted = true
	var view := boards.views[_seated.table]
	lifted.emit(TableRules.seat_at(view.root.origin, view.table.rotation, TableRules.other_seat(_seated.seat)).place)

# Says what there is to show, whenever that's something else
func _tell() -> void:
	if _is_told: return
	_is_told = true
	var now := session.play_of() if sits else {}
	if now:
		now.promotes = choice.into if choice.promoting else ""
		now.looks = "around" if _looks_around else "board"
	if now == _shown: return
	_shown = now
	changed.emit(now)

# Clicks, fingers and the mouse over the board, in the pixels of the viewport. Returns whether it was for the board, which has all
# of them while the camera leans over it. Those that Godot makes out of the other kind are left out.
func input(event: InputEvent) -> bool:
	if not leans or not _camera: return false
	if not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag): return false
	if event.device == InputEvent.DEVICE_ID_EMULATION: return true
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if event is InputEventMouseMotion or event.index == 0: _point(event.position)
	elif event is InputEventScreenTouch and event.index == 0:
		if event.canceled: choice.point_at_nothing()
		else: _press(event.position, event.pressed)
		if not event.pressed: choice.point_at_nothing()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT: _press(event.position, event.pressed)
	return true

# The mouse has left the picture, or is over something else
func leave() -> void: if leans: choice.point_at_nothing()

# The engine's own rays go wrong once the picture is moved over, as it is for the panel (see `OrbitCamera.shift`)
func _point(at: Vector2) -> void:
	var share := at / _camera.get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE
	var seen := _camera.get_camera_projection().inverse() * Vector4(share.x, -share.y, 0, 1)
	var way := _camera.global_basis * (Vector3(seen.x, seen.y, seen.z) / seen.w)
	choice.point(_camera.global_position, way.normalized())

func _press(at: Vector2, is_down: bool) -> void:
	_point(at)
	if is_down:
		_pressed = choice.cursor
		# Pieces are picked up right away, and new ones put down once it's clear where
		if choice.moves(): _pick(false)
	# Either dragged there, or clicked one after the other
	elif not choice.moves() or (choice.holds() and choice.cursor != _pressed): _pick(false)
