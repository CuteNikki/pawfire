class_name BoardView
extends RefCounted
# What's on one table, which everyone sees (board-view.ts of Pawfire). The pieces themselves are in a PieceSet, along with those of
# all other tables, and this says where each of them is. Only those that move are worked on.

# A piece was put down there, in the world: &"put", &"takes" for one that takes another, or &"falls" in a rack
signal piece_moved(at: Vector3, how: StringName)
# The piece of the last move is where it goes, whether anyone could see it or not
signal landed

# How much of a table there is to see: nothing on it, simple pieces, or all of it
enum { NOTHING, COARSE, FINE }

# How long a piece is on its way, in seconds, and how high it's lifted over the others, in metres
const MOVES := { seconds = 0.42, high = 0.09 }
# How far above its place a new one starts, how fast it falls, and how much of that is left after it bounced
const FALLS := { above = 0.16, gravity = 5.5, bounces = 0.22 }
# How fast it has to fall to be heard, and from when on it lies still, in m/s
const HEARD := 0.4
const STILL := 0.15
# All at once at the beginning, one row after the other: how much higher the next one starts, for whoever begins and the other one
const WAVE := [0.0096, 0.012]
# How long one takes to be gone, in seconds, and which part of the way of the one that takes it is over by then
const GOES := 0.28
const GOES_AFTER := 0.7
# How high the piece in someone's paw is, in metres
const HELD := 0.035
# How those that won hop
const HOPS := { high = 0.03, speed = 7.0, apart = 0.7 }
# How long another board takes to be there, in seconds, how big it is at first, and how much too big it gets
const GROWS := 0.3
const GROWN := 0.6
const BULGE := 0.05
# Not every one of those that are put there at once is heard, in seconds
const APART := 0.05
# How the camera looks at a board, in radians from above the horizon, and how much more than the board it shows
const VIEW := { flat = 0.95, rack = 0.42, around = 1.2 }
# Marks are this far above their cell, and each a hair above the one before, in metres
const ABOVE := { flat = 0.0012, flat_each = 0.0003, rack = 0.006, rack_each = 0.0002 }
# How much of the widest part of a piece counts for pointing at it: most are only that wide at their foot
const POINTED := 0.5

class Piece:
	var letter: String
	var cell: int
	# Which shape it has, and its place among those, or -1 while it isn't drawn
	var kind := ""
	var place := -1
	# How far it is from its middle to what counts for pointing at it, and how high it is
	var wide: float
	var high: float
	# Where it is on the board, and how big
	var at: Vector3
	var size := 1.0
	# On its way from there, for so many seconds by now
	var is_on_its_way := false
	var from: Vector3
	var time := 0.0
	# Falling down to its place, as far above it and as fast as this
	var above := 0.0
	var speed := 0.0

var table: Prop
# Where the table is, and the same turned to the side of whoever began
var root: Transform3D
var board: Transform3D
var game: String
# See TableRules
var state := {}
var play: BoardMatch
# The cells to look at: those that won, or a king in danger
var marked: Array[int] = []
var marks: Array[BoardMarks.Mark] = []
var has_new_marks := true
# What the player could do: the cell they point at and the one they picked, or -1, and where that can go
var cursor := -1
var picked := -1
var targets: Array[int] = []

var _pieces: PieceSet
var _top := MeshInstance3D.new()
var _shadow := MeshInstance3D.new()
var _level := NOTHING
var _own: Array[Piece] = []
var _moving: Array[Piece] = []
var _gone: Array[Piece] = []
# How far the game was that is on the board now, or -1 for none
var _known := -1
var _cells := ""
var _takes := false
# The piece of the last move, until it's there
var _comes: Piece = null
# For how long another board has been there
var _changed := INF
var _time := 0.0
var _told := -INF

func _init(its_table: Prop, parent: Node3D, pieces: PieceSet) -> void:
	table = its_table
	_pieces = pieces
	game = TableRules.first_game(table.shape)
	root = Transform3D(Basis(Vector3.UP, table.rotation), Vector3(table.x, table.y, table.z))
	board = root
	_top.material_override = pieces.paint
	_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_top.transform = root
	parent.add_child(_top)
	# Only a rack is high enough for a shadow that anyone would miss
	_shadow.mesh = pieces.shapes.meshes["connectFour shadow"]
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_top.add_child(_shadow)
	_show_top()

# The middle of the board, in the world
func middle() -> Vector3: return root * Vector3(0, BoardSizes.TOP, 0)

func stands() -> bool: return BoardSizes.stands(game)

func is_known() -> bool: return not state.is_empty()

