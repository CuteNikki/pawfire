class_name Chess
extends BoardRules
# packages/shared/src/games/chess.ts. It gives the same moves in the same order, but works on the letters' numbers, with all ways
# from every cell worked out once: a phone has to catch up with a whole game when it comes to a camp.

const SIZE := 8
const CELLS := SIZE * SIZE
# So many moves without taking anything or moving a pawn is a draw
const QUIET := 100

# As the small letters' numbers
const PAWN := 112
const KNIGHT := 110
const BISHOP := 98
const ROOK := 114
const QUEEN := 113
const KING := 107

const STRAIGHT: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIAGONAL: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const LEAPS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2), Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2)]
# A corner or a king that something moves from or to can't be castled with anymore
const CASTLES := { 0: "Q", 4: "KQ", 7: "K", 56: "q", 60: "kq", 63: "k" }

# For every cell: the cells in each direction until the edge, first the four straight ones, and where a knight and a king get to
var rays: Array[Array] = []
var leaps: Array[PackedInt32Array] = []
var steps: Array[PackedInt32Array] = []
# The last position that was asked about, as `result` and whoever plays want to know the same
var last := {}
var last_moves: Array[Dictionary] = []

func _init() -> void:
	columns = SIZE
	rows = SIZE
	start = { cells = "RNBQKBNRPPPPPPPP" + EMPTY.repeat(SIZE * 4) + "pppppppprnbqkbnr", turn = 0, castles = "KQkq", skipped = null, quiet = 0 }
	for cell in CELLS:
		var ways := []
		var near := PackedInt32Array()
		for way: Vector2i in STRAIGHT + DIAGONAL:
			var ray := PackedInt32Array()
			var at := step_from(cell, way)
			if at >= 0: near.append(at)
			while at >= 0:
				ray.append(at)
				at = step_from(at, way)
			ways.append(ray)
		rays.append(ways)
		steps.append(near)
		var jumps := PackedInt32Array()
		for way in LEAPS:
			var at := step_from(cell, way)
			if at >= 0: jumps.append(at)
		leaps.append(jumps)

@warning_ignore("integer_division")
static func row_of(cell: int) -> int: return cell / SIZE

static func step_from(cell: int, way: Vector2i) -> int:
	var column := cell % SIZE + way.x
	var row := row_of(cell) + way.y
	return -1 if column < 0 or column >= SIZE or row < 0 or row >= SIZE else row * SIZE + column

static func ahead(side: int) -> int: return -1 if side == 1 else 1

# A piece's number for one side
static func piece_of(kind: int, side: int) -> int: return kind if side == 1 else kind - SMALL

# Whether one side could take what's on a cell
func is_attacked(cells: PackedByteArray, cell: int, by: int) -> bool:
	# As seen from there: whatever could be reached like a rook can be reached by a rook
	var shift := 0 if by == 1 else SMALL
	var queen := QUEEN - shift
	for i in 8:
		var slider := (ROOK if i < 4 else BISHOP) - shift
		for at: int in rays[cell][i]:
			var piece := cells[at]
			if piece == FREE: continue
			if piece == slider or piece == queen: return true
			break
	for at in leaps[cell]: if cells[at] == KNIGHT - shift: return true
	for at in steps[cell]: if cells[at] == KING - shift: return true
	var row := row_of(cell) - ahead(by)
	if row < 0 or row >= SIZE: return false
	var column := cell % SIZE
	var pawn := PAWN - shift
	return (column > 0 and cells[row * SIZE + column - 1] == pawn) or (column < SIZE - 1 and cells[row * SIZE + column + 1] == pawn)

func king_of(cells: PackedByteArray, side: int) -> int: return cells.find(piece_of(KING, side))

func is_in_check(cells: PackedByteArray, side: int) -> bool: return is_attacked(cells, king_of(cells, side), other_side(side))

func pawn_moves(cells: PackedByteArray, turn: int, skipped: int, from: int, found: Array[Dictionary]) -> void:
	var way := ahead(turn) * SIZE
	var targets := PackedInt32Array()
	var next := from + way
	if next < 0 or next >= CELLS: return
	if cells[next] == FREE:
		targets.append(next)
		if row_of(from) == (SIZE - 2 if turn == 1 else 1) and cells[next + way] == FREE: targets.append(next + way)
	for x: int in [-1, 1]:
		var column := from % SIZE + x
		if column < 0 or column >= SIZE: continue
		var at := next + x
		if side_at(cells[at]) == other_side(turn) or at == skipped: targets.append(at)
	for to in targets:
		if row_of(to) == 0 or row_of(to) == SIZE - 1:
			for into in PROMOTIONS: found.append({ from = from, to = to, into = into })
		else: found.append({ from = from, to = to })

