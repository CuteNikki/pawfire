class_name InARow
extends BoardRules
# packages/shared/src/games/rows.ts: a game of getting so many in a row. In some the pieces fall down to the lowest free cell.

const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
const PIECE := "o"

var falls: bool
# All the ways to have so many in a row
var lines: Array[PackedInt32Array] = []

func _init(wide: int, high: int, length: int, it_falls: bool) -> void:
	columns = wide
	rows = high
	falls = it_falls
	start = { cells = EMPTY.repeat(columns * rows), turn = 0 }
	for row in rows:
		for column in columns:
			for way in DIRECTIONS:
				var last := Vector2i(column, row) + way * (length - 1)
				if last.x >= columns or last.y >= rows or last.y < 0: continue
				var line := PackedInt32Array()
				for i in length: line.append((row + way.y * i) * columns + column + way.x * i)
				lines.append(line)

func won(cells: String) -> Array[PackedInt32Array]:
	return lines.filter(func(line: PackedInt32Array) -> bool:
		var piece := cells[line[0]]
		if piece == EMPTY: return false
		for cell in line: if cells[cell] != piece: return false
		return true)

func moves(position: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var cells: String = position.cells
	if won(cells): return found
	for to in cells.length():
		if cells[to] == EMPTY and (not falls or to < columns or cells[to - columns] != EMPTY): found.append({ from = null, to = to })
	return found

func play(position: Dictionary, move: Dictionary) -> Dictionary:
	var cells: String = position.cells
	cells[int(move.to)] = lettered(PIECE, position.turn)
	return { cells = cells, turn = other_side(position.turn) }

func result(position: Dictionary) -> int:
	var found := won(position.cells)
	if found: return side_of(position.cells[found[0][0]])
	return GOES_ON if EMPTY in position.cells else DRAW

func marked(position: Dictionary) -> Array[int]:
	var found: Array[int] = []
	for line in won(position.cells):
		for cell in line: if not cell in found: found.append(cell)
	return found