func is_over() -> bool: return play != null and play.is_over()

# Which seat someone has there, or -1
func seat_of(id: String) -> int: return state.seats.find(id) if state else -1

func is_turn_of(seat: int) -> bool:
	if not state or play == null or play.is_over() or state.ended != null: return false
	return (play.position.turn == 0) == (seat == int(state.first))

# What's going on there now, as an entry of `Session.tables`. If that's one move more than before, the piece goes there.
func set_table(entry: Dictionary) -> void:
	if not entry.state: return
	var before := state
	state = entry.state
	if state.game != game: _change(state.game)
	var is_same_game: bool = before and before.first == state.first and _known >= 0
	var known := _known
	play = entry.match
	_known = play.moves.size() if play else -1
	var cells: String = play.position.cells if play else ""
	if is_same_game and _known == known and cells == _cells:
		_mark()
		return
	_cells = cells
	board = root * Transform3D(Basis(Vector3.UP, PI if int(state.first) == 1 else 0.0), Vector3.ZERO)
	_lay(play.moves[-1] if is_same_game and _known == known + 1 else {})

# Puts another board on the table. The pieces of the last one go along with it.
func _change(to: String) -> void:
	for piece: Piece in _own + _gone: _hide(piece)
	_own.clear()
	_gone.clear()
	_moving.clear()
	_land()
	game = to
	_known = -1
	_cells = ""
	_changed = 0
	_show_top()

func _show_top() -> void:
	_top.mesh = _pieces.shapes.shape(game, "board", _level == FINE)
	_shadow.visible = stands()

# Whether the piece of the last move is still on its way, for someone who can see it
func is_landing() -> bool: return _comes != null and _level != NOTHING

func _land() -> void:
	if not _comes: return
	_comes = null
	landed.emit()

# Puts all pieces where they are now, with the same ones going there from where they were. Without a move, all are new.
func _lay(move: Dictionary) -> void:
	_land()
	marked = play.rules.marked(play.position) if play else ([] as Array[int])
	# Those that haven't found their place yet, by the cell they were on
	var free: Dictionary[int, Piece] = {}
	for piece in _own: free[piece.cell] = piece
	var wanted := PackedInt32Array()
	_own = []
	for cell in _cells.length():
		if _cells[cell] == BoardRules.EMPTY: continue
		if free.has(cell) and free[cell].letter == _cells[cell]:
			_own.append(free[cell])
			free.erase(cell)
		else: wanted.append(cell)
	var is_new := false
	for cell in wanted:
		var letter := _cells[cell]
		var from := -1
		if move:
			# What became a king or a queen is still the one that moved there
			if move.from != null and int(move.to) == cell and free.has(int(move.from)): from = int(move.from)
			else: for other in free: if from < 0 and free[other].letter == letter: from = other
		if from >= 0:
			var moved := free[from]
			free.erase(from)
			if moved.letter != letter: _become(moved, letter)
			moved.cell = cell
			moved.from = moved.at
			moved.time = 0
			moved.is_on_its_way = true
			_own.append(moved)
		else:
			is_new = true
			_own.append(_new_piece(letter, cell, not move))
		if move and int(move.to) == cell: _comes = _own[-1]
	for piece: Piece in free.values():
		piece.time = 0
		_gone.append(piece)
	if move and not is_new: _takes = free.size() > 0
	_moving = _own.duplicate()
	for piece in _own:
		_show_piece(piece)
		_put(piece)
	_mark()

func _become(piece: Piece, letter: String) -> void:
	_hide(piece)
	piece.letter = letter
	var box := _pieces.shapes.shape(game, BoardSizes.shape_of(game, letter), false).get_aabb()
	piece.wide = box.size.x / 2 * POINTED
	# Their tops are round
	piece.high = box.end.y - piece.wide / 2

func _new_piece(letter: String, cell: int, is_one_of_many: bool) -> Piece:
	var piece := Piece.new()
	var rules := BoardGames.rules_of(game)
	_become(piece, letter)
	piece.cell = cell
	piece.above = FALLS.above
	# Discs come in at the top of the rack
	if stands(): piece.above = BoardSizes.spot_of(game, rules.columns * rules.rows).y - BoardSizes.spot_of(game, cell).y
	@warning_ignore("integer_division")
	if is_one_of_many: piece.above += (cell / rules.columns + cell % rules.columns) * WAVE[BoardRules.side_of(letter)]
	piece.at = BoardSizes.spot_of(game, cell) + Vector3.UP * piece.above
	return piece

