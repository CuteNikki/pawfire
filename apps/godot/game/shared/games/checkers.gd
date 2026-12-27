class_name Checkers
extends BoardRules
# packages/shared/src/games/checkers.ts

const SIZE := 8
# So many moves without taking anything or getting a man further is a draw
const QUIET := 80
const MAN := "m"
const KING := "k"
# How many rows of men each begins with
const MEN_ROWS := 3

func _init() -> void:
	columns = SIZE
	rows = SIZE
	var cells := EMPTY.repeat(SIZE * SIZE)
	for cell in SIZE * SIZE:
		var row := row_of(cell)
		if not is_dark(cell): continue
		if row < MEN_ROWS: cells[cell] = lettered(MAN, 0)
		elif row >= SIZE - MEN_ROWS: cells[cell] = lettered(MAN, 1)
	start = { cells = cells, turn = 0, chain = null, quiet = 0 }

@warning_ignore("integer_division")
static func row_of(cell: int) -> int: return cell / SIZE

# They stand on the dark cells, as does the one to the left of whoever begins
static func is_dark(cell: int) -> bool: return (row_of(cell) + cell % SIZE) % 2 == 0

# Where a piece gets to by so many steps to a side, or -1 if that's off the board
static func step_from(cell: int, x: int, y: int) -> int:
	var column := cell % SIZE + x
	var row := row_of(cell) + y
	return -1 if column < 0 or column >= SIZE or row < 0 or row >= SIZE else row * SIZE + column

# Which piece a move jumps over, or -1
@warning_ignore("integer_division")
static func jumped_by(move: Dictionary) -> int:
	if move.from == null or absi(row_of(int(move.from)) - row_of(int(move.to))) != 2: return -1
	return (int(move.from) + int(move.to)) / 2

# All that one piece can do: only jumps, or only steps
static func moves_of(cells: String, from: int, jumps: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var side := side_of(cells[from])
	if side == NOBODY: return found
	var ahead := -1 if side == 1 else 1
	for y: int in ([ahead, -ahead] if cells[from].to_lower() == KING else [ahead]):
		for x: int in [-1, 1]:
			var next := step_from(from, x, y)
			if next < 0: continue
			if not jumps:
				if cells[next] == EMPTY: found.append({ from = from, to = next })
				continue
			var to := step_from(from, x * 2, y * 2)
			if to >= 0 and cells[to] == EMPTY and side_of(cells[next]) == other_side(side): found.append({ from = from, to = to })
	return found

func moves(position: Dictionary) -> Array[Dictionary]:
	var cells: String = position.cells
	if position.chain != null: return moves_of(cells, position.chain, true)
	var jumps: Array[Dictionary] = []
	var steps: Array[Dictionary] = []
	for cell in cells.length():
		if side_of(cells[cell]) != position.turn: continue
		jumps.append_array(moves_of(cells, cell, true))
		if not jumps: steps.append_array(moves_of(cells, cell, false))
	# Whoever can take something has to
	return jumps if jumps else steps

func play(position: Dictionary, move: Dictionary) -> Dictionary:
	var cells: String = position.cells
	var turn: int = position.turn
	var to: int = move.to
	var piece := cells[int(move.from)]
	var jumped := jumped_by(move)
	var is_man := piece.to_lower() == MAN
	var is_crowned := is_man and row_of(to) == (0 if turn == 1 else SIZE - 1)
	cells[int(move.from)] = EMPTY
	cells[to] = lettered(KING, turn) if is_crowned else piece
	if jumped >= 0: cells[jumped] = EMPTY
	# It goes on for as long as there's something to jump over, but not right after it became a king
	var goes_on := jumped >= 0 and not is_crowned and moves_of(cells, to, true).size() > 0
	return {
		cells = cells,
		turn = turn if goes_on else other_side(turn),
		chain = to if goes_on else null,
		quiet = 0 if jumped >= 0 or is_man else position.quiet + 1,
	}

# Whoever can't do anything has lost, with or without pieces
func result(position: Dictionary) -> int:
	if moves(position).is_empty(): return other_side(position.turn)
	return DRAW if position.quiet >= QUIET else GOES_ON