# Whether nothing takes the king once that has moved. A capture in passing is the only one that takes something elsewhere.
func is_safe(cells: PackedByteArray, turn: int, skipped: int, king: int, move: Dictionary) -> bool:
	var from: int = move.from
	var to: int = move.to
	var piece := cells[from]
	var taken := cells[to]
	var passed := to - ahead(turn) * SIZE if to == skipped and piece == piece_of(PAWN, turn) else -1
	var passed_piece := cells[passed] if passed >= 0 else FREE
	cells[from] = FREE
	cells[to] = piece
	if passed >= 0: cells[passed] = FREE
	var is_fine := not is_attacked(cells, to if from == king else king, other_side(turn))
	cells[from] = piece
	cells[to] = taken
	if passed >= 0: cells[passed] = passed_piece
	return is_fine

# The king and a rook, if neither has moved, nothing is between them, and the king isn't in danger on the way
func castling(position: Dictionary, cells: PackedByteArray, king: int, found: Array[Dictionary]) -> void:
	var turn: int = position.turn
	var other := other_side(turn)
	for way: int in [1, -1]:
		if not lettered("k" if way > 0 else "q", turn) in position.castles: continue
		var is_free := true
		for i in range(1, 3 if way > 0 else 4): is_free = is_free and cells[king + way * i] == FREE
		if not is_free: continue
		var is_fine := true
		for i in 3: is_fine = is_fine and not is_attacked(cells, king + way * i, other)
		if is_fine: found.append({ from = king, to = king + way * 2 })

func moves(position: Dictionary) -> Array[Dictionary]:
	if is_same(position, last): return last_moves
	var cells: PackedByteArray = position.cells.to_ascii_buffer()
	var turn: int = position.turn
	var skipped: int = -1 if position.skipped == null else position.skipped
	var all: Array[Dictionary] = []
	for from in CELLS:
		if side_at(cells[from]) != turn: continue
		var kind := cells[from] | SMALL
		match kind:
			PAWN: pawn_moves(cells, turn, skipped, from, all)
			KNIGHT: for to in leaps[from]: if side_at(cells[to]) != turn: all.append({ from = from, to = to })
			KING: for to in steps[from]: if side_at(cells[to]) != turn: all.append({ from = from, to = to })
			_:
				for i in range(4 if kind == BISHOP else 0, 4 if kind == ROOK else 8):
					for to: int in rays[from][i]:
						if side_at(cells[to]) != turn: all.append({ from = from, to = to })
						if cells[to] != FREE: break
	var king := king_of(cells, turn)
	var in_check := is_in_check(cells, turn)
	var found: Array[Dictionary] = []
	for move in all:
		# Nobody may leave their own king in danger. Only what stands in line with it can, unless it is in danger already.
		var from: int = move.from
		var x := absi(from % SIZE - king % SIZE)
		var y := absi(row_of(from) - row_of(king))
		var matters: bool = in_check or x == 0 or y == 0 or x == y or move.to == skipped
		if not matters or is_safe(cells, turn, skipped, king, move): found.append(move)
	castling(position, cells, king, found)
	last = position
	last_moves = found
	return found

func play(position: Dictionary, move: Dictionary) -> Dictionary:
	var cells: String = position.cells
	var turn: int = position.turn
	var from: int = move.from
	var to: int = move.to
	var piece := cells[from]
	var kind := piece.to_lower()
	var is_quiet := kind != "p" and cells[to] == EMPTY
	cells[from] = EMPTY
	cells[to] = lettered(move.into, turn) if move.get("into") else piece
	if kind == "p" and position.skipped != null and to == position.skipped: cells[to - ahead(turn) * SIZE] = EMPTY
	if kind == "k" and absi(to - from) == 2:
		var is_short := to > from
		cells[from + 3 if is_short else from - 4] = EMPTY
		cells[from + 1 if is_short else from - 1] = lettered("r", turn)
	var castles := ""
	for letter: String in position.castles: if not letter in CASTLES.get(from, "") and not letter in CASTLES.get(to, ""): castles += letter
	@warning_ignore("integer_division")
	return {
		cells = cells,
		turn = other_side(turn),
		castles = castles,
		skipped = (from + to) / 2 if kind == "p" and absi(to - from) == SIZE * 2 else null,
		quiet = position.quiet + 1 if is_quiet else 0,
	}

# With only a king and one small piece, nobody can win anymore
static func is_too_few(cells: String) -> bool:
	var rest := cells.to_lower().replace(EMPTY, "").replace("k", "")
	return rest in ["", "b", "n"]

func result(position: Dictionary) -> int:
	if moves(position).is_empty(): return other_side(position.turn) if is_in_check(position.cells.to_ascii_buffer(), position.turn) else DRAW
	return DRAW if position.quiet >= QUIET or is_too_few(position.cells) else GOES_ON

func marked(position: Dictionary) -> Array[int]:
	var cells: PackedByteArray = position.cells.to_ascii_buffer()
	if not is_in_check(cells, position.turn): return []
	return [king_of(cells, position.turn)]