func _show_piece(piece: Piece) -> void:
	if piece.place >= 0 or _level == NOTHING: return
	piece.kind = "%s %s %s" % [game, BoardSizes.shape_of(game, piece.letter), "fine" if _level == FINE else "coarse"]
	piece.place = _pieces.take(piece.kind, BoardSizes.color_of(game, piece.letter))

func _hide(piece: Piece) -> void:
	if piece.place >= 0: _pieces.free_place(piece.kind, piece.place)
	piece.place = -1

func _put(piece: Piece) -> void:
	if piece.place < 0: return
	# Each side's horses look at the other side
	var turn := PI if game == "chess" and BoardRules.side_of(piece.letter) == 1 else 0.0
	_pieces.put(piece.kind, piece.place, board * Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * piece.size), piece.at))

# How much there is to see from where the camera is
func set_level(level: int) -> void:
	if level == _level: return
	_level = level
	for piece: Piece in _own + _gone:
		_hide(piece)
		_show_piece(piece)
		_put(piece)
	if _level == NOTHING: _land()
	_show_top()
	has_new_marks = true

func level() -> int: return _level

# Shows what the player could do, or nothing without anything
func show(new_cursor := -1, new_picked := -1, new_targets: Array[int] = []) -> void:
	if new_cursor == cursor and new_picked == picked and new_targets == targets: return
	var before := picked
	cursor = new_cursor
	picked = new_picked
	targets = new_targets
	if before != picked:
		for piece in _own: if piece.cell in [before, picked] and not piece in _moving: _moving.append(piece)
	_mark()

# Whether a new piece would go where the player points
func would_put() -> bool:
	if play == null or cursor < 0: return false
	for move in play.options: if move.from == null and move.to == cursor: return true
	return false

func _mark() -> void:
	marks = []
	has_new_marks = true
	if play == null: return
	var has_won := play.is_over() and not _is_chess()
	if not stands() and play.moves:
		var last := play.moves[-1]
		for cell: Variant in [last.from, last.to]: if cell != null and not int(cell) in marked: _add_mark(int(cell), &"last")
	for cell in marked: _add_mark(cell, &"won" if has_won else &"marked", &"ring" if stands() else &"square")
	if picked >= 0: _add_mark(picked, &"picked")
	for cell in targets: _add_mark(cell, &"target", &"dot" if _cells[cell] == BoardRules.EMPTY else &"ring")
	if cursor >= 0 and not stands(): _add_mark(cursor, &"cursor")

func _add_mark(cell: int, tint: StringName, form := &"square") -> void:
	var size: float = BoardSizes.CELLS[game]
	# Those in the rack are seen from both sides
	for side: int in ([-1, 1] if stands() else [0]):
		var mark := BoardMarks.Mark.new()
		var spot := BoardSizes.spot_of(game, cell)
		var basis := Basis.from_scale(Vector3.ONE * size)
		if side: spot.z = side * (BoardSizes.RACK.thick / 2 + ABOVE.rack + marks.size() * ABOVE.rack_each)
		else:
			basis = Basis(Vector3.RIGHT, -PI / 2) * basis
			spot.y += ABOVE.flat + marks.size() * ABOVE.flat_each
		mark.tint = tint
		mark.form = (BoardMarks.STANDING_FORMS if side else BoardMarks.FORMS)[form]
		mark.at = board * Transform3D(basis, spot)
		marks.append(mark)

func _is_chess() -> bool: return play.position.has("castles")

func update(seconds: float) -> void:
	if _changed < GROWS:
		_changed += seconds
		var part := clampf(_changed / GROWS, 0, 1)
		# Out of the top of the table, a little too far, and back
		var size: float = 1 + (GROWN - 1) * (1 - part) ** 2 + sin(part * PI) * BULGE
		var high: float = TableRules.TABLE.height
		_top.transform = root * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(0, high * (1 - size), 0))
	if _level == NOTHING: return
	_time += seconds
	for i in range(_moving.size() - 1, -1, -1):
		var piece := _moving[i]
		if not _move(piece, seconds): _moving.remove_at(i)
		_put(piece)
	if is_over() and not stands() and not _is_chess(): _hop()
	for i in range(_gone.size() - 1, -1, -1):
		var piece := _gone[i]
		piece.time += seconds
		# Until whoever takes it is there
		var part: float = clampf((piece.time - MOVES.seconds * GOES_AFTER) / GOES, 0, 1)
		if part == 0: continue
		piece.size = 1 - part * part
		_put(piece)
		if part < 1: continue
		_hide(piece)
		_gone.remove_at(i)

# Whether it goes on after that
func _move(piece: Piece, seconds: float) -> bool:
	var spot := BoardSizes.spot_of(game, piece.cell)
	piece.time += seconds
	if piece.is_on_its_way:
		var part: float = minf(1, piece.time / MOVES.seconds)
		piece.at = piece.from.lerp(spot, smoother(part)) + Vector3.UP * sin(part * PI) * MOVES.high
		if part < 1: return true
		piece.is_on_its_way = false
		piece.above = 0
		piece.speed = 0
		_tell(spot, _takes)
		_takes = false
		if piece == _comes: _land()
	if piece.above > 0 or piece.speed != 0:
		piece.speed += FALLS.gravity * seconds
		piece.above -= piece.speed * seconds
		if piece.above <= 0:
			if piece.speed > HEARD: _tell(spot, false)
			if piece == _comes: _land()
			piece.speed *= -FALLS.bounces
			piece.above = 0
			if absf(piece.speed) < STILL: piece.speed = 0
	piece.at = spot + Vector3.UP * (piece.above + (HELD if piece.cell == picked else 0.0))
	return piece.above > 0 or piece.speed != 0

func _hop() -> void:
	for piece in _own:
		var which := marked.find(piece.cell)
		if which < 0 or piece in _moving: continue
		piece.at = BoardSizes.spot_of(game, piece.cell) + Vector3.UP * absf(sin(_time * HOPS.speed - which * HOPS.apart)) * HOPS.high
		_put(piece)

func _tell(spot: Vector3, takes: bool) -> void:
	if _time - _told < APART: return
	_told = _time
	piece_moved.emit(board * spot, &"falls" if stands() else (&"takes" if takes else &"put"))

# The cell someone points at, on the board or on a piece that stands there, or -1
func cell_at(from: Vector3, way: Vector3) -> int:
	if play == null: return -1
	var rules := play.rules
	var size: float = BoardSizes.CELLS[game]
	var inverse := board.affine_inverse()
	from = inverse * from
	way = inverse.basis * way
	if not stands():
		var closest := INF
		var found := -1
		for piece in _own:
			var away := _through(from - piece.at, way, piece.wide, piece.high)
			if away >= closest: continue
			closest = away
			found = piece.cell
		if found >= 0: return found
	var hit: Variant = Plane(Vector3.BACK if stands() else Vector3.UP, BoardSizes.spot_of(game, 0)).intersects_ray(from, way)
	if hit == null: return -1
	var column := floori(hit.x / size + rules.columns / 2.0)
	if column < 0 or column >= rules.columns: return -1
	if stands():
		# Anywhere above or below it means that column
		for move in play.options: if int(move.to) % rules.columns == column: return move.to
		# A full one, where nothing goes
		return column
	var row := floori(rules.rows / 2.0 - hit.z / size)
	return -1 if row < 0 or row >= rules.rows else row * rules.columns + column

# How far away a post is that stands at 0, or INF if it's not in the way
static func _through(from: Vector3, way: Vector3, radius: float, high: float) -> float:
	var a := way.x * way.x + way.z * way.z
	if a == 0 or way.y == 0: return INF
	var b := from.x * way.x + from.z * way.z
	var root_of := b * b - a * (from.x * from.x + from.z * from.z - radius * radius)
	if root_of < 0: return INF
	var ends := [-from.y / way.y, (high - from.y) / way.y]
	var enters := maxf((-b - sqrt(root_of)) / a, ends.min())
	var leaves := minf((-b + sqrt(root_of)) / a, ends.max())
	return enters if enters <= leaves and leaves > 0 else INF

# Where the camera is to see all of the board from a seat, in that share of the picture's height
func view_from(seat: int, camera: Camera3D, free: float) -> Transform3D:
	var rules := BoardGames.rules_of(game)
	var size: float = BoardSizes.CELLS[game]
	var wide := rules.columns * size
	var deep := rules.rows * size
	var pitch: float = VIEW.rack if stands() else VIEW.flat
	# How high the board is in the picture
	var high := deep * (cos(pitch) if stands() else sin(pitch))
	var lens := camera.get_camera_projection()
	var away: float = maxf(high / free * lens.y.y, wide * lens.x.x) / 2 * VIEW.around + deep / 2 * cos(pitch)
	var side := -1 if seat == 1 else 1
	var target := Vector3(0, TableRules.TABLE.height + BoardSizes.RACK.feet + deep / 2 if stands() else BoardSizes.TOP, 0)
	var place := target + Vector3(0, sin(pitch), side * cos(pitch)) * away
	return Transform3D(Basis.looking_at(root.basis * (target - place)), root * place)

static func smoother(part: float) -> float: return part * part * part * (part * (part * 6 - 15) + 10)
